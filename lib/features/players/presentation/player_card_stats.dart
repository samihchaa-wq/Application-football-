part of 'player_card_page.dart';

class _StatGrid extends StatelessWidget {
  const _StatGrid({
    required this.playerKey,
    required this.player,
    required this.data,
    required this.teamMatches,
  });

  final PlayerCardKey playerKey;
  final PlayerStatistics player;
  final StatisticsPeriodData data;
  final int? teamMatches;

  @override
  Widget build(BuildContext context) {
    final players = data.players;
    final tracksAssists = statisticsShowsAssistsColumn(data);

    final minMatches = averageRankingMinMatches(
      data.period,
      teamMatches: teamMatches,
      players: players,
    );
    bool eligible(PlayerStatistics p) => (p.matchesPlayed ?? 0) >= minMatches;

    int? rankOf(PlayerStat stat, {bool Function(PlayerStatistics)? among}) =>
        statRankOf(players, player, stat, among: among);

    // Toucher une case ouvre le classement complet de la statistique.
    VoidCallback openRanking(PlayerStat stat) => () => context.go(
          playerStatRankingLocation(
            key: playerKey,
            stat: stat,
            period: data.period,
            section: currentStatsSection(context),
          ),
        );

    return _ChiffresNuit([
      for (final stat in PlayerStat.values)
        if (stat == PlayerStat.assists && !tracksAssists)
          (
            stat: stat,
            valeur: '–',
            rang: null,
            note: 'Pas suivies',
            ouvre: null,
          )
        else
          (
            stat: stat,
            valeur: stat.display(player),
            rang: rankOf(stat, among: stat.isAverage ? eligible : null),
            note: stat.isAverage && !eligible(player)
                ? 'Moins de $minMatches matchs'
                : null,
            ouvre: openRanking(stat),
          ),
    ]);
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.player, required this.recent});

  final PlayerStatistics player;
  final List<PlayerMatchLine> recent;

  @override
  Widget build(BuildContext context) {
    final wins = player.wins ?? 0;
    final draws = player.draws ?? 0;
    final losses = player.losses ?? 0;
    // La forme se lit de gauche à droite, le match le plus récent au bout.
    final form = recent.take(5).toList().reversed.toList();

    return _BilanNuit(
      victoires: wins,
      nuls: draws,
      defaites: losses,
      forme: form,
    );
  }
}

/// Les statistiques suivies saison par saison. Les passes décisives n'en
/// font pas partie : elles ne sont comptées que depuis la saison 2026-2027.
final _evolutionStats = [
  (stat: PlayerStat.matches, label: 'Matchs'),
  (stat: PlayerStat.winRate, label: '% Victoires'),
  (stat: PlayerStat.goals, label: 'Buts'),
  (stat: PlayerStat.manOfTheMatch, label: PlayerStat.manOfTheMatch.columnLabel),
  (stat: PlayerStat.goalsPerMatch, label: 'Buts / match'),
];

/// Valeur d'une saison ; une moyenne sans match joué n'en a pas.
num? _seasonValue(PlayerStat stat, PlayerSeasonStats season) {
  final played = season.matchesPlayed;
  return switch (stat) {
    PlayerStat.matches => played,
    PlayerStat.winRate => played == 0 ? null : season.wins * 100 / played,
    PlayerStat.goals => season.goals,
    PlayerStat.manOfTheMatch => season.hdm,
    PlayerStat.goalsPerMatch => played == 0 ? null : season.goals / played,
    PlayerStat.assists => null,
  };
}

/// Évolution des statistiques de carrière, une barre par saison.
///
/// N'apparaît qu'à partir de deux saisons ; reste absente si le détail par
/// saison ne peut pas être lu, plutôt que d'afficher une erreur sous des
/// chiffres justes.
class _EvolutionCard extends StatelessWidget {
  const _EvolutionCard({
    required this.seasons,
    required this.stat,
    required this.onStatChanged,
    required this.onRetry,
  });

  final AsyncValue<List<PlayerSeasonStats>> seasons;
  final PlayerStat stat;
  final ValueChanged<PlayerStat> onStatChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    const failure = 'Évolution par saison indisponible.';
    return seasons.when(
      loading: () => const NuitSeule.attend(),
      error: (_, __) => NuitSeule(
        icone: NuitIcones.alerte,
        titre: failure,
        bouton: NuitBouton.noir('Réessayer', onTap: onRetry),
      ),
      data: (list) {
        if (list.length < 2) return const SizedBox.shrink();
        return _EvolutionNuit(
          saisons: list,
          stat: stat,
          surStat: onStatChanged,
        );
      },
    );
  }
}

/// Matchs joués pour qu'une moyenne de saison compte comme la meilleure.
const _seasonAverageMinMatches = 5;

class _SeasonBars extends StatelessWidget {
  const _SeasonBars({required this.seasons, required this.stat});

  final List<PlayerSeasonStats> seasons;
  final PlayerStat stat;

  @override
  Widget build(BuildContext context) {
    final values = [for (final s in seasons) _seasonValue(stat, s)];
    var maxValue = 0.0;
    for (final value in values) {
      if (value != null && value > maxValue) maxValue = value.toDouble();
    }
    // La meilleure saison passe en or. Pour une moyenne, il lui faut autant
    // de matchs que pour être classé sur une saison (voir
    // averageRankingMinMatches) : deux matchs gagnés ne font pas une saison
    // à 100 %.
    // Des saisons à égalité, telle que la valeur s'affiche, sont toutes en
    // or.
    bool eligible(int i) {
      final value = values[i];
      if (value == null || value <= 0) return false;
      return !stat.isAverage ||
          seasons[i].matchesPlayed >= _seasonAverageMinMatches;
    }

    num? best;
    for (var i = 0; i < seasons.length; i++) {
      if (eligible(i) && (best == null || values[i]! > best)) best = values[i];
    }
    final bestLabel = best == null ? null : stat.format(best);

    return _BarresNuit([
      for (final (i, season) in seasons.indexed)
        (
          saison: season,
          dit: values[i] == null ? '–' : stat.format(values[i]!),
          // Une petite valeur garde une barre visible ; zéro n'en a pas.
          part: maxValue == 0 || (values[i] ?? 0) <= 0
              ? 0
              : math.max(values[i]! / maxValue, .03),
          top: eligible(i) && stat.format(values[i]!) == bestLabel,
        ),
    ]);
  }
}
