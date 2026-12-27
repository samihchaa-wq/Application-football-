import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/club/club_identity.dart';

import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/calendar_scoreline.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/match_live/domain/next_out_players.dart';
import 'package:petit_filet/features/match_live/domain/match_live_event.dart';
import 'package:petit_filet/features/match_live/domain/match_live_formation.dart';
import 'package:petit_filet/features/match_live/domain/match_live_session.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/domain/substitution_salvos.dart';
import 'package:petit_filet/features/match_live/domain/time_on_field.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/sports_management/presentation/match_report_page.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_event_summary.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_bench_tile.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_substitution_line.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_add_player_sheet.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_clock.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_remove_player_sheet.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_scorer_picker_dialog.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/substitution_salvo_frame.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_termine_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/formation_pitch_editor.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';

part 'match_live_running_widgets.dart';
part 'match_live_running_journal.dart';

/// Un changement préparé mais pas encore envoyé.
typedef PendingSubstitution = ({String playerIn, String playerOut});

/// Le match est en cours (running/paused/halftime) ou terminé mais pas
/// encore exporté : c'est l'écran principal du Tableau Blanc.
class MatchLiveRunningPage extends ConsumerStatefulWidget {
  const MatchLiveRunningPage({
    super.key,
    required this.matchId,
    required this.bundle,
    required this.canEdit,
    this.fullScreen = false,
  });

  final String matchId;
  final MatchLiveStateBundle bundle;
  final bool canEdit;

  /// Vue pilote : bandeau chrono / score et commandes en deux lignes, terrain
  /// et banc, puis buts à attribuer et changements en attente.
  final bool fullScreen;

  @override
  ConsumerState<MatchLiveRunningPage> createState() =>
      _MatchLiveRunningPageState();
}

class _MatchLiveRunningPageState extends ConsumerState<MatchLiveRunningPage> {
  final List<PendingSubstitution> _pending = [];

  /// Nouveau design : ce qui est touché sur le terrain ou le banc.
  final _choix = ChoixNuit();
  static const _alreadyPending =
      'Ce joueur fait déjà partie des changements en attente.';
  final GlobalKey _journalKey = GlobalKey();
  bool _saving = false;
  bool _savingFormation = false;
  bool _journalExpanded = ClubRules.enabled(ClubFeature.liveJournalExpanded);

  String get matchId => widget.matchId;
  MatchLiveStateBundle get bundle => widget.bundle;
  bool get canEdit => widget.canEdit;

  /// Rafraîchit le temps passé sur le terrain affiché à côté des prénoms
  /// pendant que le chrono tourne.
  Timer? _minuteTicker;

  @override
  void initState() {
    super.initState();
    _minuteTicker = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && bundle.session.state == MatchLiveState.running) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _minuteTicker?.cancel();
    _choix.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (bundle.session.state == MatchLiveState.finished) {
      if (!canEdit) {
        return const _Message(
          message: 'Le match est terminé. Le compte rendu apparaîtra ici une '
              'fois validé.',
        );
      }
      // Le Tableau Blanc est toujours posé dans une page qui défile déjà :
      // le compte rendu ne doit pas ouvrir une seconde zone de défilement.
      return MatchReportView(matchId: matchId, embedded: true);
    }

    final lineup = bundle.lineup;
    if (lineup == null) {
      return const _Message(message: 'Composition indisponible.');
    }

    final previewLineup = _previewLineup(lineup);
    final field = previewLineup.entriesFor(MatchCompositionZone.field);
    final bench = previewLineup.entriesFor(MatchCompositionZone.bench);
    final scorerCandidates = [...field, ...bench];
    final pendingOutIds = {for (final pair in _pending) pair.playerOut};
    final controller = ref.read(matchLiveStateProvider(matchId).notifier);
    final setupControlsDisabled =
        _saving || _savingFormation || _pending.isNotEmpty;

    final lastExits = lastExitMarksByParticipant(bundle.events);
    // Prochains à sortir : calculés sur la dernière salve validée.
    // Ils restent affichés pendant la préparation de la suivante, pour
    // choisir parmi les joueurs en orange ceux qui restent à sortir.
    final nextOut = !ClubRules.enabled(ClubFeature.liveNextOut)
        ? NextOutPlayers.none
        : nextOutPlayers(
            field: lineup.entriesFor(MatchCompositionZone.field),
            events: bundle.events,
            substituteCounts: bundle.substituteCounts,
            benchCount: lineup.entriesFor(MatchCompositionZone.bench).length,
          );
    final nameColors = {
      for (final id in nextOut.sure) id: nextOutSureColor,
      for (final id in nextOut.toChoose) id: nextOutToChooseColor,
    };
    final benchLabels = !ClubRules.enabled(ClubFeature.liveShowBenchCounts)
        ? const <String, String>{}
        : {
            for (final MapEntry(:key, :value)
                in bundle.substituteCounts.entries)
              key: liveBenchLabel(lastExits[key], value),
          };
    final benchColors = !ClubRules.enabled(ClubFeature.liveSubstitutionColors)
        ? const <String, Color>{}
        : {
            for (final key in bundle.substituteCounts.keys)
              key: switch (lastExits[key]) {
                final exit? => substitutionSalvoColorAt(exit.colorIndex),
                null => substitutionStartColor,
              },
          };
    final nameSuffixes = !ClubRules.enabled(ClubFeature.liveShowPlayingTime)
        ? const <String, String>{}
        : {
            for (final MapEntry(:key, :value) in minutesOnField(
              field: lineup.entriesFor(MatchCompositionZone.field),
              events: bundle.events,
              elapsed: bundle.session.elapsedAt(ServerClock.now()),
            ).entries)
              key: "$value'",
          };

    if (NouveauDesign.actif) {
      return _nuit(
        context,
        lineup: lineup,
        field: field,
        bench: bench,
        controller: controller,
        scorerCandidates: scorerCandidates,
        setupControlsDisabled: setupControlsDisabled,
        nameColors: nameColors,
        benchLabels: benchLabels,
        benchColors: benchColors,
        nameSuffixes: nameSuffixes,
      );
    }

    final pitchArea = MatchCompositionKitScope(
      matchId: matchId,
      // Plafond de largeur : sur ordinateur, un terrain étiré sur toute la
      // fenêtre dépasse l'écran en hauteur et disperse les joueurs.
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final metrics = benchAndPitchMetrics(constraints.maxWidth);
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _BenchColumn(
                      bench: bench,
                      bundle: bundle,
                      canEdit: canEdit &&
                          ClubRules.enabled(ClubFeature.liveSubstitutions),
                      metrics: metrics,
                      pendingOutIds: pendingOutIds,
                      onFieldPlayerDropped: (playerOut, playerIn) =>
                          _stage(playerIn: playerIn, playerOut: playerOut),
                      footer: widget.fullScreen && canEdit
                          ? Column(
                              children: [
                                _BenchAction(
                                  icon: Icons.person_add_alt_1_outlined,
                                  label: 'Ajouter',
                                  tooltip: 'Ajouter un joueur',
                                  onPressed: setupControlsDisabled ||
                                          !ClubRules.enabled(
                                            ClubFeature.liveAddPlayers,
                                          )
                                      ? null
                                      : () => showMatchLiveAddPlayerSheet(
                                            context,
                                            ref,
                                            matchId: matchId,
                                          ),
                                ),
                                _BenchAction(
                                  icon: Icons.person_remove_outlined,
                                  label: 'Retirer',
                                  tooltip: 'Retirer un joueur du banc',
                                  onPressed: setupControlsDisabled ||
                                          !ClubRules.enabled(
                                            ClubFeature.liveRemovePlayers,
                                          ) ||
                                          lineup
                                              .entriesFor(
                                                MatchCompositionZone.bench,
                                              )
                                              .isEmpty
                                      ? null
                                      : () => _removeBenchPlayer(
                                          lineup, controller),
                                ),
                              ],
                            )
                          : null,
                    ),
                    const SizedBox(width: _benchGap),
                    Expanded(
                      child: FormationPitchEditor(
                        slots: formationForCode(lineup.formationCode).slots,
                        entries: field,
                        editable: canEdit &&
                            (ClubRules.enabled(ClubFeature.liveSubstitutions) ||
                                ClubRules.enabled(
                                  ClubFeature.liveFormationChanges,
                                )),
                        finishedBenchCounts:
                            ClubRules.enabled(ClubFeature.liveShowBenchCounts)
                                ? bundle.substituteCounts
                                : const {},
                        benchLabels: benchLabels,
                        benchColors: benchColors,
                        namesOnly: ClubRules.enabled(ClubFeature.liveNamesOnly),
                        nameSuffixes: nameSuffixes,
                        nameColors: nameColors,
                        markerMetrics: metrics,
                        onDroppedOnSlot: (moving, slot) => _handlePitchDrop(
                          context,
                          controller,
                          lineup,
                          moving,
                          slot,
                        ),
                        onRemoveFromField: (entry) =>
                            _explainHowToSubstitute(context),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    if (widget.fullScreen) {
      return _buildFullScreen(
        context,
        lineup: lineup,
        pitchArea: pitchArea,
        controller: controller,
        scorerCandidates: scorerCandidates,
        setupControlsDisabled: setupControlsDisabled,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.liveScreenGutter,
        AppSpacing.sectionGap,
        AppSpacing.liveScreenGutter,
        32,
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        if (canEdit) ...[
          Row(
            key: const ValueKey('live-running-controls'),
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('live-formation-${lineup.formationCode}'),
                  initialValue: formationForCode(lineup.formationCode).code,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Dispositif',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 16,
                    ),
                  ),
                  items: [
                    for (final formation in footballFormations)
                      DropdownMenuItem(
                        value: formation.code,
                        child: Text(formation.code),
                      ),
                  ],
                  onChanged: setupControlsDisabled ||
                          !ClubRules.enabled(ClubFeature.liveFormationChanges)
                      ? null
                      : (value) {
                          if (value != null) {
                            _changeFormation(lineup, value, controller);
                          }
                        },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: OutlinedButton(
                    onPressed: setupControlsDisabled ||
                            !ClubRules.enabled(ClubFeature.liveAddPlayers)
                        ? null
                        : () => showMatchLiveAddPlayerSheet(
                              context,
                              ref,
                              matchId: matchId,
                            ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Ajouter un joueur'),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        _LiveHeaderBar(
          bundle: bundle,
          canEdit: canEdit,
          onPause: () => controller.setClockState('pause'),
          onResume: () => controller.setClockState('resume'),
          onResumeSecondHalf: () =>
              controller.setClockState('resume_second_half'),
          onHalftime: () => _confirmHalftime(context, controller),
          onRestart: () => _confirmRestart(context, controller),
          onEndMatch: () => _confirmEndMatch(context, controller),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        pitchArea,
        // Remplacements en préparation : sous le terrain, pour qu'il ne
        // descende pas à chaque joueur sélectionné.
        if (canEdit && _pending.isNotEmpty) ...[
          const SizedBox(height: 10),
          _PendingSubstitutions(
            pending: _pending,
            nameOf: (participantId) => _nameOf(lineup, participantId),
            busy: _saving,
            onRemove: (pair) => setState(() => _pending.remove(pair)),
            onClear: () => setState(_pending.clear),
            onValidate: () => _validatePending(lineup, controller),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Valide ou annule les remplacements en attente avant de '
              'changer de dispositif ou d’ajouter un joueur.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sectionGap),
        _LiveJournal(
          key: _journalKey,
          events: bundle.events,
          expanded: _journalExpanded,
          canEdit: canEdit,
          onExpandedChanged: (value) =>
              setState(() => _journalExpanded = value),
          onEditScorer: (event) =>
              _pickGoalScorer(context, controller, event, scorerCandidates),
          onEditAssist: (event) =>
              _pickGoalAssist(context, controller, event, scorerCandidates),
          onDelete: (event) => _confirmDeleteEvent(context, controller, event),
        ),
      ],
    );
  }

  bool get _canGoHalftime =>
      bundle.session.half == 1 &&
      bundle.session.state != MatchLiveState.halftime;

  /// Les buts de l'équipe dont le buteur reste à désigner.
  List<MatchLiveEvent> get _goalsToAttribute => [
        for (final event in bundle.events)
          if (ClubRules.enabled(ClubFeature.liveScorers) &&
              event.type == MatchLiveEventType.goalUs &&
              event.needsScorer)
            event,
      ];

  /// Le Live du coach, dans le nouveau design : le score et ses boutons, les
  /// buts à attribuer, le banc et le terrain ; les changements en attente
  /// restent en bas de l'écran.
  Widget _nuit(
    BuildContext context, {
    required MatchComposition lineup,
    required List<MatchCompositionEntry> field,
    required List<MatchCompositionEntry> bench,
    required MatchLiveStateController controller,
    required List<MatchCompositionEntry> scorerCandidates,
    required bool setupControlsDisabled,
    required Map<String, Color> nameColors,
    required Map<String, String> benchLabels,
    required Map<String, Color> benchColors,
    required Map<String, String> nameSuffixes,
  }) {
    final session = bundle.session;
    final fixture =
        ref.watch(upcomingMatchFixtureProvider(matchId)).valueOrNull;
    final slots = formationForCode(lineup.formationCode).slots;
    final (texteHorloge, iconeHorloge, horloge) = switch (session.state) {
      MatchLiveState.running => (
          'Pause',
          NuitIcones.pause,
          ClubRules.enabled(ClubFeature.livePause) ? 'pause' : null,
        ),
      MatchLiveState.paused => ('Reprendre', NuitIcones.play, 'resume'),
      MatchLiveState.halftime => (
          'Reprise',
          NuitIcones.play,
          'resume_second_half',
        ),
      _ => ('Pause', NuitIcones.pause, null),
    };
    final equipe = EquipeNuit(
      places: slots,
      onze: formationEntriesBySlot(slots, field),
      banc: bench,
      surPlace: canEdit &&
              (ClubRules.enabled(ClubFeature.liveSubstitutions) ||
                  ClubRules.enabled(ClubFeature.liveFormationChanges))
          ? (entry, slot) =>
              _handlePitchDrop(context, controller, lineup, entry, slot)
          : null,
      live: ReperesLive(
        passages: {
          for (final MapEntry(:key, :value) in benchLabels.entries)
            key: (value, benchColors[key] ?? NuitCouleurs.bord),
        },
        attente: {
          for (final pair in _pending) ...[pair.playerIn, pair.playerOut],
        },
        couleurs: nameColors,
        minutes: {
          for (final MapEntry(:key, :value) in nameSuffixes.entries)
            key: value.replaceAll("'", '’'),
        },
        seuls: ClubRules.enabled(ClubFeature.liveNamesOnly),
        surAttente: () => _showMessage(context, _alreadyPending),
      ),
    );

    return BasNuit(
      bas: canEdit && _pending.isNotEmpty
          ? ChangementsNuit(
              changements: [
                for (final pair in _pending)
                  (
                    _nameOf(lineup, pair.playerIn),
                    _nameOf(lineup, pair.playerOut),
                  ),
              ],
              occupe: _saving,
              defait: (i) =>
                  _choix.bouge(() => setState(() => _pending.removeAt(i))),
              annule: () => _choix.bouge(() => setState(_pending.clear)),
              valide: () => _validatePending(lineup, controller),
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScoreLiveNuit(
            session: session,
            adversaire: fixture?.opponentName ?? 'Adversaire',
            chezNous: fixture?.ownIsHome ?? true,
            change: !canEdit
                ? null
                : ({required nous, required delta}) {
                    if (delta > 0) HapticFeedback.heavyImpact();
                    controller.adjustScore(
                      team: nous ? 'us' : 'them',
                      delta: delta,
                    );
                  },
            boutons: !canEdit
                ? null
                : [
                    RondNuit(
                      NuitIcones.sifflet,
                      'Mi-temps',
                      onTap: _canGoHalftime
                          ? () => _confirmHalftime(context, controller)
                          : null,
                    ),
                    RondNuit(
                      NuitIcones.drapeau,
                      'Fin',
                      lecture: 'Fin du match',
                      rouge: true,
                      onTap: () => _confirmEndMatch(context, controller),
                    ),
                    RondNuit(
                      iconeHorloge,
                      texteHorloge,
                      onTap: horloge == null
                          ? null
                          : () => controller.setClockState(horloge),
                    ),
                    RondNuit(
                      NuitIcones.journal,
                      'Journal',
                      nombre: bundle.events.length,
                      onTap: () =>
                          _openJournal(context, controller, scorerCandidates),
                    ),
                    RondNuit(
                      NuitIcones.compo,
                      formationForCode(lineup.formationCode).code,
                      lecture: 'Changer de dispositif',
                      onTap: setupControlsDisabled ||
                              !ClubRules.enabled(
                                ClubFeature.liveFormationChanges,
                              )
                          ? null
                          : () => _onMatchMenu(
                                context,
                                'formation',
                                lineup,
                                controller,
                              ),
                    ),
                    if (ClubRules.enabled(ClubFeature.liveRestart))
                      RondNuit(
                        NuitIcones.suite,
                        'Plus',
                        onTap: () => _openMoreActions(context, controller),
                      ),
                  ],
          ),
          if (canEdit)
            for (final event in _goalsToAttribute)
              AvisLiveNuit(
                'But à la ${AppFormats.ordinalFeminine(event.minute)} minute',
                suite: 'buteur à désigner',
                key: ValueKey('but-${event.id}'),
                icone: NuitIcones.ballon,
                or: true,
                bouton: NuitBouton.rouge(
                  'Choisir',
                  large: false,
                  haut: 46,
                  marge: 17,
                  onTap: () => _pickGoalScorer(
                    context,
                    controller,
                    event,
                    scorerCandidates,
                  ),
                ),
              ),
          MatchCompositionKitScope(
            matchId: matchId,
            child: JeuNuit(
              equipe: equipe,
              choix: _choix,
              pied: !canEdit
                  ? null
                  : [
                      NuitBouton.noir(
                        'Ajouter',
                        haut: 44,
                        lecture: 'Ajouter un joueur',
                        onTap: setupControlsDisabled ||
                                !ClubRules.enabled(ClubFeature.liveAddPlayers)
                            ? null
                            : () => showMatchLiveAddPlayerSheet(
                                  context,
                                  ref,
                                  matchId: matchId,
                                ),
                      ),
                      NuitBouton.noir(
                        'Retirer',
                        haut: 44,
                        lecture: 'Retirer un joueur du banc',
                        onTap: setupControlsDisabled ||
                                !ClubRules.enabled(
                                  ClubFeature.liveRemovePlayers,
                                ) ||
                                lineup
                                    .entriesFor(MatchCompositionZone.bench)
                                    .isEmpty
                            ? null
                            : () => _removeBenchPlayer(lineup, controller),
                      ),
                    ],
            ),
          ),
          if (ClubRules.enabled(ClubFeature.liveJournalExpanded))
            NuitBullePliable(
              titre: 'Journal du match',
              droite: '${bundle.events.length}',
              teinte: NuitTeinte.marine,
              ouverte: true,
              child: _JournalNuit(
                events: bundle.events,
                canEdit: canEdit,
                onAction: (action, event) => _onJournalAction(
                  context,
                  controller,
                  scorerCandidates,
                  action,
                  event,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _onJournalAction(
    BuildContext context,
    MatchLiveStateController controller,
    List<MatchCompositionEntry> scorerCandidates,
    _JournalAction action,
    MatchLiveEvent event,
  ) {
    switch (action) {
      case _JournalAction.scorer:
        _pickGoalScorer(context, controller, event, scorerCandidates);
      case _JournalAction.assist:
        _pickGoalAssist(context, controller, event, scorerCandidates);
      case _JournalAction.delete:
        _confirmDeleteEvent(context, controller, event);
    }
  }

  /// Vue pilote, posée dans la fiche du match.
  Widget _buildFullScreen(
    BuildContext context, {
    required MatchComposition lineup,
    required Widget pitchArea,
    required MatchLiveStateController controller,
    required List<MatchCompositionEntry> scorerCandidates,
    required bool setupControlsDisabled,
  }) {
    final session = bundle.session;
    final canGoHalftime = _canGoHalftime;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: _LiveHeaderBar(
            bundle: bundle,
            canEdit: canEdit,
            onlyClockAction: true,
            onPause: () => controller.setClockState('pause'),
            onResume: () => controller.setClockState('resume'),
            onResumeSecondHalf: () =>
                controller.setClockState('resume_second_half'),
            onHalftime: () => _confirmHalftime(context, controller),
            onRestart: () => _confirmRestart(context, controller),
            onEndMatch: () => _confirmEndMatch(context, controller),
            showClockAction: false,
            // Seconde ligne : commandes du match à gauche, consultation à
            // droite.
            bottom: Row(
              children: [
                if (canEdit) ...[
                  _MatchModeAction(
                    icon: Icons.sports_outlined,
                    label: 'Mi-temps',
                    onPressed: canGoHalftime
                        ? () => _confirmHalftime(context, controller)
                        : null,
                  ),
                  _MatchModeAction(
                    icon: Icons.flag_outlined,
                    label: 'Fin',
                    tooltip: 'Fin du match',
                    danger: true,
                    onPressed: () => _confirmEndMatch(context, controller),
                  ),
                  switch (session.state) {
                    MatchLiveState.running => _MatchModeAction(
                        icon: Icons.pause_outlined,
                        label: 'Pause',
                        onPressed: ClubRules.enabled(ClubFeature.livePause)
                            ? () => controller.setClockState('pause')
                            : null,
                      ),
                    MatchLiveState.paused => _MatchModeAction(
                        icon: Icons.play_arrow_outlined,
                        label: 'Reprendre',
                        onPressed: () => controller.setClockState('resume'),
                      ),
                    MatchLiveState.halftime => _MatchModeAction(
                        icon: Icons.play_arrow_outlined,
                        label: 'Reprise',
                        tooltip: 'Reprendre la 2ᵉ mi-temps',
                        onPressed: () =>
                            controller.setClockState('resume_second_half'),
                      ),
                    _ => const _MatchModeAction(
                        icon: Icons.pause_outlined,
                        label: 'Pause',
                        onPressed: null,
                      ),
                  },
                  Container(
                    width: 1,
                    height: 36,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: Theme.of(context).dividerColor,
                  ),
                ] else
                  const Spacer(flex: 4),
                _MatchModeAction(
                  icon: Icons.receipt_long_outlined,
                  label: 'Journal',
                  tooltip: 'Journal du match',
                  badgeCount: bundle.events.length,
                  onPressed: () =>
                      _openJournal(context, controller, scorerCandidates),
                ),
                if (canEdit)
                  _MatchModeAction(
                    icon: Icons.grid_view_outlined,
                    // « 4-3-3 offensif » ne tient pas : illisible sur téléphone.
                    label: formationForCode(lineup.formationCode)
                        .code
                        .split(' ')
                        .first,
                    tooltip: 'Changer de dispositif',
                    onPressed: setupControlsDisabled ||
                            !ClubRules.enabled(ClubFeature.liveFormationChanges)
                        ? null
                        : () => _onMatchMenu(
                              context,
                              'formation',
                              lineup,
                              controller,
                            ),
                  ),
                if (canEdit && ClubRules.enabled(ClubFeature.liveRestart))
                  _MatchModeAction(
                    icon: Icons.more_horiz,
                    label: 'Plus',
                    onPressed: () => _openMoreActions(context, controller),
                  ),
              ],
            ),
          ),
        ),
        // Juste sous le score : un but sans buteur. Placé sous le terrain,
        // il sortait de l'écran du téléphone et passait inaperçu.
        if (canEdit)
          for (final event in _goalsToAttribute)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
              child: _GoalToAttributeBar(
                event: event,
                onChoose: () => _pickGoalScorer(
                  context,
                  controller,
                  event,
                  scorerCandidates,
                ),
              ),
            ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
          child: pitchArea,
        ),
        if (ClubRules.enabled(ClubFeature.liveJournalExpanded))
          Padding(
            padding: const EdgeInsets.all(8),
            child: _LiveJournal(
              events: bundle.events,
              expanded: _journalExpanded,
              canEdit: canEdit,
              onExpandedChanged: (value) =>
                  setState(() => _journalExpanded = value),
              onEditScorer: (event) =>
                  _pickGoalScorer(context, controller, event, scorerCandidates),
              onEditAssist: (event) =>
                  _pickGoalAssist(context, controller, event, scorerCandidates),
              onDelete: (event) =>
                  _confirmDeleteEvent(context, controller, event),
            ),
          ),
        // Sous le terrain : changements en attente.
        if (canEdit && _pending.isNotEmpty)
          Material(
            color: Colors.transparent,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_pending.isNotEmpty)
                      _PendingSubstitutions(
                        pending: _pending,
                        nameOf: (participantId) =>
                            _nameOf(lineup, participantId),
                        busy: _saving,
                        onRemove: (pair) =>
                            setState(() => _pending.remove(pair)),
                        onClear: () => setState(_pending.clear),
                        onValidate: () => _validatePending(lineup, controller),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Pendant le match, seul un joueur du banc peut quitter la feuille : un
  /// joueur du terrain sort par un remplacement.
  Future<void> _removeBenchPlayer(
    MatchComposition lineup,
    MatchLiveStateController controller,
  ) async {
    if (!ClubRules.enabled(ClubFeature.liveRemovePlayers)) return;
    final removed = await showMatchLiveRemovePlayerPicker(
      context,
      candidates: lineup.entriesFor(MatchCompositionZone.bench),
      note: 'Pendant le match, seuls les joueurs du banc peuvent être '
          'retirés. Un joueur du terrain sort par un remplacement.',
    );
    if (removed == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await controller.saveLiveLineup(
        entries: lineupWithoutPlayer(lineup, removed),
        expectedLineupRevision: bundle.session.lineupRevision,
      );
      if (!mounted) return;
      _showMessage(context, '${removed.displayName} retiré du match.');
    } catch (_) {
      if (!mounted) return;
      // Le message « Action non confirmée » du Live suffit.
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onMatchMenu(
    BuildContext context,
    String value,
    MatchComposition lineup,
    MatchLiveStateController controller,
  ) async {
    switch (value) {
      case 'halftime':
        await _confirmHalftime(context, controller);
      case 'formation':
        final current = formationForCode(lineup.formationCode).code;
        final code = NouveauDesign.actif
            ? await choisisSystemeNuit(
                context,
                titre: 'Dispositif',
                code: current,
              )
            : await showDialog<String>(
                context: context,
                builder: (dialogContext) => SimpleDialog(
                  title: const Text('Dispositif'),
                  children: [
                    for (final formation in footballFormations)
                      SimpleDialogOption(
                        onPressed: () =>
                            Navigator.pop(dialogContext, formation.code),
                        child: Row(
                          children: [
                            Expanded(child: Text(formation.code)),
                            if (formation.code == current)
                              const Icon(Icons.check_outlined, size: 20),
                          ],
                        ),
                      ),
                  ],
                ),
              );
        if (code != null && mounted) {
          await _changeFormation(lineup, code, controller);
        }
      case 'add':
        await showMatchLiveAddPlayerSheet(context, ref, matchId: matchId);
      case 'restart':
        await _confirmRestart(context, controller);
      case 'end':
        await _confirmEndMatch(context, controller);
    }
  }

  /// Journal en volet par-dessus l'écran : il suit l'état du direct, pour
  /// qu'une suppression ou un buteur corrigé s'y voie tout de suite.
  Future<void> _openJournal(
    BuildContext context,
    MatchLiveStateController controller,
    List<MatchCompositionEntry> scorerCandidates,
  ) {
    if (NouveauDesign.actif) {
      return nuitFeuille<void>(
        context,
        titre: 'Journal du match',
        contenu: (_) => Consumer(
          builder: (_, ref, __) => _JournalNuit(
            events: ref
                    .watch(matchLiveStateProvider(matchId))
                    .valueOrNull
                    ?.events ??
                bundle.events,
            canEdit: canEdit,
            onAction: (action, event) => _onJournalAction(
              context,
              controller,
              scorerCandidates,
              action,
              event,
            ),
          ),
        ),
        bas: (context) =>
            NuitBouton.noir('Fermer', onTap: () => Navigator.pop(context)),
      );
    }
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .6,
        minChildSize: .3,
        maxChildSize: .92,
        builder: (_, scrollController) => Consumer(
          builder: (_, ref, __) {
            final events = ref
                    .watch(matchLiveStateProvider(matchId))
                    .valueOrNull
                    ?.events ??
                bundle.events;
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              child: _LiveJournal(
                events: events,
                expanded: true,
                canEdit: canEdit,
                onExpandedChanged: (_) {},
                onEditScorer: (event) => _pickGoalScorer(
                  context,
                  controller,
                  event,
                  scorerCandidates,
                ),
                onEditAssist: (event) => _pickGoalAssist(
                  context,
                  controller,
                  event,
                  scorerCandidates,
                ),
                onDelete: (event) =>
                    _confirmDeleteEvent(context, controller, event),
              ),
            );
          },
        ),
      ),
    );
  }

  MatchComposition _previewLineup(MatchComposition lineup) {
    if (_pending.isEmpty) return lineup;

    final positions = {
      for (final entry in lineup.entriesFor(MatchCompositionZone.field))
        entry.participantId: Offset(entry.x ?? .5, entry.y ?? .5),
    };
    final incomingOf = {
      for (final pair in _pending) pair.playerIn: pair.playerOut,
    };
    final outgoing = {for (final pair in _pending) pair.playerOut};
    var benchOrder = lineup.entriesFor(MatchCompositionZone.bench).length;

    return lineup.copyWith(
      entries: [
        for (final entry in lineup.entries)
          if (incomingOf.containsKey(entry.participantId))
            entry.moveTo(
              MatchCompositionZone.field,
              x: positions[incomingOf[entry.participantId]]?.dx ?? .5,
              y: positions[incomingOf[entry.participantId]]?.dy ?? .5,
            )
          else if (outgoing.contains(entry.participantId))
            entry.moveTo(MatchCompositionZone.bench, sortOrder: benchOrder++)
          else
            entry,
      ],
    );
  }

  bool _isPendingParticipant(String participantId) {
    return _pending.any(
      (pair) =>
          pair.playerIn == participantId || pair.playerOut == participantId,
    );
  }

  void _stage({
    required MatchCompositionEntry playerIn,
    required MatchCompositionEntry playerOut,
  }) {
    if (!ClubRules.enabled(ClubFeature.liveSubstitutions)) {
      return;
    }
    final alreadyUsed = _pending.any(
      (pair) =>
          pair.playerIn == playerIn.participantId ||
          pair.playerOut == playerIn.participantId ||
          pair.playerIn == playerOut.participantId ||
          pair.playerOut == playerOut.participantId,
    );
    if (alreadyUsed) {
      _showMessage(context, _alreadyPending);
      return;
    }
    setState(() {
      _pending.add((
        playerIn: playerIn.participantId,
        playerOut: playerOut.participantId,
      ));
    });
  }

  String _nameOf(MatchComposition lineup, String participantId) {
    for (final entry in lineup.entries) {
      if (entry.participantId == participantId) return entry.displayName;
    }
    return '?';
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _explainHowToSubstitute(BuildContext context) {
    _showMessage(
      context,
      'Glisse ce joueur sur le remplaçant qui entre, à gauche du terrain.',
    );
  }

  Future<void> _changeFormation(
    MatchComposition lineup,
    String formationCode,
    MatchLiveStateController controller,
  ) async {
    if (_saving || _savingFormation) return;
    if (_pending.isNotEmpty) {
      _showMessage(
        context,
        'Valide ou annule les remplacements en attente avant de changer de '
        'dispositif.',
      );
      return;
    }

    final currentCode = formationForCode(lineup.formationCode).code;
    final nextCode = formationForCode(formationCode).code;
    if (currentCode == nextCode) return;

    final changed = repositionLiveLineupForFormation(lineup, nextCode);
    setState(() => _savingFormation = true);
    try {
      await controller.changeFormation(
        formationCode: nextCode,
        entries: [for (final entry in changed.entries) entry.toRpcJson()],
        expectedLineupRevision: bundle.session.lineupRevision,
      );
      if (!mounted) return;
      _showMessage(context, 'Dispositif $nextCode appliqué.');
    } catch (_) {
      if (!mounted) return;
      // Le message « Action non confirmée » du Live suffit.
    } finally {
      if (mounted) setState(() => _savingFormation = false);
    }
  }

  Future<void> _validatePending(
    MatchComposition lineup,
    MatchLiveStateController controller,
  ) async {
    if (_pending.isEmpty || _saving) return;
    final pairs = [..._pending];

    final positions = {
      for (final entry in lineup.entriesFor(MatchCompositionZone.field))
        entry.participantId: Offset(entry.x ?? .5, entry.y ?? .5),
    };
    final incomingOf = {for (final p in pairs) p.playerIn: p.playerOut};
    final outgoing = {for (final p in pairs) p.playerOut};
    var benchOrder = lineup.entriesFor(MatchCompositionZone.bench).length;

    final entries = [
      for (final entry in lineup.entries)
        if (incomingOf.containsKey(entry.participantId))
          entry.moveTo(
            MatchCompositionZone.field,
            x: positions[incomingOf[entry.participantId]]?.dx ?? .5,
            y: positions[incomingOf[entry.participantId]]?.dy ?? .5,
          )
        else if (outgoing.contains(entry.participantId))
          entry.moveTo(MatchCompositionZone.bench, sortOrder: benchOrder++)
        else
          entry,
    ];

    setState(() => _saving = true);
    try {
      await controller.saveLiveLineup(
        entries: [for (final entry in entries) entry.toRpcJson()],
        expectedLineupRevision: bundle.session.lineupRevision,
        substitutions: pairs,
      );
      if (mounted) setState(() => _pending.clear());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickGoalScorer(
    BuildContext context,
    MatchLiveStateController controller,
    MatchLiveEvent event,
    List<MatchCompositionEntry> candidates,
  ) async {
    if (!ClubRules.enabled(ClubFeature.liveScorers)) return;
    final choice = await pickMatchLiveScorer(
      context,
      candidates: candidates,
      title:
          'Qui a marqué à la ${AppFormats.ordinalFeminine(event.minute)} minute\u00A0?',
      extraChoiceLabel:
          ClubRules.enabled(ClubFeature.liveOwnGoals) ? 'CSC adverse' : null,
      extraChoiceIcon: Icons.shield_moon_outlined,
      // Proposé seulement si le but est déjà attribué : c'est le moyen de
      // revenir en arrière sur un buteur désigné par erreur.
      clearChoiceLabel:
          event.needsScorer ? null : 'Effacer · buteur à désigner plus tard',
    );
    if (choice == null) return;
    if (choice == kMatchLiveExtraChoiceId) {
      await controller.setEventScorer(event.id, isOpponentOwnGoal: true);
      return;
    }
    if (choice == kMatchLiveClearChoiceId) {
      // Sans buteur, la passe décisive n'a plus de sens : elle part avec lui.
      await controller.setEventScorer(event.id);
      return;
    }
    if (!context.mounted) return;
    // Dans la foulée du buteur, on demande le passeur : c'est le moment où le
    // coach a l'action en tête. « Aucune » est proposé en premier pour que ça
    // reste une question d'une seconde.
    final assist = await _askAssist(
      context,
      candidates: candidates,
      scorerParticipantId: choice,
      minute: event.minute,
    );
    // Feuille fermée sans répondre : on garde la passe décisive déjà connue
    // quand le buteur n'a pas changé. S'il a changé, l'ancienne passe ne veut
    // plus rien dire (elle pourrait même désigner le nouveau buteur).
    final assistParticipantId = assist.answered
        ? assist.participantId
        : (choice == event.scorerParticipantId
            ? event.assistParticipantId
            : null);
    await controller.setEventScorer(
      event.id,
      scorerParticipantId: choice,
      assistParticipantId: assistParticipantId,
    );
  }

  /// Corriger la seule passe décisive, sans retoucher au buteur.
  Future<void> _pickGoalAssist(
    BuildContext context,
    MatchLiveStateController controller,
    MatchLiveEvent event,
    List<MatchCompositionEntry> candidates,
  ) async {
    if (!ClubRules.enabled(ClubFeature.liveAssists)) return;
    final scorer = event.scorerParticipantId;
    if (scorer == null) return;
    final assist = await _askAssist(
      context,
      candidates: candidates,
      scorerParticipantId: scorer,
      minute: event.minute,
    );
    // Fermer la feuille sans choisir ne doit rien effacer.
    if (!assist.answered) return;
    await controller.setEventScorer(
      event.id,
      scorerParticipantId: scorer,
      assistParticipantId: assist.participantId,
    );
  }

  /// Renvoie le participant crédité de la passe décisive. `answered` distingue
  /// « pas de passe décisive » d'une feuille fermée sans répondre. Le buteur ne
  /// peut pas se faire la passe à lui-même.
  Future<({bool answered, String? participantId})> _askAssist(
    BuildContext context, {
    required List<MatchCompositionEntry> candidates,
    required String scorerParticipantId,
    required int minute,
  }) async {
    if (!ClubRules.enabled(ClubFeature.liveAssists)) {
      return (answered: false, participantId: null);
    }
    final choice = await pickMatchLiveScorer(
      context,
      candidates: [
        for (final entry in candidates)
          if (entry.participantId != scorerParticipantId) entry,
      ],
      title: 'Passe décisive sur le but de la '
          '${AppFormats.ordinalFeminine(minute)} minute\u00A0?',
      icon: Icons.emoji_events_outlined,
      extraChoiceLabel: 'Aucune passe décisive',
      extraChoiceIcon: Icons.block_outlined,
    );
    if (choice == null) return (answered: false, participantId: null);
    if (choice == kMatchLiveExtraChoiceId) {
      return (answered: true, participantId: null);
    }
    return (answered: true, participantId: choice);
  }

  Future<void> _confirmDeleteEvent(
    BuildContext context,
    MatchLiveStateController controller,
    MatchLiveEvent event,
  ) async {
    final title = event.type == MatchLiveEventType.substitution
        ? 'Retirer ce remplacement\u00A0?'
        : 'Retirer ce but\u00A0?';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: Text(title),
        content: Text(liveEventSummary(event)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: PfButtonStyles.danger,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Retirer'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.deleteEvent(event.id);
    }
  }

  /// Un double appui sur Mi-temps ou Fin ouvrait deux confirmations.
  bool _confirmDialogOpen = false;

  Future<void> _confirmHalftime(
    BuildContext context,
    MatchLiveStateController controller,
  ) async {
    if (_confirmDialogOpen) return;
    _confirmDialogOpen = true;
    final bool? confirmed;
    try {
      confirmed = await _askHalftime(context);
    } finally {
      _confirmDialogOpen = false;
    }
    if (confirmed == true) {
      await controller.setClockState('halftime');
    }
  }

  Future<bool?> _askHalftime(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: const Text('Mi-temps\u00A0?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Mi-temps'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmEndMatch(
    BuildContext context,
    MatchLiveStateController controller,
  ) async {
    if (_confirmDialogOpen) return;
    _confirmDialogOpen = true;
    final bool? confirmed;
    try {
      confirmed = await _askEndMatch(context);
    } finally {
      _confirmDialogOpen = false;
    }
    if (confirmed == true) {
      await controller.endMatch();
    }
  }

  Future<bool?> _askEndMatch(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (context) => PfDialogue(
        scrollable: true,
        title: const Text('Fin du match\u00A0?'),
        // Le titre seul ne disait pas ce que l'appui déclenche.
        content: const Text(
          'Le chrono s’arrête et le score final est enregistré.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Terminer le match'),
          ),
        ],
      ),
    );
  }

  /// Actions rares et destructrices, à l'écart des boutons de match :
  /// « Remise à 0 » n'est plus collée à « Fin ».
  Future<void> _openMoreActions(
    BuildContext context,
    MatchLiveStateController controller,
  ) async {
    final restart = NouveauDesign.actif
        ? await nuitFeuille<bool>(
            context,
            titre: 'Plus',
            contenu: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                NuitBouton.noir(
                  'Remise à 0',
                  onTap: () => Navigator.pop(context, true),
                ),
                Text(
                  'Efface le chrono, les buts et les changements.',
                  style: NuitTexte.texte.enGris,
                ),
              ],
            ),
            bas: (context) =>
                NuitBouton.noir('Fermer', onTap: () => Navigator.pop(context)),
          )
        : await showModalBottomSheet<bool>(
            context: context,
            builder: (sheetContext) => SafeArea(
              child: ListTile(
                title: const Text('Remise à 0'),
                subtitle:
                    const Text('Efface le chrono, les buts et les changements'),
                onTap: () => Navigator.of(sheetContext).pop(true),
              ),
            ),
          );
    if (restart != true || !context.mounted) return;
    await _confirmRestart(context, controller);
  }

  Future<void> _confirmRestart(
    BuildContext context,
    MatchLiveStateController controller,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: const Text('Recommencer le match\u00A0?'),
        content: const Text(
          'Le chrono revient à zéro, et les buts et changements de ce '
          'Live sont effacés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: PfButtonStyles.danger,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Tout effacer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(_pending.clear);
    await controller.restartSession();
  }

  Future<void> _handlePitchDrop(
    BuildContext context,
    MatchLiveStateController controller,
    MatchComposition lineup,
    MatchCompositionEntry moving,
    FootballFormationSlot slot,
  ) async {
    if (moving.zone == MatchCompositionZone.field &&
        !ClubRules.enabled(ClubFeature.liveFormationChanges)) {
      return;
    }
    if (moving.zone != MatchCompositionZone.field &&
        !ClubRules.enabled(ClubFeature.liveSubstitutions)) {
      return;
    }
    if (_isPendingParticipant(moving.participantId)) {
      _showMessage(
        context,
        'Valide ou annule ce changement avant de déplacer ce joueur.',
      );
      return;
    }

    final currentAtSlot = lineup.entries
        .where((entry) => entry.zone == MatchCompositionZone.field)
        .cast<MatchCompositionEntry?>()
        .firstWhere(
          (entry) =>
              entry != null &&
              (Offset(entry.x ?? .5, entry.y ?? .5) - slot.position).distance <
                  .12,
          orElse: () => null,
        );

    if (currentAtSlot != null &&
        _isPendingParticipant(currentAtSlot.participantId)) {
      _showMessage(
        context,
        'Cette position fait déjà partie d’un changement en attente.',
      );
      return;
    }

    if (moving.zone != MatchCompositionZone.field) {
      if (currentAtSlot == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Dépose ce joueur sur un titulaire déjà sur le terrain pour '
              'faire une entrée.',
            ),
          ),
        );
        return;
      }
      _stage(playerIn: moving, playerOut: currentAtSlot);
      return;
    }

    final oldPosition = Offset(moving.x ?? .5, moving.y ?? .5);
    final entries = [
      for (final entry in lineup.entries)
        if (entry.participantId == moving.participantId)
          entry.moveTo(
            MatchCompositionZone.field,
            x: slot.position.dx,
            y: slot.position.dy,
          )
        else if (currentAtSlot != null &&
            entry.participantId == currentAtSlot.participantId)
          entry.moveTo(
            MatchCompositionZone.field,
            x: oldPosition.dx,
            y: oldPosition.dy,
          )
        else
          entry,
    ];
    await controller.saveLiveLineup(
      entries: [for (final entry in entries) entry.toRpcJson()],
      expectedLineupRevision: bundle.session.lineupRevision,
    );
  }
}
