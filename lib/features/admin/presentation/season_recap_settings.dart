import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/presentation/club_rules_sync.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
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
    ClubRules.yearCeremonyEnabledKey,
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
      setState(() => _rules = {
            for (final rule in rules)
              if (_keys.contains(rule.key)) rule.key: rule,
          });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _set(ClubRule rule, int value) async {
    setState(() => _pending.add(rule.key));
    try {
      final rules =
          await ref.read(clubRepositoryProvider).setRule(rule.key, value);
      if (!mounted) return;
      setState(() => _rules = {
            for (final item in rules)
              if (_keys.contains(item.key)) item.key: item,
          });
      applyClubRules(rules);
      refreshClubConfiguration(ref.invalidate);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('La règle n’a pas pu être enregistrée.')),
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

  Future<void> _closeCeremony() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clôturer le vote ?'),
        content: const Text(
          'Les votes sont figés et les joueurs reçoivent les résultats.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clôturer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(ceremonyRepositoryProvider).adminClose();
      messenger.showSnackBar(const SnackBar(content: Text('Vote clôturé.')));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Impossible de clôturer le vote.')),
      );
    }
  }

  static const _categories = {
    'ballon_dor': 'Ballon d’or',
    'team_spirit': 'Esprit d’équipe',
    'revelation': 'Révélation',
    'yashin': 'Trophée Yashin',
  };

  Future<void> _editNominees() async {
    final key = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Nominés'),
        children: [
          for (final entry in _categories.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, entry.key),
              child: Text(entry.value),
            ),
        ],
      ),
    );
    if (key == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(ceremonyRepositoryProvider);
    CeremonyNominees nominees;
    try {
      nominees = await repository.adminNominees(key);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Liste indisponible.')),
      );
      return;
    }
    if (!mounted) return;
    final chosen = {
      for (final e in nominees.players)
        if (e.over40) e.id,
    };
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Nominés · ${_categories[key]}'),
          content: SizedBox(
            width: 320,
            child: ListView(
              shrinkWrap: true,
              children: [
                Text(
                  nominees.custom
                      ? 'Liste choisie à la main.'
                      : 'Sélection automatique sur les stats.',
                ),
                for (final e in nominees.players)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.name),
                    value: chosen.contains(e.id),
                    onChanged: (v) => setLocal(() {
                      if (v == true) {
                        chosen.add(e.id);
                      } else {
                        chosen.remove(e.id);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'auto'),
              child: const Text('Automatique'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'save'),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    try {
      await repository.adminSetNominees(
        key,
        result == 'auto' ? const [] : chosen.toList(),
      );
      messenger
          .showSnackBar(const SnackBar(content: Text('Nominés enregistrés.')));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Enregistrement impossible.')),
      );
    }
  }

  Future<void> _editOver40() async {
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(ceremonyRepositoryProvider);
    List<CeremonyOver40Entry> entries;
    try {
      entries = await repository.adminOver40();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Liste indisponible.')),
      );
      return;
    }
    if (!mounted) return;
    final chosen = {
      for (final e in entries)
        if (e.over40) e.id,
    };
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Candidats +40 ans'),
          content: SizedBox(
            width: 320,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final e in entries)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.name),
                    value: chosen.contains(e.id),
                    onChanged: (v) => setLocal(() {
                      if (v == true) {
                        chosen.add(e.id);
                      } else {
                        chosen.remove(e.id);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    try {
      await repository.adminSetOver40(chosen.toList());
      messenger
          .showSnackBar(const SnackBar(content: Text('Liste enregistrée.')));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Enregistrement impossible.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final openNow = _rules[ClubRules.yearWrappedOpenNowKey];
    final ceremony = _rules[ClubRules.yearCeremonyEnabledKey];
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
                  label: 'Ouvrir le récap dès maintenant',
                  hint: openNow.description,
                  value: openNow.value == 1,
                  onChanged: _pending.contains(openNow.key)
                      ? null
                      : (value) => _set(openNow, value ? 1 : 0),
                ),
              if (ceremony != null)
                PfSwitchTile(
                  key: const ValueKey('club-rule-year_ceremony_enabled'),
                  label: 'Cérémonie de fin d’année',
                  hint: ceremony.description,
                  value: ceremony.value == 1,
                  onChanged: _pending.contains(ceremony.key)
                      ? null
                      : (value) => _set(ceremony, value ? 1 : 0),
                ),
              if (ceremony != null && ceremony.value == 1) ...[
                ListTile(
                  key: const ValueKey('ceremony-over40'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Candidats +40 ans'),
                  subtitle: const Text('Liste gérée à la main'),
                  trailing: const Icon(Icons.groups_outlined),
                  onTap: _editOver40,
                ),
                ListTile(
                  key: const ValueKey('ceremony-nominees'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Nominés par catégorie'),
                  subtitle: const Text('5 meilleurs par défaut, modifiable'),
                  trailing: const Icon(Icons.how_to_vote_outlined),
                  onTap: _editNominees,
                ),
                ListTile(
                  key: const ValueKey('ceremony-close'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Clôturer le vote maintenant'),
                  subtitle: const Text('Les résultats sont alors dévoilés'),
                  trailing: const Icon(Icons.flag_outlined),
                  onTap: _closeCeremony,
                ),
              ],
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
            ],
          ],
        ),
      ),
    );
  }
}
