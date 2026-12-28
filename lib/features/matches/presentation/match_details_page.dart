import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_termine_nuit.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/widgets/collapsible_section_card.dart';
import 'package:petit_filet/core/widgets/match_detail_header_card.dart';
import 'package:petit_filet/core/widgets/match_sheet_top_row.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/presentation/name_with_badges.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_faits_du_match_card.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/completed_match_composition_card.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/motm_vote_sheet.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/stadium_video.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';

int compareMatchPredictionResultsForDisplay(
  MatchPredictionResult a,
  MatchPredictionResult b, {
  required String? currentProfileId,
}) {
  final pointsComparison = b.points.compareTo(a.points);
  if (pointsComparison != 0) return pointsComparison;

  final aIsCurrent =
      currentProfileId != null && a.profileId == currentProfileId;
  final bIsCurrent =
      currentProfileId != null && b.profileId == currentProfileId;
  if (aIsCurrent != bIsCurrent) return aIsCurrent ? -1 : 1;

  final nameComparison = compareNames(a.name, b.name);
  if (nameComparison != 0) return nameComparison;

  // Deterministic fallback for duplicate display names.
  return a.profileId.compareTo(b.profileId);
}

class MatchDetailsPage extends ConsumerWidget {
  const MatchDetailsPage({
    super.key,
    required this.matchId,
    this.openMotmVote = false,
    this.envol,
  });

  final String matchId;

  /// Le compte rendu vient d'être validé : son score s'envole jusqu'ici.
  final EnvolNuit? envol;

  /// Ouvre la feuille de vote Homme du match dès l'affichage (lien d'une
  /// notification vers `/matches/<id>/vote`).
  final bool openMotmVote;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _AccueilleLeScore(
        matchId: matchId,
        envol: envol,
        child: _OpenMotmVoteOnce(
          matchId: matchId,
          enabled: openMotmVote,
          child: _buildPage(context, ref),
        ),
      );

  Widget _buildPage(BuildContext context, WidgetRef ref) {
    final detailsAsync = ref.watch(matchDetailsProvider(matchId));
    final isAdmin = ref.watch(isAdminViewProvider);
    final sportsEnabled = ref.watch(sportsManagementEnabledProvider);
    // `null` : réglages du club pas encore lus (démarrage à froid). Ce n'est
    // pas « coupé » : on attend au lieu d'afficher « indisponible ».
    final sportsKnown = ref.watch(sportsManagementRoutingStateProvider) != null;
    final currentProfileId = ref.watch(
      authControllerProvider.select((state) => state.profile?.id),
    );
    final predictionsEnabled = ref.watch(
      clubModuleEnabledProvider(ClubModule.predictions),
    );
    final motmEnabled = ref.watch(
      clubModuleEnabledProvider(ClubModule.manOfTheMatch),
    );

    // Composition et faits du match sont des blocs de la liste qui ne
    // restent construits que tant qu'ils sont proches de l'écran. Sans
    // écoute ici, leurs données se libèrent dès qu'on défile plus bas, puis
    // se rechargent en remontant : le bloc repart à hauteur nulle et fait
    // sauter le défilement. On les garde donc en vie tant que la page est
    // ouverte.
    if (sportsEnabled) {
      void keepAlive(Object? _, Object? __) {}
      ref
        ..listen(publishedMatchCompositionProvider(matchId), keepAlive)
        ..listen(matchGoalActionsProvider(matchId), keepAlive);
    }

    // Hors ligne, la demande reste en attente : on le dit au lieu d'une barre
    // de chargement sans fin, puis on relit au retour du réseau.
    final offline = ref.watch(onlineStatusProvider).valueOrNull == false;
    ref.listen<AsyncValue<bool>>(onlineStatusProvider, (previous, next) {
      if (previous?.valueOrNull == false && next.valueOrNull == true) {
        ref.invalidate(matchDetailsProvider(matchId));
      }
    });

    Future<void> refresh() async {
      await ref.read(featureFlagsControllerProvider.notifier).refresh();
      ref
        ..invalidate(matchDetailsProvider(matchId))
        ..invalidate(publishedMatchCompositionProvider(matchId))
        ..invalidate(matchGoalActionsProvider(matchId))
        ..invalidate(sportMotmVoteProvider(matchId));
      await ref.read(matchDetailsProvider(matchId).future);
    }

    bool liveOpen(MatchDetailsData details) =>
        details.matchType != 'entre_nous' &&
        isMatchDirectShortcutVisible(
          status: details.status,
          kickoffAt: details.kickoffAt,
        );

    // Le vote et le classement ne concernent qu'un match validé.
    final details = detailsAsync.valueOrNull;
    final vote = details != null &&
            details.isValidated &&
            !details.isCancelled &&
            sportsEnabled &&
            motmEnabled
        ? ref.watch(sportMotmVoteProvider(matchId)).valueOrNull
        : null;
    final motmActionLabel = vote != null && vote.isOpen && vote.isEligibleVoter
        ? (vote.hasVoted ? 'Vote enregistré' : 'Voter pour l’Homme du match')
        : null;

    /// Ce qui suit la fenêtre d'un match validé.
    List<Widget> termine(MatchDetailsData details, {required double ecart}) => [
          _CompletedCompositionCard(
            matchId: matchId,
            sportsEnabled: sportsEnabled,
          ),
          _CompletedFactsSection(
            matchId: matchId,
            sportsEnabled: sportsEnabled,
            ownIsHome: details.location == 'domicile',
          ),
          if (vote != null && vote.isClosed && vote.winners.isNotEmpty)
            _MotmVotesCard(matchId: matchId, vote: vote),
          if (predictionsEnabled && details.predictions.isNotEmpty) ...[
            SizedBox(height: ecart),
            _PredictionsTable(
              matchId: matchId,
              predictions: details.predictions,
              actualOwn: details.scoreOwn ?? 0,
              actualOpponent: details.scoreOpponent ?? 0,
              isHome: details.location == 'domicile',
              currentProfileId: currentProfileId,
            ),
          ],
          if (isAdmin) ...[
            SizedBox(height: ecart),
            _PostgameAdminActions(
              details: details,
              matchId: matchId,
              sportsEnabled: sportsEnabled,
            ),
          ],
        ];

    if (NouveauDesign.actif) {
      return detailsAsync.when(
        loading: () => FicheNuit(
          surTire: refresh,
          enfants: [
            const SizedBox(height: 120),
            if (offline)
              const NuitSeule(
                key: Key('match-offline'),
                icone: NuitIcones.sansReseau,
                titre: 'Indisponible hors ligne',
                texte: 'Ce match s’affichera dès le retour du réseau.',
              )
            else
              const NuitSeule.attend(),
          ],
        ),
        error: (error, _) => FicheNuit(
          surTire: refresh,
          enfants: [
            const SizedBox(height: 60),
            if (error is MatchNotFoundException)
              NuitSeule(
                key: const Key('match-not-found'),
                icone: NuitIcones.absence,
                titre: error.message,
                texte: 'Il a peut-être été supprimé, ou le lien est '
                    'incorrect.',
                bouton: NuitBouton.rouge(
                  'Retour au calendrier',
                  onTap: () => context.go('/matches'),
                ),
              )
            else
              PfInlineErrorRetry(
                message: humanizeError(error),
                onRetry: () => ref.invalidate(matchDetailsProvider(matchId)),
              ),
          ],
        ),
        data: (details) => FicheNuit(
          surTire: refresh,
          cote: details.isValidated && !details.isCancelled,
          fenetre: Padding(
            padding: const EdgeInsets.only(bottom: NuitMesures.espace),
            child: details.isValidated && !details.isCancelled
                ? _CompletedHeader(
                    details: details,
                    motmActionLabel: motmActionLabel,
                    onMotmTap: () => showMotmVoteSheet(context, matchId),
                  )
                : _UpcomingHeader(details: details),
          ),
          enfants: [
            if (details.isCancelled)
              const CancelledMatchBanner()
            else if (details.isValidated)
              // D'un seul bloc : rien ne se recharge quand on remonte.
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, bloc) in termine(details, ecart: 0).indexed)
                    // Le banc et le terrain ont leur propre trajet.
                    i == 0
                        ? PanDroit(reserve: 32, child: bloc)
                        : MorceauNuit(PieceNuit.bloc, rang: i, child: bloc),
                ],
              )
            else if (sportsEnabled)
              _UpcomingModules(
                matchId: matchId,
                isAdmin: isAdmin,
                liveOpen: liveOpen(details),
              )
            else if (!sportsKnown)
              const NuitSeule.attend()
            else
              const NuitAvis(
                texte: 'Gestion sportive indisponible.',
                icone: NuitIcones.info,
                or: false,
              ),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: detailsAsync.when(
            loading: () => MatchSheetListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                const MatchSheetTopRow(),
                if (offline)
                  const PfEmptyState(
                    key: Key('match-offline'),
                    icon: Icons.cloud_off_outlined,
                    title: 'Indisponible hors ligne',
                    message: 'Ce match s’affichera dès le retour du réseau.',
                    tone: PfEmptyTone.warning,
                  )
                else ...const [
                  SizedBox(height: 170),
                  Center(child: PfProgressIndicator()),
                ],
              ],
            ),
            error: (error, _) => MatchSheetListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                const MatchSheetTopRow(),
                if (error is MatchNotFoundException)
                  PfEmptyState(
                    key: const Key('match-not-found'),
                    icon: Icons.event_busy_outlined,
                    title: error.message,
                    message: 'Il a peut-être été supprimé, ou le lien est '
                        'incorrect.',
                    action: FilledButton(
                      onPressed: () => context.go('/matches'),
                      child: const Text('Retour au calendrier'),
                    ),
                  )
                else
                  PfInlineErrorRetry(
                    message: humanizeError(error),
                    onRetry: () =>
                        ref.invalidate(matchDetailsProvider(matchId)),
                  ),
              ],
            ),
            data: (details) {
              // Match annulé : la fiche le dit clairement et ne propose plus
              // rien (ni direct, ni effectif, ni composition, ni pronostic).
              if (details.isCancelled) {
                return MatchSheetListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    MatchSheetTopRow(
                      header: _UpcomingHeader(details: details),
                      bottomSpacing: 0,
                    ),
                    const SizedBox(height: 16),
                    const CancelledMatchBanner(),
                  ],
                );
              }
              if (!details.isValidated) {
                return MatchSheetListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    MatchSheetTopRow(
                      header: _UpcomingHeader(details: details),
                      bottomSpacing: 0,
                    ),
                    const SizedBox(height: 16),
                    if (sportsEnabled)
                      _UpcomingModules(
                        matchId: matchId,
                        isAdmin: isAdmin,
                        liveOpen: liveOpen(details),
                      )
                    else if (!sportsKnown)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: PfProgressIndicator()),
                      )
                    else
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('Gestion sportive indisponible.'),
                        ),
                      ),
                  ],
                );
              }

              return MatchSheetListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  MatchSheetTopRow(
                    bottomSpacing: 0,
                    header: _CompletedHeader(
                      details: details,
                      motmActionLabel: motmActionLabel,
                      onMotmTap: () => showMotmVoteSheet(context, matchId),
                    ),
                  ),
                  ...termine(details, ecart: 16),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Le compte rendu vient d'être validé : la saisie reste en image devant la page
/// jusqu'à ce que tout ce qu'elle montre soit lu, puis le score arrive.
class _AccueilleLeScore extends ConsumerStatefulWidget {
  const _AccueilleLeScore({
    required this.matchId,
    required this.envol,
    required this.child,
  });

  final String matchId;
  final EnvolNuit? envol;
  final Widget child;

  @override
  ConsumerState<_AccueilleLeScore> createState() => _AccueilleLeScoreState();
}

class _AccueilleLeScoreState extends ConsumerState<_AccueilleLeScore> {
  /// Une fois suffit : le direct peut tout faire relire entre-temps.
  final _lus = <Object>{};

  bool _lu(ProviderListenable<AsyncValue<Object?>> donnee) =>
      _lus.contains(donnee) ||
      (!ref.watch(donnee).isLoading && _lus.add(donnee));

  bool _toutLu() {
    final matchId = widget.matchId;
    final sport = ref.watch(sportsManagementEnabledProvider);
    final vote = ref.watch(
          clubModuleEnabledProvider(ClubModule.manOfTheMatch),
        ) ||
        ref.watch(isAdminViewProvider);
    // Tout se lit en même temps, pas l'un après l'autre.
    return [
      _lu(matchDetailsProvider(matchId)),
      if (sport) ...[
        _lu(publishedMatchCompositionProvider(matchId)),
        _lu(matchGoalActionsProvider(matchId)),
        if (vote) _lu(sportMotmVoteProvider(matchId)),
      ],
    ].every((lu) => lu);
  }

  @override
  Widget build(BuildContext context) => SceneEnvol(
        envol: widget.envol,
        pret: widget.envol != null && _toutLu(),
        child: widget.child,
      );
}

/// Ouvre une seule fois la feuille de vote à l'affichage de la fiche.
class _OpenMotmVoteOnce extends StatefulWidget {
  const _OpenMotmVoteOnce({
    required this.matchId,
    required this.enabled,
    required this.child,
  });

  final String matchId;
  final bool enabled;
  final Widget child;

  @override
  State<_OpenMotmVoteOnce> createState() => _OpenMotmVoteOnceState();
}

class _OpenMotmVoteOnceState extends State<_OpenMotmVoteOnce> {
  @override
  void initState() {
    super.initState();
    if (!widget.enabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showMotmVoteSheet(context, widget.matchId);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PostgameAdminActions extends ConsumerWidget {
  const _PostgameAdminActions({
    required this.details,
    required this.matchId,
    required this.sportsEnabled,
  });

  final MatchDetailsData details;
  final String matchId;
  final bool sportsEnabled;

  Widget _actions(BuildContext context, DateTime deadline) {
    void modifie() => context.push('/matches/$matchId/finalize');
    const texte = 'Modifier les statistiques';
    return _PostgameDeadlineGate(
      deadline: deadline,
      child: NouveauDesign.actif
          ? LigneBoutonNuit(texte, onTap: modifie)
          : FilledButton(onPressed: modifie, child: const Text(texte)),
    );
  }

  DateTime? _deadlineFromVote(DateTime anchor, Object? rawVote) {
    final vote = rawVote;
    if (vote == null) return anchor;

    var deadline = anchor;
    if (vote case final dynamic typedVote) {
      final closesAt = typedVote.closesAt as DateTime?;
      if (closesAt != null && closesAt.isBefore(deadline)) {
        deadline = closesAt;
      }
      final isClosed = typedVote.isClosed == true;
      final closedAt = isClosed ? typedVote.closedAt as DateTime? : null;
      if (closedAt != null && closedAt.isBefore(deadline)) {
        deadline = closedAt;
      }
    }
    return deadline;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (details.status == 'archive') return const SizedBox.shrink();

    final validatedAt = details.resultValidatedAt;
    if (validatedAt == null) return const SizedBox.shrink();
    // Délai de correction réglé par le club (24 h par défaut).
    final anchor = validatedAt.add(ClubRules.correctionWindow);

    if (!sportsEnabled) return _actions(context, anchor);

    return ref.watch(sportMotmVoteProvider(matchId)).when(
          loading: () => const SizedBox(height: 64, child: PfLoader.inline()),
          error: (_, __) => PfInlineErrorRetry(
            message: 'Les boutons de correction sont momentanément '
                'indisponibles.',
            onRetry: () => ref.invalidate(sportMotmVoteProvider(matchId)),
          ),
          data: (vote) {
            final deadline = _deadlineFromVote(anchor, vote);
            if (deadline == null) return const SizedBox.shrink();
            return _actions(context, deadline);
          },
        );
  }
}

/// Efface la chronologie rapportée par le Live quand celui-ci a été mal
/// rempli. Le bouton n'apparaît que s'il y a effectivement des faits à
/// supprimer, et ne touche à rien d'autre que ces faits.
class _PostgameDeadlineGate extends StatefulWidget {
  const _PostgameDeadlineGate({required this.deadline, required this.child});

  final DateTime deadline;
  final Widget child;

  @override
  State<_PostgameDeadlineGate> createState() => _PostgameDeadlineGateState();
}

class _PostgameDeadlineGateState extends State<_PostgameDeadlineGate> {
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scheduleDeadlineRefresh();
  }

  @override
  void didUpdateWidget(covariant _PostgameDeadlineGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.deadline.isAtSameMomentAs(widget.deadline)) {
      _scheduleDeadlineRefresh();
    }
  }

  void _scheduleDeadlineRefresh() {
    final generation = ++_generation;
    final delay = widget.deadline.difference(ServerClock.now());
    if (delay <= Duration.zero) return;

    Future<void>.delayed(delay, () {
      if (!mounted || generation != _generation) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _generation += 1;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ServerClock.now().isBefore(widget.deadline)) {
      return const SizedBox.shrink();
    }
    return widget.child;
  }
}

/// La fenêtre d'un match validé : le score, et le vote tant qu'il est ouvert.
class _CompletedHeader extends StatelessWidget {
  const _CompletedHeader({
    required this.details,
    required this.motmActionLabel,
    required this.onMotmTap,
  });

  final MatchDetailsData details;
  final String? motmActionLabel;
  final VoidCallback onMotmTap;

  @override
  Widget build(BuildContext context) => MatchDetailHeaderCard(
        homeName: details.location == 'domicile'
            ? ClubIdentity.name
            : details.opponentName,
        awayName: details.location == 'domicile'
            ? details.opponentName
            : ClubIdentity.name,
        ownIsHome: details.location == 'domicile',
        homeScore: details.location == 'domicile'
            ? details.scoreOwn ?? 0
            : details.scoreOpponent ?? 0,
        awayScore: details.location == 'domicile'
            ? details.scoreOpponent ?? 0
            : details.scoreOwn ?? 0,
        finished: true,
        kickoffAt: details.kickoffAt,
        matchType: details.matchType,
        typeLabel: calendarMatchTypeLabel(
          details.matchType,
          details.championshipRound,
        ),
        address: details.address,
        motmActionLabel: motmActionLabel,
        onMotmTap: motmActionLabel == null ? null : onMotmTap,
        compact: true,
      );
}

class _UpcomingHeader extends StatelessWidget {
  const _UpcomingHeader({required this.details});

  final MatchDetailsData details;

  @override
  Widget build(BuildContext context) {
    final home = details.location == 'domicile';
    return MatchDetailHeaderCard(
      homeName: home ? ClubIdentity.name : details.opponentName,
      awayName: home ? details.opponentName : ClubIdentity.name,
      ownIsHome: home,
      kickoffAt: details.kickoffAt,
      matchType: details.matchType,
      typeLabel: calendarMatchTypeLabel(
        details.matchType,
        details.championshipRound,
      ),
      address: details.address,
      // Même taille que sur les pages Effectif et Composition ouvertes
      // depuis cette fiche : l'encadré ne grossit plus d'une page à l'autre.
      compact: true,
    );
  }
}

class _UpcomingModules extends ConsumerWidget {
  const _UpcomingModules({
    required this.matchId,
    required this.isAdmin,
    this.liveOpen = false,
  });

  final String matchId;
  final bool isAdmin;

  /// Direct ouvert (à partir de T-15) : pendant le match, la fiche ne
  /// montrait ni score ni accès au direct ; il fallait deviner qu'il se
  /// trouvait derrière « Composition ».
  final bool liveOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Côté joueur, une carte ne s'affiche qu'une fois son contenu publié :
    // avant, elle menait à une page vide. L'administrateur, lui, garde ses
    // deux cartes pour préparer l'effectif et la composition.
    var showEffectif = true;
    var showComposition = true;
    if (!isAdmin) {
      final board = ref.watch(matchAvailabilityBoardProvider(matchId));
      final published = playerMatchModulesPublished(board.valueOrNull);
      showEffectif = published.effectif;
      showComposition = published.composition;
    }
    void ouvre(String section) {
      // La vidéo de la compo peut se lancer à l'arrivée : l'appui la
      // débloque sur iPhone.
      if (section == 'composition' && !isAdmin) primeStadiumVideo();
      context.push(
        isAdmin
            ? '/matches/$matchId/composition?step=$section'
            : '/matches/$matchId/lineup?section=$section',
      );
    }

    if (NouveauDesign.actif) {
      return Column(
        children: [
          if (liveOpen)
            LigneBoutonNuit('Suivre le Live', onTap: () => ouvre('live')),
          if (showEffectif)
            LigneBoutonNuit('Effectif', onTap: () => ouvre('effectif')),
          if (showComposition)
            LigneBoutonNuit('Composition', onTap: () => ouvre('composition')),
        ],
      );
    }
    final live = liveOpen
        ? _MatchModule(title: 'Suivre le Live', onTap: () => ouvre('live'))
        : null;
    if (!showEffectif && !showComposition) {
      return live ?? const SizedBox.shrink();
    }

    final modulesView = LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final effectif = _MatchModule(
          title: 'Effectif',
          onTap: () => ouvre('effectif'),
        );
        final composition = _MatchModule(
          title: 'Composition',
          onTap: () => ouvre('composition'),
        );
        final modules = [
          if (showEffectif) effectif,
          if (showComposition) composition,
        ];
        if (compact || modules.length == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < modules.length; index += 1) ...[
                if (index > 0) const SizedBox(height: 12),
                modules[index],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: effectif),
            const SizedBox(width: 12),
            Expanded(child: composition),
          ],
        );
      },
    );
    if (live == null) return modulesView;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [live, const SizedBox(height: 12), modulesView],
    );
  }
}

/// Le raccourci « Suivre le direct » de la fiche n'a de sens que pour un
/// match à venir dont le Live est ouvert (dès T-15) et pas encore loin
/// derrière nous. Un match annulé ou passé n'en a pas : sur un match annulé,
/// l'écran de composition retombait sur un autre match.
@visibleForTesting
bool isMatchDirectShortcutVisible({
  required String status,
  required DateTime kickoffAt,
  DateTime? now,
}) {
  if (status != 'a_venir') return false;
  if (isMatchLiveTooEarly(kickoffAt, now: now)) return false;
  final reference = (now ?? ServerClock.now()).toUtc();
  return reference.isBefore(
    kickoffAt.toUtc().add(kMatchDirectShortcutHiddenAfterKickoff),
  );
}

/// Au-delà, le match est passé : plus de raccourci vers le direct. Couvre un
/// match de 90 min, la mi-temps et un direct terminé en retard.
const Duration kMatchDirectShortcutHiddenAfterKickoff = Duration(hours: 4);

/// Bandeau de la fiche d'un match annulé.
class CancelledMatchBanner extends StatelessWidget {
  const CancelledMatchBanner({super.key});

  @override
  Widget build(BuildContext context) {
    const titre = 'Match annulé';
    const texte = 'Ce match n’aura pas lieu. Pronostics, effectif, '
        'composition et Live sont fermés.';
    if (NouveauDesign.actif) {
      return const NuitAvis(
        titre: titre,
        texte: texte,
        icone: NuitIcones.evenementNon,
      );
    }
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.error.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: AppTheme.error.withValues(alpha: .5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titre,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppTheme.error,
                        ),
                  ),
                  const SizedBox(height: 4),
                  const Text(texte),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ce qu'un joueur peut déjà consulter pour un match à venir : l'effectif
/// une fois les convocations publiées, la composition une fois publiée.
/// Tant que le tableau n'est pas chargé, rien n'est montré.
@visibleForTesting
({bool effectif, bool composition}) playerMatchModulesPublished(
  MatchAvailabilityBoard? board,
) {
  if (board == null) return (effectif: false, composition: false);
  return (
    effectif: board.convocationState == 'published',
    composition: board.compositionPublished,
  );
}

class _MatchModule extends StatelessWidget {
  const _MatchModule({
    required this.title,
    required this.onTap,
  });

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w400,
                      ),
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompletedFactsSection extends ConsumerWidget {
  const _CompletedFactsSection({
    required this.matchId,
    required this.sportsEnabled,
    required this.ownIsHome,
  });

  final String matchId;
  final bool sportsEnabled;
  final bool ownIsHome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!sportsEnabled) return const SizedBox.shrink();
    // Le bloc ne montre que les buts du compte rendu validé : sans but, il
    // n'a rien à afficher.
    final goals = ref.watch(matchGoalActionsProvider(matchId)).valueOrNull;
    if (goals == null || goals.isEmpty) return const SizedBox.shrink();
    if (NouveauDesign.actif) {
      return FaitsNuit(
        buts: goals,
        noms: ref
                .watch(publishedMatchCompositionProvider(matchId))
                .valueOrNull
                ?.namesByParticipant ??
            const {},
        chezNous:
            ref.watch(matchCoreProvider(matchId)).valueOrNull?.ownIsHome ??
                ownIsHome,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: MatchFaitsDuMatchCard(matchId: matchId),
    );
  }
}

class _CompletedCompositionCard extends ConsumerWidget {
  const _CompletedCompositionCard({
    required this.matchId,
    required this.sportsEnabled,
  });

  final String matchId;
  final bool sportsEnabled;

  /// Personne n'a été placé sur le terrain : les présents, en simple liste.
  static List<CompletedPlayerSummary> _presentPlayers(
    MatchComposition composition,
  ) =>
      [
        for (final entry in composition.entries)
          if (entry.zone == MatchCompositionZone.bench)
            CompletedPlayerSummary(
              name: entry.displayName,
              goals: entry.goals,
              photoUrl: entry.photoUrl,
              isMotm: entry.isMotm,
            ),
      ]..sort((a, b) => compareNames(a.name, b.name));

  /// Un toucher sur un joueur du match terminé ouvre sa fiche. Invités,
  /// emplacements vides et archives (sans identifiant) restent inertes.
  Future<void> _openPlayerCard(
    BuildContext context,
    WidgetRef ref,
    MatchCompositionEntry entry,
  ) async {
    final id = entry.seasonPlayerId;
    if (entry.isGuest || entry.isVacant || !_uuid.hasMatch(id)) return;
    final key =
        await ref.read(playerCardRepositoryProvider).keyForSeasonPlayer(id);
    if (key == null || !context.mounted) return;
    unawaited(context.push(playerCardLocation(key)));
  }

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!sportsEnabled) return const SizedBox.shrink();
    final composition =
        ref.watch(publishedMatchCompositionProvider(matchId)).valueOrNull;
    if (composition == null) return const SizedBox.shrink();

    return Padding(
      padding: NouveauDesign.actif
          ? const EdgeInsets.symmetric(horizontal: NuitMesures.espace)
          : const EdgeInsets.only(top: 16),
      child: MatchCompositionKitScope(
        matchId: matchId,
        child: CompletedCompositionCard(
          composition: composition,
          fallbackPlayers: _presentPlayers(composition),
          // La fiche joueur fait partie des Statistiques.
          onPlayerTap: ref.watch(
            clubModuleEnabledProvider(ClubModule.statistics),
          )
              ? (entry) => _openPlayerCard(context, ref, entry)
              : null,
        ),
      ),
    );
  }
}

/// Classement du vote de l’Homme du match, affiché seulement une fois le scrutin
/// clos et le vainqueur révélé. Seuls les joueurs ayant reçu au moins une
/// voix apparaissent ; les ex æquo partagent le même rang.
///
/// Nom et photo viennent de la composition publiée, comme sur le terrain
/// juste au-dessus ; sans composition, on garde le nom du scrutin (surnom
/// sinon prénom) et une pastille d'initiales.
class _MotmVotesCard extends ConsumerWidget {
  const _MotmVotesCard({required this.matchId, required this.vote});

  final String matchId;
  final SportMotmVote vote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final composition =
        ref.watch(publishedMatchCompositionProvider(matchId)).valueOrNull;
    final entriesByParticipant = {
      for (final entry
          in composition?.entries ?? const <MatchCompositionEntry>[])
        entry.participantId: entry,
    };
    final ranked = vote.candidates
        .where((candidate) => (candidate.votesCount ?? 0) > 0)
        .toList()
      ..sort((a, b) {
        final votesComparison = (b.votesCount ?? 0).compareTo(
          a.votesCount ?? 0,
        );
        if (votesComparison != 0) return votesComparison;
        return compareNames(a.displayName, b.displayName);
      });
    if (ranked.isEmpty) return const SizedBox.shrink();

    final classes = <({
      int rang,
      String nom,
      String? photo,
      String? initiale,
      bool gardien,
      int voix,
    })>[];
    var rank = 0;
    int? previousVotes;
    for (var i = 0; i < ranked.length; i++) {
      final candidate = ranked[i];
      final votes = candidate.votesCount ?? 0;
      final entry = entriesByParticipant[candidate.participantId];
      final name = entry?.displayName ?? candidate.displayName;
      if (votes != previousVotes) rank = i + 1;
      previousVotes = votes;
      classes.add((
        rang: rank,
        nom: name,
        photo: entry?.photoUrl,
        initiale: entry?.lastInitial,
        gardien: candidate.isGoalkeeper,
        voix: votes,
      ));
    }
    if (NouveauDesign.actif) return VotesNuit(classes);

    final rows = [
      for (final c in classes)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '${c.rang}',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
              ),
              PlayerAvatar(
                photoUrl: c.photo,
                name: c.nom,
                lastName: c.initiale,
                isGoalkeeper: c.gardien,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(c.nom, overflow: TextOverflow.ellipsis)),
              Text('${c.voix} voix'),
            ],
          ),
        ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: CollapsibleSectionCard(
        storageKey: 'match-$matchId-votes-hdm',
        title: 'Votes de l’Homme du match',
        childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        children: rows,
      ),
    );
  }
}

class _PredictionsTable extends StatelessWidget {
  const _PredictionsTable({
    required this.matchId,
    required this.predictions,
    required this.actualOwn,
    required this.actualOpponent,
    required this.isHome,
    required this.currentProfileId,
  });

  final String matchId;
  final List<MatchPredictionResult> predictions;
  final int actualOwn;
  final int actualOpponent;
  final bool isHome;
  final String? currentProfileId;

  int _result(int home, int away) => home == away ? 0 : (home > away ? 1 : -1);

  /// Couleur de l'encadré selon le multiplicateur du barème
  /// (voir PredictionScoring) : violet ×2, or ×1,5, vert ×1, rien à 0.
  Color? _colorFor(MatchPredictionResult prediction) =>
      switch (_rangDe(prediction)) {
        RangProno.exact => const Color(0xFF9B6CFF),
        RangProno.proche => AppTheme.reward,
        RangProno.vainqueur => AppTheme.success,
        RangProno.rien => null,
      };

  RangProno _rangDe(MatchPredictionResult prediction) {
    if (prediction.points <= 0) return RangProno.rien;
    final exact = prediction.scoreOwn == actualOwn &&
        prediction.scoreOpponent == actualOpponent;
    if (exact) return RangProno.exact;
    final correctWinner =
        _result(prediction.scoreOwn, prediction.scoreOpponent) ==
            _result(actualOwn, actualOpponent);
    if (!correctWinner) return RangProno.rien;
    final sameGap = prediction.scoreOwn - prediction.scoreOpponent ==
        actualOwn - actualOpponent;
    final oneTeamExact = prediction.scoreOwn == actualOwn ||
        prediction.scoreOpponent == actualOpponent;
    if (sameGap || oneTeamExact) return RangProno.proche;
    return RangProno.vainqueur;
  }

  Widget _predictionRow(
    BuildContext context,
    MatchPredictionResult prediction,
  ) {
    final highlightColor = _colorFor(prediction);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: highlightColor == null
            ? null
            : Border.all(color: highlightColor, width: 1.7),
        color: highlightColor?.withValues(alpha: .08),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: NameWithBadges(
              profileId: prediction.profileId,
              name: prediction.name,
            ),
          ),
          Expanded(
            child: Text(
              isHome
                  ? '${prediction.scoreOwn}–${prediction.scoreOpponent}'
                  : '${prediction.scoreOpponent}–${prediction.scoreOwn}',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppFormats.points(prediction.points),
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w400),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sortedPredictions = predictions.toList()
      ..sort(
        (a, b) => compareMatchPredictionResultsForDisplay(
          a,
          b,
          currentProfileId: currentProfileId,
        ),
      );

    if (NouveauDesign.actif) {
      return PronosNuit([
        for (final p in sortedPredictions)
          (
            rang: _rangDe(p),
            nom: p.name,
            score: isHome
                ? '${p.scoreOwn} – ${p.scoreOpponent}'
                : '${p.scoreOpponent} – ${p.scoreOwn}',
            points: AppFormats.points(p.points),
          ),
      ]);
    }
    return CollapsibleSectionCard(
      storageKey: 'match-$matchId-prono',
      title: 'Prono',
      childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      children: [
        for (final prediction in sortedPredictions)
          _predictionRow(context, prediction),
      ],
    );
  }
}
