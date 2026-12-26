part of 'pronos_hub_page.dart';

/// Classement des pronostics de match : la seule compétition de pronostic.
class _GeneralRankingsSection extends ConsumerWidget {
  const _GeneralRankingsSection({this.badgeSize, this.period});

  final double? badgeSize;
  final StatisticsPeriod? period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = period == null
        ? leaderboardProvider
        : periodLeaderboardProvider(period!);
    final leaderboard = ref.watch(provider);
    Future<void> refresh() async {
      ref.invalidate(provider);
      await ref.read(provider.future);
    }

    if (NouveauDesign.actif) {
      // Tirer vers le bas relit le classement.
      return RefreshIndicator(
        onRefresh: refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: leaderboard.when(
            loading: () => const NuitSeule.attend(),
            error: (_, __) => NuitSeule(
              icone: NuitIcones.sansReseau,
              titre: 'Chargement impossible',
              texte: 'Le classement des pronos n’a pas pu être lu.',
              bouton: NuitBouton.noir(
                'Réessayer',
                onTap: () => ref.invalidate(provider),
              ),
            ),
            data: (entries) => _LeaderboardCard(
              entries: entries,
              previousSeason: period == StatisticsPeriod.previous,
            ),
          ),
        ),
      );
    }

    return leaderboard.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: PfSkeleton.rows(itemCount: 8),
      ),
      error: (_, __) => Padding(
        padding: const EdgeInsets.all(AppSpacing.screenGutter),
        child: PfInlineErrorRetry(
          message: 'Le classement des matchs n’a pas pu être chargé.',
          onRetry: () => ref.invalidate(provider),
        ),
      ),
      data: (entries) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenGutter,
          6,
          AppSpacing.screenGutter,
          32,
        ),
        child: _LeaderboardCard(
          entries: entries,
          onRefresh: refresh,
          badgeSize: badgeSize,
          previousSeason: period == StatisticsPeriod.previous,
        ),
      ),
    );
  }
}
