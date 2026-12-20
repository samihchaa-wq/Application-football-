import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/presentation/club_rules_sync.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/domain/wrapped_stat_selection.dart';

/// Les réglages du récap de l'année, regroupés dans l'écran Saison :
/// ouverture immédiate, musique et statistiques affichées.
class SeasonRecapSettingsCard extends ConsumerStatefulWidget {
  const SeasonRecapSettingsCard({super.key});

  @override
  ConsumerState<SeasonRecapSettingsCard> createState() =>
      _SeasonRecapSettingsCardState();
}

class _SeasonRecapSettingsCardState
    extends ConsumerState<SeasonRecapSettingsCard> {
  static const _keys = <String>{
    ClubRules.yearWrappedOpenNowKey,
    ClubRules.wrappedMusicKey,
    ClubRules.wrappedStatsMaskKey,
  };

  Map<String, ClubRule> _rules = const {};
  final Set<String> _pending = {};
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rules = await ref.read(clubRepositoryProvider).fetchRules();
      if (!mounted) return;
      setState(
        () => _rules = {
          for (final rule in rules)
            if (_keys.contains(rule.key)) rule.key: rule,
        },
      );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _set(ClubRule rule, int value) async {
    setState(() => _pending.add(rule.key));
    try {
      final rules = await ref
          .read(clubRepositoryProvider)
          .setRule(rule.key, value);
      if (!mounted) return;
      setState(
        () => _rules = {
          for (final item in rules)
            if (_keys.contains(item.key)) item.key: item,
        },
      );
      applyClubRules(rules);
      refreshClubConfiguration(ref.invalidate);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('La règle n’a pas pu être enregistrée.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pending.remove(rule.key));
    }
  }

  Future<void> _chooseStats(ClubRule rule) async {
    var mask = rule.value;
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => AlertDialog(
          title: const Text('Statistiques du récap'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final stat in WrappedStatOption.values)
                    CheckboxListTile(
                      key: ValueKey('wrapped-stat-${stat.name}'),
                      title: Text(stat.label),
                      subtitle: Text(stat.description),
                      controlAffinity: ListTileControlAffinity.leading,
                      value: stat.enabledIn(mask),
                      onChanged: (checked) => updateDialog(() {
                        if (checked == true) {
                          mask |= stat.bit;
                        } else {
                          mask &= ~stat.bit;
                        }
                      }),
                    ),
                  if (mask == 0)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Choisis au moins une statistique.'),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: mask == 0
                  ? null
                  : () => Navigator.of(dialogContext).pop(mask),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || selected == null || selected == rule.value) return;
    await _set(rule, selected);
  }

  @override
  Widget build(BuildContext context) {
    final openNow = _rules[ClubRules.yearWrappedOpenNowKey];
    final music = _rules[ClubRules.wrappedMusicKey];
    final stats = _rules[ClubRules.wrappedStatsMaskKey];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Récap de l’année',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (_failed)
              const Text('Impossible de charger les réglages du récap.')
            else if (_rules.isEmpty)
              const Center(child: CircularProgressIndicator())
            else ...[
              if (openNow != null)
                PfSwitchTile(
                  key: const ValueKey('club-rule-year_wrapped_open_now'),
                  label: 'Récap de l’année ouvert',
                  hint: openNow.description,
                  value: openNow.value == 1,
                  onChanged: _pending.contains(openNow.key)
                      ? null
                      : (value) => _set(openNow, value ? 1 : 0),
                ),
              if (music != null)
                PfSwitchTile(
                  key: const ValueKey('club-rule-wrapped_music'),
                  label: 'Musique pendant le récap',
                  hint: music.description,
                  value: music.value == 1,
                  onChanged: _pending.contains(music.key)
                      ? null
                      : (value) => _set(music, value ? 1 : 0),
                ),
              if (stats != null)
                ListTile(
                  key: const ValueKey('club-rule-wrapped_stats_mask'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Statistiques affichées'),
                  subtitle: Text(
                    '${WrappedStatOption.values.where((s) => s.enabledIn(stats.value)).length} '
                    'sur ${WrappedStatOption.values.length} sélectionnées',
                  ),
                  trailing: const Icon(Icons.tune_outlined),
                  onTap: _pending.contains(stats.key)
                      ? null
                      : () => _chooseStats(stats),
                ),
              const _WrappedOpensList(),
            ],
          ],
        ),
      ),
    );
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Qui a ouvert son récap, et quand.
class _WrappedOpensList extends ConsumerWidget {
  const _WrappedOpensList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opens = ref.watch(wrappedOpensProvider);
    return opens.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (entries) {
        if (entries.isEmpty) return const SizedBox.shrink();
        final done = entries.where((e) => e.firstOpenedAt != null).length;
        return ExpansionTile(
          key: const ValueKey('wrapped-opens'),
          tilePadding: EdgeInsets.zero,
          title: const Text('Ouvertures du récap'),
          subtitle: Text('$done sur ${entries.length} ont ouvert le leur'),
          children: [
            for (final entry in entries)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(entry.name),
                trailing: Text(
                  entry.firstOpenedAt == null
                      ? 'Pas encore'
                      : '${_two(entry.firstOpenedAt!.day)}/'
                            '${_two(entry.firstOpenedAt!.month)} '
                            '${_two(entry.firstOpenedAt!.hour)}h'
                            '${_two(entry.firstOpenedAt!.minute)}',
                ),
              ),
          ],
        );
      },
    );
  }
}
