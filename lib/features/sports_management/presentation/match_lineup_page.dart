import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/widgets/route_redirect.dart';
import 'package:petit_filet/core/utils/match_window.dart';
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
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_presentation.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/internal_team_composition_view.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_composition_video.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_board_card.dart';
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
      // Compte rendu (saisi par le coach dans l'onglet Live) ou pronostic :
      // changer d'onglet l'efface.
      final leave = await confirmLeaving(context, Navigator.of(context));
      if (!leave || !context.mounted) return;
      final adresse = '/matches/$matchId/lineup?section=$next';
      // La page d'où l'on vient reste dessous, « Retour » y
      // ramène depuis n'importe quel onglet.
      if (Navigator.of(context).canPop()) {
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
      if (showEffectif) ...[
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
            emptyMessage: 'Composition non publiée.',
            landing: landing,
          ),
        ),
      if (showLive) MatchLiveTab(matchId: matchId),
      if (showPrediction) InlineMatchPredictionCard(matchId: matchId),
    ];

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
}

class PublishedLineupPreview extends ConsumerWidget {
  const PublishedLineupPreview({
    super.key,
    required this.matchId,
    this.emptyMessage,
    this.landing,
  });

  final String matchId;
  final String? emptyMessage;

  /// Repères du terrain pour la vidéo de la compo, qui s'y pose.
  final CompositionLanding? landing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lineup = ref.watch(publishedMatchCompositionProvider(matchId));
    return lineup.when(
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
}
