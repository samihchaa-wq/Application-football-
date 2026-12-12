import 'dart:async';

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
  });

  final String matchId;

  /// Ouvre la feuille de vote Homme du match dès l'affichage (lien d'une
  /// notification vers `/matches/<id>/vote`).
  final bool openMotmVote;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _OpenMotmVoteOnce(
        matchId: matchId,
        enabled: openMotmVote,
        child: _buildPage(context, ref),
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

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(featureFlagsControllerProvider.notifier).refresh();
            ref
              ..invalidate(matchDetailsProvider(matchId))
              ..invalidate(publishedMatchCompositionProvider(matchId))
              ..invalidate(matchGoalActionsProvider(matchId))
              ..invalidate(sportMotmVoteProvider(matchId));
            await ref.read(matchDetailsProvider(matchId).future);
          },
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
                        liveOpen: details.matchType != 'entre_nous' &&
                            isMatchDirectShortcutVisible(
                              status: details.status,
                              kickoffAt: details.kickoffAt,
                            ),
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

              final vote = sportsEnabled && motmEnabled
                  ? ref.watch(sportMotmVoteProvider(matchId)).valueOrNull
                  : null;
              final motmActionLabel =
                  vote != null && vote.isOpen && vote.isEligibleVoter
                      ? (vote.hasVoted
                          ? 'Vote enregistré'
                          : 'Voter pour l’Homme du match')
                      : null;
              return MatchSheetListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  MatchSheetTopRow(
                    bottomSpacing: 0,
                    header: MatchDetailHeaderCard(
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
                      onMotmTap: motmActionLabel == null
                          ? null
                          : () => showMotmVoteSheet(context, matchId),
                      compact: true,
                    ),
                  ),
                  _CompletedCompositionCard(
                    details: details,
                    matchId: matchId,
                    sportsEnabled: sportsEnabled,
                  ),
                  _CompletedFactsSection(
                    matchId: matchId,
                    sportsEnabled: sportsEnabled,
                  ),
                  if (vote != null && vote.isClosed && vote.winners.isNotEmpty)
                    _MotmVotesCard(matchId: matchId, vote: vote),
                  if (predictionsEnabled && details.predictions.isNotEmpty) ...[
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 16),
                    _PostgameAdminActions(
                      details: details,
                      matchId: matchId,
                      sportsEnabled: sportsEnabled,
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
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
    return _PostgameDeadlineGate(
      deadline: deadline,
      child: FilledButton(
        onPressed: () => context.push('/matches/$matchId/finalize'),
        child: const Text('Modifier les statistiques'),
      ),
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
    final live = liveOpen
        ? _MatchModule(
            title: 'Suivre le Live',
            onTap: () => context.push(
              isAdmin
                  ? '/matches/$matchId/composition?step=live'
                  : '/matches/$matchId/lineup?section=live',
            ),
          )
        : null;
    if (!showEffectif && !showComposition) {
      return live ?? const SizedBox.shrink();
    }

    final modulesView = LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final effectif = _MatchModule(
          title: 'Effectif',
          onTap: () => context.push(
            isAdmin
                ? '/matches/$matchId/composition?step=effectif'
                : '/matches/$matchId/lineup?section=effectif',
          ),
        );
        final composition = _MatchModule(
          title: 'Composition',
          onTap: () {
            // La vidéo de la compo peut se lancer à l'arrivée : l'appui la
            // débloque sur iPhone.
            if (!isAdmin) primeStadiumVideo();
            context.push(
              isAdmin
                  ? '/matches/$matchId/composition?step=composition'
                  : '/matches/$matchId/lineup?section=composition',
            );
          },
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
                    'Match annulé',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppTheme.error,
                        ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ce match n’aura pas lieu. Pronostics, effectif, '
                    'composition et Live sont fermés.',
                  ),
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
  });

  final String matchId;
  final bool sportsEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!sportsEnabled) return const SizedBox.shrink();
    // Le bloc ne montre que les buts du compte rendu validé : sans but, il
    // n'a rien à afficher.
    final goals = ref.watch(matchGoalActionsProvider(matchId)).valueOrNull;
    if (goals == null || goals.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: MatchFaitsDuMatchCard(matchId: matchId),
    );
  }
}

class _CompletedCompositionCard extends ConsumerWidget {
  const _CompletedCompositionCard({
    required this.details,
    required this.matchId,
    required this.sportsEnabled,
  });

  final MatchDetailsData details;
  final String matchId;
  final bool sportsEnabled;

  List<CompletedPlayerSummary> _playersFromMatchDetails(
    MatchComposition composition,
  ) {
    final playersByName = <String, CompletedPlayerSummary>{};
    // La composition publiée porte déjà la photo de chaque joueur : la liste
    // de repli affiche ainsi les mêmes pastilles que le terrain.
    final photoByName = <String, String>{};
    for (final entry in composition.entries) {
      final photoUrl = entry.photoUrl?.trim();
      if (photoUrl == null || photoUrl.isEmpty) continue;
      photoByName[entry.displayName.trim().toLowerCase()] = photoUrl;
    }

    final motmKeys = {
      for (final player in details.startingLineup)
        if (player.isManOfTheMatch) player.name.trim().toLowerCase(),
    };

    void addPlayer(String rawName, int goals) {
      final name = rawName.trim();
      if (name.isEmpty) return;
      final key = name.toLowerCase();
      final existing = playersByName[key];
      if (existing == null || goals > existing.goals) {
        playersByName[key] = CompletedPlayerSummary(
          name: name,
          goals: goals,
          photoUrl: photoByName[key],
          isMotm: motmKeys.contains(key),
        );
      }
    }

    for (final player in details.playerStats) {
      addPlayer(player.name, player.goals);
    }
    for (final player in details.startingLineup) {
      addPlayer(player.name, player.goals);
    }

    return playersByName.values.toList()
      ..sort((a, b) => compareNames(a.name, b.name));
  }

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
      padding: const EdgeInsets.only(top: 16),
      child: MatchCompositionKitScope(
        matchId: matchId,
        child: CompletedCompositionCard(
          composition: composition,
          fallbackPlayers: _playersFromMatchDetails(composition),
          onPlayerTap: (entry) => _openPlayerCard(context, ref, entry),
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

    final rows = <Widget>[];
    var rank = 0;
    int? previousVotes;
    for (var i = 0; i < ranked.length; i++) {
      final candidate = ranked[i];
      final votes = candidate.votesCount ?? 0;
      final entry = entriesByParticipant[candidate.participantId];
      final name = entry?.displayName ?? candidate.displayName;
      if (votes != previousVotes) rank = i + 1;
      previousVotes = votes;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '$rank',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
              ),
              PlayerAvatar(
                photoUrl: entry?.photoUrl,
                name: name,
                lastName: entry?.lastInitial,
                isGoalkeeper: candidate.isGoalkeeper,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(name, overflow: TextOverflow.ellipsis)),
              Text('$votes voix'),
            ],
          ),
        ),
      );
    }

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
  Color? _colorFor(MatchPredictionResult prediction) {
    if (prediction.points <= 0) return null;
    final exact = prediction.scoreOwn == actualOwn &&
        prediction.scoreOpponent == actualOpponent;
    if (exact) return const Color(0xFF9B6CFF);
    final correctWinner =
        _result(prediction.scoreOwn, prediction.scoreOpponent) ==
            _result(actualOwn, actualOpponent);
    if (!correctWinner) return null;
    final sameGap = prediction.scoreOwn - prediction.scoreOpponent ==
        actualOwn - actualOpponent;
    final oneTeamExact = prediction.scoreOwn == actualOwn ||
        prediction.scoreOpponent == actualOpponent;
    if (sameGap || oneTeamExact) return AppTheme.reward;
    return AppTheme.success;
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
