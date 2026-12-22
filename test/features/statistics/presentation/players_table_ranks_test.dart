import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';

PlayerStatistics _p(int matches, {int assists = 0}) => PlayerStatistics(
      period: StatisticsPeriod.current,
      periodLabel: 'Test',
      rank: 1,
      displayOrder: 1,
      playerName: 'Flo',
      profileId: null,
      isGoalkeeper: false,
      matchesPlayed: matches,
      wins: 0,
      draws: 0,
      losses: 0,
      goals: 0,
      assists: assists,
      hdm: 0,
      cleanSheets: 0,
    );

void main() {
  test('tri sur une colonne à zéro : personne n\'est classé', () {
    final players = [_p(5), _p(4), _p(3)];
    expect(
      playersTableRanks(players, sortValue: (p) => p.assists),
      [null, null, null],
    );
  });

  test('tri sur une colonne : les zéros ne sont pas classés, ex aequo ok', () {
    final players = [_p(5, assists: 3), _p(4, assists: 3), _p(3)];
    expect(
      playersTableRanks(players, sortValue: (p) => p.assists),
      [1, 1, null],
    );
  });

  test('ordre par défaut : même nombre de matchs = même rang', () {
    final players = [_p(10), _p(10), _p(7), _p(7), _p(2)];
    expect(playersTableRanks(players), [1, 1, 3, 3, 5]);
  });

  test('tri par nom : simple position', () {
    expect(playersTableRanks([_p(1), _p(1)], sortByName: true), [1, 2]);
  });
}
