import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/widgets/route_redirect.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/widgets/match_sheet_top_row.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_tab.dart';
import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/upcoming_match_prediction_page.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_info_tab.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/data/internal_match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/domain/formation_display.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/admin_squad_plan_page.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/compo_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_presentation.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/internal_team_composition_view.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_composition_video.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/stadium_video.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_board_card.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class MatchLineupPage extends ConsumerWidget {
  const MatchLineupPage({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queryParameters = GoRouterState.of(context).uri.queryParameters;
    final matchInfo = ref.watch(matchInfoProvider(matchId)).valueOrNull;
    // Un match annulé n'a plus de fiche : une notification ou un lien
    // antérieur à l'annulation mène au calendrier, sur sa carte qui
    // l'annonce.
    if (matchInfo?.isCancelled ?? false) {
      return Scaffold(body: RouteRedirect('/matches?match=$matchId'));
    }
    final tooFarAway = isMatchTooFarAway(
      matchInfo?.kickoffAt,
      availabilityOpensAt: matchInfo?.availabilityOpensAt,
    );
    // Le calendrier demande la fiche réduite avant J-6 : des disponibilités
    // déjà ouvertes donnent droit à la fiche complète.
    if (queryParameters['infoOnly'] == 'true' &&
        (matchInfo == null || tooFarAway)) {
      return _MatchInfoOnlyPage(matchId: matchId);
    }

    // Sans le module de gestion sportive, il n'y a ni effectif ni compo : on
    // ne prive pas le joueur de son prono pour autant. La fenêtre de saisie
    // reste protégée côté Supabase, y compris à T-15.
    if (!ref.watch(sportsManagementEnabledProvider)) {
      return UpcomingMatchPredictionPage(matchId: matchId);
    }

    final requestedSection = queryParameters['section'];
    final section = switch (requestedSection) {
      'info' => 'info',
      'composition' => 'composition',
      'live' => 'live',
      'prediction' => 'prediction',
      _ => 'effectif',
    };
    final isAdmin = ref.watch(isAdminViewProvider);
    final isInternal = matchInfo?.isInternal ?? false;

    // Une seule frontière temporelle : à T-15 le prono disparaît au moment
    // exact où le Live devient disponible.
    final liveTooEarly = isMatchLiveTooEarly(matchInfo?.kickoffAt);
    final predictionClosed = isMatchPredictionClosed(matchInfo?.kickoffAt) ||
        !(ref.watch(clubModuleStateProvider(ClubModule.predictions)) ?? true);

    if (isAdmin) {
      final adminSection = section == 'prediction' && predictionClosed
          ? (!isInternal && !liveTooEarly ? 'live' : 'effectif')
          : section == 'live' && (isInternal || liveTooEarly)
              ? 'effectif'
              : section;
      return NotificationSeenMarker(
        matchId: matchId,
        kinds: notificationKindsForMatchSection(adminSection),
        child: AdminSquadPlanPage(
          initialMatchId: matchId,
          initialStep: adminSection,
          showPredictionStep: !isInternal && !predictionClosed,
          fromNotification:
              queryParameters['from'] == compositionOpenedFromNotification,
        ),
      );
    }

    // Avant J-6 à midi, seul l'onglet Info est disponible, sauf si les
    // disponibilités ont été ouvertes plus tôt. À partir de T-15,
    // une URL directe vers Prono est redirigée vers Live plutôt que d'afficher
    // un module désormais fermé.
    final resolvedSection = tooFarAway
        ? 'info'
        : section == 'live' && (isInternal || liveTooEarly)
            ? 'effectif'
            : section == 'prediction' && (isInternal || predictionClosed)
                ? (!isInternal && !liveTooEarly ? 'live' : 'effectif')
                : section;

    // À partir de T-15 le Live s'ouvre en premier, mais les onglets Info /
    // Effectif / Compo restent accessibles.
    final showInfo = resolvedSection == 'info';
    final showEffectif = resolvedSection == 'effectif';
    final showComposition = resolvedSection == 'composition';
    final showLive = resolvedSection == 'live';
    final showPrediction = resolvedSection == 'prediction';

    Future<void> refresh() async {
      ref
        ..invalidate(matchCoreProvider(matchId))
        ..invalidate(upcomingMatchFixtureProvider(matchId))
        ..invalidate(publishedMatchCompositionProvider(matchId))
        ..invalidate(internalMatchCompositionProvider(matchId))
        ..invalidate(matchAvailabilityBoardProvider(matchId))
        ..invalidate(matchInfoProvider(matchId))
        ..invalidate(inlineMatchPredictionProvider(matchId));
      await Future.wait([
        ref.read(upcomingMatchFixtureProvider(matchId).future),
        if (showComposition)
          ref.read(publishedMatchCompositionProvider(matchId).future),
        if (showEffectif)
          ref.read(matchAvailabilityBoardProvider(matchId).future),
        if (showInfo) ref.read(matchInfoProvider(matchId).future),
        if (showPrediction)
          ref.read(inlineMatchPredictionProvider(matchId).future),
      ]);
    }

    final sections = <(String, String)>[
      ('info', 'Info'),
      if (!tooFarAway) ('effectif', 'Effectif'),
      if (!tooFarAway) ('composition', 'Compo'),
      if (!isInternal && !tooFarAway && !liveTooEarly) ('live', 'Live'),
      if (!isInternal && !tooFarAway && !predictionClosed)
        ('prediction', 'Prono'),
    ];

    Future<void> select(String next) async {
      // La vidéo de la compo peut se lancer à l'arrivée : l'appui la débloque
      // sur iPhone.
      if (next == 'composition') primeStadiumVideo();
      // Compte rendu (saisi par le coach dans l'onglet Live) ou pronostic :
      // changer d'onglet l'efface.
      final leave = await confirmLeaving(context, Navigator.of(context));
      if (!leave || !context.mounted) return;
      final adresse = '/matches/$matchId/lineup?section=$next';
      // Nouveau design : la page d'où l'on vient reste dessous, « Retour » y
      // ramène depuis n'importe quel onglet.
      if (NouveauDesign.actif && Navigator.of(context).canPop()) {
        context.replace(
          adresse,
          extra: GoRouterState.of(context).extra,
        );
      } else {
        context.go(adresse);
      }
    }

    final panels = <Widget>[
      if (showInfo) MatchInfoTab(matchId: matchId),
      if (showEffectif)
        MatchAvailabilityBoardCard(
          matchId: matchId,
          showAfterComposition: true,
        ),
      if (showEffectif && NouveauDesign.actif) ...[
        if (!isInternal)
          MorceauNuit(
            PieceNuit.panneau,
            rang: 4,
            child: VoirListeNuit(onTap: () => context.push('/waitlist')),
          ),
      ] else if (showEffectif)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const ValueKey('match-effectif-waitlist-readonly'),
            onPressed: () => context.push('/waitlist'),
            child: const Text('Voir la liste d’attente'),
          ),
        ),
      if (showComposition && isInternal)
        InternalTeamCompositionView(
          matchId: matchId,
          editable: false,
        )
      else if (showComposition)
        PlayerCompositionTab(
          matchId: matchId,
          fromNotification:
              queryParameters['from'] == compositionOpenedFromNotification,
          lineupBuilder: (landing) => PublishedLineupPreview(
            matchId: matchId,
            expanded: true,
            fallbackToEffectif: false,
            emptyMessage: 'Composition non publiée.',
            landing: landing,
          ),
        ),
      if (showLive) MatchLiveTab(matchId: matchId),
      if (showPrediction) InlineMatchPredictionCard(matchId: matchId),
    ];

    if (NouveauDesign.actif) {
      return NotificationSeenMarker(
        matchId: matchId,
        kinds: notificationKindsForMatchSection(resolvedSection),
        child: FicheNuit(
          surTire: refresh,
          cote: true,
          fenetre: UpcomingMatchFixtureHeader(
            matchId: matchId,
            bottomSpacing: NuitMesures.espace,
          ),
          bas: showInfo ? MaReponseNuit(matchId: matchId) : null,
          enfants: [
            // Trop tôt : il n'y a qu'Info, donc aucun onglet.
            if (sections.length > 1)
              TraceNuit(
                PieceNuit.onglets,
                child: MorceauNuit(
                  PieceNuit.onglets,
                  child: NuitOnglets<String>(
                    nom: 'Le match',
                    choix: sections,
                    valeur: resolvedSection,
                    onChange: select,
                  ),
                ),
              ),
            GlisseOnglet(
              onglet: sections.indexWhere((s) => s.$1 == resolvedSection),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Info et Effectif font arriver leurs bulles une à une.
                  if (showInfo || showEffectif || showPrediction)
                    PanDroit(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: showPrediction
                            ? [
                                for (final p in panels)
                                  MorceauNuit(PieceNuit.panneau, child: p),
                              ]
                            : panels,
                      ),
                    )
                  else
                    for (final p in panels)
                      MorceauNuit(PieceNuit.panneau, child: p),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return NotificationSeenMarker(
      matchId: matchId,
      kinds: notificationKindsForMatchSection(resolvedSection),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: refresh,
            child: MatchSheetListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenGutter,
                AppSpacing.sectionGap,
                AppSpacing.screenGutter,
                40,
              ),
              children: [
                MatchSheetTopRow(
                  header: UpcomingMatchFixtureHeader(
                    matchId: matchId,
                    bottomSpacing: 0,
                  ),
                ),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    for (final (value, label) in sections)
                      ButtonSegment(value: value, label: Text(label)),
                  ],
                  selected: {resolvedSection},
                  onSelectionChanged: (selection) => select(selection.first),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                ...panels,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MatchInfoOnlyPage extends ConsumerWidget {
  const _MatchInfoOnlyPage({required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> refresh() async {
      ref
        ..invalidate(matchCoreProvider(matchId))
        ..invalidate(upcomingMatchFixtureProvider(matchId))
        ..invalidate(matchInfoProvider(matchId));
      await Future.wait([
        ref.read(upcomingMatchFixtureProvider(matchId).future),
        ref.read(matchInfoProvider(matchId).future),
      ]);
    }

    if (NouveauDesign.actif) {
      return FicheNuit(
        surTire: refresh,
        cote: true,
        fenetre: UpcomingMatchFixtureHeader(
          matchId: matchId,
          bottomSpacing: NuitMesures.espace,
        ),
        bas: MaReponseNuit(matchId: matchId),
        enfants: [PanDroit(child: MatchInfoTab(matchId: matchId))],
      );
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: MatchSheetListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenGutter,
              AppSpacing.sectionGap,
              AppSpacing.screenGutter,
              40,
            ),
            children: [
              MatchSheetTopRow(
                header: UpcomingMatchFixtureHeader(
                  matchId: matchId,
                  bottomSpacing: 0,
                ),
              ),
              MatchInfoTab(matchId: matchId),
            ],
          ),
        ),
      ),
    );
  }
}

class PublishedLineupCard extends ConsumerWidget {
  const PublishedLineupCard({
    super.key,
    required this.matchId,
    this.bottomSpacing = 0,
    this.showAvailabilityFlow = true,
  });

  final String matchId;
  final double bottomSpacing;
  final bool showAvailabilityFlow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(sportsManagementEnabledProvider)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showAvailabilityFlow)
              MatchAvailabilitySelector(
                matchId: matchId,
                bottomSpacing: AppSpacing.sectionGap,
              ),
            PublishedLineupPreview(matchId: matchId, showLists: true),
          ],
        ),
      ),
    );
  }
}

class PublishedLineupPreview extends ConsumerWidget {
  const PublishedLineupPreview({
    super.key,
    required this.matchId,
    this.embeddedOnDark = false,
    this.topSpacing = 0,
    this.bottomSpacing = 0,
    this.showLists = false,
    this.expanded = false,
    this.fallbackToEffectif = true,
    this.emptyMessage,
    this.landing,
  });

  final String matchId;
  final bool embeddedOnDark;
  final double topSpacing;
  final double bottomSpacing;
  final bool showLists;
  final bool expanded;
  final bool fallbackToEffectif;
  final String? emptyMessage;

  /// Repères du terrain pour la vidéo de la compo, qui s'y pose.
  final CompositionLanding? landing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lineup = ref.watch(publishedMatchCompositionProvider(matchId));
    if (NouveauDesign.actif && !fallbackToEffectif) return _nuit(ref, lineup);
    return Padding(
      padding: EdgeInsets.only(top: topSpacing, bottom: bottomSpacing),
      child: lineup.when(
        loading: () => const SizedBox(height: 120, child: PfLoader.inline()),
        error: (_, __) => PfInlineErrorRetry(
          message: 'Composition momentanément indisponible.',
          onRetry: () =>
              ref.invalidate(publishedMatchCompositionProvider(matchId)),
        ),
        data: (composition) {
          if (composition == null) {
            if (fallbackToEffectif) {
              return MatchAvailabilityBoardCard(
                matchId: matchId,
                compact: true,
              );
            }
            return Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Text(emptyMessage ?? 'Composition non publiée.'),
              ),
            );
          }
          final board =
              ref.watch(matchAvailabilityBoardProvider(matchId)).valueOrNull;
          final beforeKickoff =
              board == null || ServerClock.now().isBefore(board.kickoffAt);
          const Color? foreground = null;
          const Color? secondary = null;
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.groups_2_outlined, color: foreground),
                  const SizedBox(width: AppSpacing.contentGap),
                  Expanded(
                    child: Text(
                      'Composition',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w400,
                          ),
                    ),
                  ),
                  if (composition.formationCode != null)
                    Text(
                      composition.formationCode!,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: secondary,
                            fontWeight: FontWeight.w400,
                          ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.microGap),
              Text(
                'Composition publiée',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: secondary, fontWeight: FontWeight.w400),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              Text(
                'Remplaçants (${composition.benchCount})',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w400),
              ),
              const SizedBox(height: AppSpacing.contentGap),
              MatchCompositionKitScope(
                matchId: matchId,
                child: CompositionPitchWithBench(
                  key: landing?.area,
                  pitchKey: landing?.pitch,
                  field: alignFieldToFormation(
                    composition.formationCode,
                    composition.entriesFor(MatchCompositionZone.field),
                  ),
                  bench: composition.entriesFor(MatchCompositionZone.bench),
                  maxWidth: expanded ? 520 : 420,
                ),
              ),
              if (showLists && beforeKickoff) ...[
                const SizedBox(height: AppSpacing.sectionGap),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(
                    top: AppSpacing.contentGap,
                  ),
                  leading: Icon(Icons.list_alt_outlined, color: foreground),
                  title: Text(
                    'Voir les listes',
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  children: [
                    MatchAvailabilityBoardCard(
                      matchId: matchId,
                      compact: true,
                      showAfterComposition: true,
                    ),
                  ],
                ),
              ],
            ],
          );
          if (embeddedOnDark) {
            return Container(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              decoration: BoxDecoration(
                color: AppTheme.background.withValues(alpha: .35),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppTheme.primary.withValues(alpha: .28),
                ),
              ),
              child: content,
            );
          }
          return Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              child: content,
            ),
          );
        },
      ),
    );
  }

  Widget _nuit(WidgetRef ref, AsyncValue<MatchComposition?> lineup) =>
      lineup.when(
        loading: () => const PfDelayedReveal(child: NuitSeule.attend()),
        error: (_, __) => NuitPanne(
          texte: 'Composition momentanément indisponible.',
          surReessaie: () =>
              ref.invalidate(publishedMatchCompositionProvider(matchId)),
        ),
        data: (composition) => composition == null
            ? PhraseNuit(emptyMessage ?? 'Composition non publiée.')
            : CompoPublieeNuit(
                matchId: matchId,
                onze: alignFieldToFormation(
                  composition.formationCode,
                  composition.entriesFor(MatchCompositionZone.field),
                ),
                banc: composition.entriesFor(MatchCompositionZone.bench),
                landing: landing,
              ),
      );
}
