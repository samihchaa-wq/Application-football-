import 'dart:async';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/presentation/club_rules_sync.dart';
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

  /// Un réglage part parfois après la fermeture de la page : il s'enregistre
  /// quand même.
  late final ProviderContainer _boite =
      ProviderScope.containerOf(context, listen: false);

  @override
  void initState() {
    super.initState();
    _boite;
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
    if (mounted) setState(() => _pending.add(rule.key));
    try {
      final rules =
          await _boite.read(clubRepositoryProvider).setRule(rule.key, value);
      if (mounted) {
        setState(() => _rules = {
              for (final item in rules)
                if (_keys.contains(item.key)) item.key: item,
            });
      }
      applyClubRules(rules);
      refreshClubConfiguration(_boite.invalidate);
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
    if (NouveauDesign.actif) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _StatsDuRecap(
            masque: rule.value,
            enregistre: (masque) => _set(rule, masque),
          ),
        ),
      );
      return;
    }
    var mask = rule.value;
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => PfDialogue(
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
    if (NouveauDesign.actif) {
      return NuitBulle(
        titre: 'Récap de l’année',
        interieur: _rules.isEmpty ? NuitBulle.dans : EdgeInsets.zero,
        child: _failed
            ? Text(
                'Impossible de charger les réglages du récap.',
                style: NuitTexte.texte.enGris,
              )
            : _rules.isEmpty
                ? const Center(child: PfProgressIndicator())
                : NuitLignes([
                    if (openNow != null)
                      NuitInterrupteur(
                        key: const ValueKey('club-rule-year_wrapped_open_now'),
                        texte: 'Ouvrir dès maintenant',
                        dit: 'Sinon, il s’ouvre après le dernier match de '
                            'l’année.',
                        marge: NuitMesures.marge,
                        valeur: openNow.value == 1,
                        onChange: _pending.contains(openNow.key)
                            ? null
                            : (v) => _set(openNow, v ? 1 : 0),
                      ),
                    if (music != null)
                      NuitInterrupteur(
                        key: const ValueKey('club-rule-wrapped_music'),
                        texte: 'Musique',
                        dit: 'Chaque joueur peut toujours couper le son.',
                        marge: NuitMesures.marge,
                        valeur: music.value == 1,
                        onChange: _pending.contains(music.key)
                            ? null
                            : (v) => _set(music, v ? 1 : 0),
                      ),
                    if (stats != null)
                      NuitLigne(
                        key: const ValueKey('club-rule-wrapped_stats_mask'),
                        nom: 'Statistiques affichées',
                        dit:
                            '${WrappedStatOption.values.where((s) => s.enabledIn(stats.value)).length} '
                            'sur ${WrappedStatOption.values.length}',
                        onTap: _pending.contains(stats.key)
                            ? null
                            : () => _chooseStats(stats),
                      ),
                  ]),
      );
    }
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
            ],
          ],
        ),
      ),
    );
  }
}

/// Nouveau design : les statistiques du récap, sur leur page.
class _StatsDuRecap extends StatefulWidget {
  const _StatsDuRecap({required this.masque, required this.enregistre});

  final int masque;
  final Future<void> Function(int masque) enregistre;

  @override
  State<_StatsDuRecap> createState() => _StatsDuRecapState();
}

class _StatsDuRecapState extends State<_StatsDuRecap> {
  late int _masque = widget.masque;
  late final _differe = NuitDiffere<int>(widget.enregistre);

  @override
  void dispose() {
    scheduleMicrotask(_differe.vide);
    super.dispose();
  }

  void _change(WrappedStatOption stat, bool oui) {
    final masque = oui ? _masque | stat.bit : _masque & ~stat.bit;
    if (masque == 0) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Garde au moins une statistique.')),
        );
      return;
    }
    setState(() => _masque = masque);
    _differe.change(masque);
  }

  @override
  Widget build(BuildContext context) => NuitPage(
        titre: 'Statistiques du récap',
        enfants: [
          NuitBulle(
            titre: 'Affichées aux joueurs',
            child: NuitLignes([
              for (final stat in WrappedStatOption.values)
                NuitCoche(
                  key: ValueKey('wrapped-stat-${stat.name}'),
                  texte: stat.label,
                  dit: stat.description,
                  marge: NuitMesures.marge,
                  valeur: stat.enabledIn(_masque),
                  onChange: (v) => _change(stat, v),
                ),
            ]),
          ),
        ],
      );
}
