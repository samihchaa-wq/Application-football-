import 'dart:async';

import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/name_with_badges.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/predictions/data/leaderboard_repository.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Écran Statistiques, avec un faux dépôt de données : ce que voit un joueur
/// selon les chiffres reçus, le tri des colonnes et le choix de la période.
void main() {
  late _FakeStatisticsRepository repository;
  var leaderboard = <LeaderboardEntry>[];
  final requestedPeriods = <StatisticsPeriod>[];
  final periodLeaderboards = <StatisticsPeriod, List<LeaderboardEntry>>{};

  setUp(() {
    repository = _FakeStatisticsRepository();
    leaderboard = <LeaderboardEntry>[];
    requestedPeriods.clear();
    periodLeaderboards.clear();
  });

  Future<void> pumpStats(
    WidgetTester tester, {
    String? section,
    Size size = const Size(900, 1200),
    ClubModules modules = const ClubModules.allEnabled(),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => AuthController(_FakeAuthRepository()),
          ),
          statisticsRepositoryProvider.overrideWithValue(repository),
          statisticsBadgeEmblemsProvider.overrideWith(
            (ref) async => const <String, List<StatisticsBadgeEmblemData>>{},
          ),
          leaderboardProvider.overrideWith((ref) async => leaderboard),
          periodLeaderboardProvider.overrideWith((ref, period) async {
            requestedPeriods.add(period);
            return periodLeaderboards[period] ?? leaderboard;
          }),
          clubModulesProvider.overrideWith((ref) async => modules),
        ],
        child: MaterialApp(home: StatsHubPage(initialSection: section)),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> playerOrder(WidgetTester tester) {
    final names = {'Karim', 'Maxime', 'Julien', 'Yanis'};
    final found = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data)
        .whereType<String>()
        .where(names.contains)
        .toList();
    return found;
  }

  testWidgets('lecteur d’écran : le nom du joueur et chaque chiffre sont lus',
      (tester) async {
    final semantics = tester.ensureSemantics();
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 7, assists: 3),
    ];
    await pumpStats(tester);

    // Le nom est sur son propre nœud (et non sur celui de toute la ligne).
    expect(
      tester.getSemantics(find.text('Karim')),
      matchesSemantics(
        label: '1\nKarim',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
        hint: 'Ouvrir la fiche joueur',
      ),
    );
    expect(find.bySemanticsLabel('Karim, Buts : 7'), findsOneWidget);
    expect(find.bySemanticsLabel('Karim, Matchs joués : 12'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('affiche les joueurs de la saison actuelle avec leurs chiffres',
      (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 7, assists: 3),
      _player('Maxime', played: 10, goals: 2, assists: 1),
    ];

    await pumpStats(tester);

    expect(repository.requestedPlayers, [StatisticsPeriod.current]);
    expect(find.text('Karim'), findsOneWidget);
    expect(find.text('Maxime'), findsOneWidget);
    // Chiffre clé : les buts. Le reste figure en détail sous le nom.
    expect(find.text('7'), findsOneWidget);
    expect(find.text('12 matchs'), findsOneWidget);
    // Une seule ligne de détail visible : matchs et forme.
    expect(find.text('3 passes'), findsNothing);
  });

  testWidgets('chaque critère de classement a sa pastille', (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 7, assists: 3),
    ];

    await pumpStats(tester);

    for (final label in [
      'Buts',
      'Passes décisives',
      'Homme du match',
      'Matchs',
      'Victoires',
      'Sans but encaissé',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('trois joueurs ou plus : un podium, le meilleur au centre',
      (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 1),
      _player('Maxime', played: 10, goals: 9),
      _player('Julien', played: 8, goals: 4),
      _player('Yanis', played: 8, goals: 2),
    ];

    await pumpStats(tester);

    // Deuxième, premier, troisième : le premier est au milieu.
    final names = [
      for (final key in ['Julien', 'Maxime', 'Yanis'])
        tester.getCenter(find.byKey(ValueKey('podium-$key'))).dx,
    ];
    expect(names[0] < names[1] && names[1] < names[2], isTrue);
    // Les badges suivent le nom sur le podium comme dans la liste.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('podium-Maxime')),
        matching: find.byType(NameWithBadges),
      ),
      findsOneWidget,
    );
    // Le quatrième est en liste, hors podium.
    expect(find.byKey(const ValueKey('podium-Karim')), findsNothing);
    expect(find.byKey(const ValueKey('row-Karim')), findsOneWidget);
  });

  testWidgets('lecteur d’écran : une pastille de critère s’active',
      (tester) async {
    final semantics = tester.ensureSemantics();
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 1),
      _player('Maxime', played: 10, goals: 9),
    ];

    await pumpStats(tester);
    expect(playerOrder(tester), ['Maxime', 'Karim']);

    tester.semantics.tap(find.semantics.byLabel('Classer par matchs'));
    await tester.pumpAndSettle();
    expect(playerOrder(tester), ['Karim', 'Maxime']);
    semantics.dispose();
  });

  testWidgets('les buts restent annoncés quand un autre critère classe',
      (tester) async {
    final semantics = tester.ensureSemantics();
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 7),
      _player('Maxime', played: 10, goals: 1),
    ];

    await pumpStats(tester);
    await tester.tap(find.byKey(const ValueKey('stats-metric-played')));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Karim, Buts : 7'), findsOneWidget);
    expect(find.bySemanticsLabel('Maxime, Buts : 1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('petit écran : le podium accepte un long prénom sans déborder',
      (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Jean-Baptiste', played: 12, goals: 9),
      _player('Maxime', played: 10, goals: 8),
      _player('Alexandrine', played: 8, goals: 7),
    ];

    await pumpStats(tester, size: const Size(320, 700));

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('podium-Jean-Baptiste')), findsOneWidget);
  });

  testWidgets('changer de critère reclasse les joueurs', (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 1),
      _player('Maxime', played: 10, goals: 9),
    ];

    await pumpStats(tester);
    expect(playerOrder(tester), ['Maxime', 'Karim']);

    await tester.tap(find.byKey(const ValueKey('stats-metric-played')));
    await tester.pumpAndSettle();
    expect(playerOrder(tester), ['Karim', 'Maxime']);
  });

  testWidgets(
      'toucher l’onglet Statistiques ramène à Joueurs, saison actuelle, '
      'critère Buts', (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 1),
      _player('Maxime', played: 10, goals: 9),
    ];
    repository.players[StatisticsPeriod.previous] = [
      _player('Julien', played: 20, goals: 11),
    ];

    await pumpStats(tester);
    await tester.tap(find.byKey(const ValueKey('stats-metric-played')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stats-period-cycle')));
    await tester.pumpAndSettle();
    expect(find.text('Karim'), findsNothing);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(StatsHubPage)),
    );
    container.read(statsResetRequestProvider.notifier).state++;
    await tester.pumpAndSettle();

    // Saison actuelle, classée par buts : le critère a été oublié.
    expect(playerOrder(tester), ['Maxime', 'Karim']);
  });

  testWidgets('une saison sans match validé l’annonce clairement',
      (tester) async {
    repository.players[StatisticsPeriod.current] = const [];

    await pumpStats(tester);

    expect(find.text('Pas encore de statistiques'), findsOneWidget);
    expect(
      find.text('Les stats apparaîtront après le premier match validé.'),
      findsOneWidget,
    );
  });

  testWidgets('une erreur de chargement affiche un message compréhensible',
      (tester) async {
    repository.playersError = StateError('Serveur indisponible');

    await pumpStats(tester);

    expect(find.text('Statistiques indisponibles'), findsOneWidget);
  });

  testWidgets('changer de période charge cette période', (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 7),
    ];
    repository.players[StatisticsPeriod.previous] = [
      _player('Maxime', played: 20, goals: 11),
    ];

    await pumpStats(tester);
    // Un seul bouton : Actuelle → Précédente → Toutes → Actuelle.
    await tester.tap(find.byKey(const ValueKey('stats-period-cycle')));
    await tester.pumpAndSettle();

    expect(
      repository.requestedPlayers,
      [StatisticsPeriod.current, StatisticsPeriod.previous],
    );
    expect(find.text('Maxime'), findsOneWidget);
    expect(find.text('Karim'), findsNothing);
    // Aucune passe sur cette période : le critère « Passes » disparaît.
    expect(find.text('Passes décisives'), findsNothing);
  });

  testWidgets('l’onglet Équipe affiche le bilan de l’équipe', (tester) async {
    repository.team[StatisticsPeriod.current] = _team(
      played: 10,
      wins: 6,
      draws: 1,
      losses: 3,
      goalsFor: 23,
      goalsAgainst: 14,
    );

    await pumpStats(tester, section: 'team');

    expect(repository.requestedTeams, [StatisticsPeriod.current]);
    expect(find.text('23'), findsWidgets);
    expect(find.text('14'), findsWidgets);
  });

  testWidgets(
      'le bilan tient en un seul anneau et les séries en chiffres clés, '
      'sans barre rapportée au nombre de matchs', (tester) async {
    repository.team[StatisticsPeriod.current] = _team(
      played: 315,
      wins: 213,
      draws: 46,
      losses: 56,
      goalsFor: 1246,
      goalsAgainst: 589,
      bestWinStreak: const TeamStreak(
        length: 12,
        startDate: '2019-11-07',
        endDate: '2020-10-05',
      ),
    );

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await pumpStats(tester, section: 'team');
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('315'), findsOneWidget);
    // 67,6 % + 14,6 % + 17,8 % : arrondis à 68 + 14 + 18 = 100.
    expect(find.text('68 %'), findsOneWidget);
    expect(find.text('14 %'), findsOneWidget);
    expect(find.text('18 %'), findsOneWidget);
    expect(find.text('+657'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('victoires d’affilée'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('du 07/11/2019'), findsOneWidget);
    expect(find.textContaining('/ 315'), findsNothing);
  });

  testWidgets(
      'l’écart de score s’affiche en graphique sur un téléphone, '
      'avec des axes adaptés aux résultats', (tester) async {
    repository.team[StatisticsPeriod.current] = _team(
      played: 5,
      wins: 4,
      draws: 1,
      losses: 0,
      goalsFor: 15,
      goalsAgainst: 4,
      scoreMarginDistribution: const {0: 1, 1: 1, 3: 3},
    );

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await pumpStats(tester, section: 'team');
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Séries'),
      300,
      scrollable: find.byType(Scrollable).last,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Écart de buts'), findsOneWidget);
    final chart = find.ancestor(
      of: find.text('Écart de buts'),
      matching: find.byType(Card),
    );
    Finder inChart(String text) =>
        find.descendant(of: chart, matching: find.text(text));
    // Abscisse : du nul (0) au plus large écart observé (3). Ordonnée : de 0
    // au plus grand nombre de matchs pour un même écart (3). Rien au-delà.
    for (final label in ['0', '1', '2', '3']) {
      expect(inChart(label), findsWidgets);
    }
    expect(inChart('4'), findsNothing);
    expect(find.text('Victoires'), findsOneWidget);
    expect(find.text('Séries'), findsOneWidget);
  });
  testWidgets(
      'un très large écart garde une colonne par écart, sans regroupement',
      (tester) async {
    repository.team[StatisticsPeriod.current] = _team(
      played: 3,
      wins: 2,
      draws: 0,
      losses: 1,
      goalsFor: 20,
      goalsAgainst: 6,
      scoreMarginDistribution: const {-4: 1, 2: 1, 14: 1},
    );

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await pumpStats(tester, section: 'team');
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Écart de buts'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    final chart = find.ancestor(
      of: find.text('Écart de buts'),
      matching: find.byType(Card),
    );

    expect(tester.takeException(), isNull);
    Finder inChart(String text) =>
        find.descendant(of: chart, matching: find.text(text));
    expect(inChart('14'), findsOneWidget);
    expect(inChart('13'), findsOneWidget);
    expect(
      find.descendant(of: chart, matching: find.textContaining('+')),
      findsNothing,
    );
    // 19 colonnes (de -4 à +14) : trop pour l’écran, le graphique défile.
    expect(
      find.descendant(
        of: chart,
        matching: find.byType(SingleChildScrollView),
      ),
      findsOneWidget,
    );
  });

  testWidgets('le classement Prono compte les pronos avant les bons',
      (tester) async {
    leaderboard = [
      _predictor('Karim', pronos: 14, bons: 9, exacts: 3, points: .37),
      _predictor('Maxime', pronos: 11, bons: 5, exacts: 1, points: .18),
    ];

    await pumpStats(tester, section: 'rankings');

    // « Prono » est à la fois l'onglet et la nouvelle colonne.
    final pronoHeader = find.text('Prono').last;
    final bonsHeader = find.text('Bons');
    expect(bonsHeader, findsOneWidget);
    expect(
      tester.getCenter(pronoHeader).dx,
      lessThan(tester.getCenter(bonsHeader).dx),
    );
    expect(find.text('14'), findsOneWidget);
    expect(find.text('11'), findsOneWidget);
  });

  testWidgets('Prono garde la période et affiche le classement correspondant', (
    tester,
  ) async {
    periodLeaderboards[StatisticsPeriod.current] = [
      _predictor('Actuel', pronos: 1, bons: 1, exacts: 1, points: 2.56),
    ];
    periodLeaderboards[StatisticsPeriod.previous] = [
      _predictor('Ancien', pronos: 12, bons: 7, exacts: 2, points: 8.12),
    ];
    periodLeaderboards[StatisticsPeriod.allTime] = [
      _predictor('Cumul', pronos: 13, bons: 8, exacts: 3, points: 10.68),
    ];
    await pumpStats(tester, section: 'rankings', size: const Size(360, 780));
    expect(find.text('Actuel'), findsOneWidget);
    expect(find.text('256'), findsOneWidget);
    await tester.tap(find.text('Précédente'));
    await tester.pumpAndSettle();
    expect(find.text('Ancien'), findsOneWidget);
    expect(find.text('Actuel'), findsNothing);
    await tester.tap(find.text('Joueurs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prono'));
    await tester.pumpAndSettle();
    expect(find.text('Ancien'), findsOneWidget);
    await tester.tap(find.text('Toutes'));
    await tester.pumpAndSettle();
    expect(find.text('Cumul'), findsOneWidget);
    expect(requestedPeriods, containsAll(StatisticsPeriod.values));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Joueurs : un seul bouton fait tourner les trois périodes',
      (tester) async {
    for (final period in StatisticsPeriod.values) {
      repository.players[period] = [_player('Karim', played: 12, goals: 7)];
    }
    await pumpStats(tester);
    final cycle = find.byKey(const ValueKey('stats-period-cycle'));
    expect(find.descendant(of: cycle, matching: find.text('Actuelle')),
        findsOneWidget);
    for (final label in ['Précédente', 'Toutes', 'Actuelle']) {
      await tester.tap(cycle);
      await tester.pumpAndSettle();
      expect(find.descendant(of: cycle, matching: find.text(label)),
          findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Joueurs : les flèches changent de période, sans icône',
      (tester) async {
    for (final period in StatisticsPeriod.values) {
      repository.players[period] = [_player('Karim', played: 12, goals: 7)];
    }
    await pumpStats(tester);
    final cycle = find.byKey(const ValueKey('stats-period-cycle'));
    final next = find.byKey(const ValueKey('stats-period-next'));
    final previous = find.byKey(const ValueKey('stats-period-previous'));

    expect(find.byIcon(Icons.today_rounded), findsNothing);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.descendant(of: cycle, matching: find.text('Précédente')),
        findsOneWidget);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.descendant(of: cycle, matching: find.text('Toutes')),
        findsOneWidget);
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(find.descendant(of: cycle, matching: find.text('Précédente')),
        findsOneWidget);
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(find.descendant(of: cycle, matching: find.text('Actuelle')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pronostics coupés par le club : plus d’onglet Prono',
      (tester) async {
    await pumpStats(
      tester,
      section: 'rankings',
      modules: const ClubModules({'predictions': false}),
    );

    expect(find.text('Prono'), findsNothing);
    expect(find.text('Joueurs'), findsOneWidget);
    // Un ancien lien vers le classement ouvre les joueurs, pas un écran vide.
    expect(find.text('Actuelle'), findsOneWidget);
  });

  testWidgets('la colonne Prono tient sur un écran de téléphone',
      (tester) async {
    leaderboard = [
      _predictor('Karim', pronos: 104, bons: 61, exacts: 12, points: 2.47),
    ];

    await pumpStats(tester, section: 'rankings', size: const Size(360, 780));

    expect(tester.takeException(), isNull);
    expect(find.text('104'), findsOneWidget);
    expect(find.text('247'), findsOneWidget);
  });

  testWidgets('les points du classement Prono sont centrés', (tester) async {
    leaderboard = [
      _predictor('Karim', pronos: 14, bons: 9, exacts: 3, points: .37),
    ];

    await pumpStats(tester, section: 'rankings');

    expect(tester.widget<Text>(find.text('37')).textAlign, TextAlign.center);
  });

  testWidgets('sans total publié par la base, la colonne Prono reste vide',
      (tester) async {
    leaderboard = [
      _predictor('Karim', pronos: null, bons: 9, exacts: 3, points: .37),
    ];

    await pumpStats(tester, section: 'rankings');

    expect(find.text('Karim'), findsOneWidget);
    expect(find.text('–'), findsOneWidget);
  });
}

LeaderboardEntry _predictor(
  String name, {
  required int? pronos,
  required int bons,
  required int exacts,
  required double points,
}) =>
    LeaderboardEntry(
      profileId: 'profil-$name',
      name: name,
      matchPoints: points,
      matchBons: bons,
      matchExacts: exacts,
      matchPronos: pronos,
    );

PlayerStatistics _player(
  String name, {
  required int played,
  int goals = 0,
  int assists = 0,
}) =>
    PlayerStatistics(
      period: StatisticsPeriod.current,
      periodLabel: 'Saison actuelle',
      rank: 1,
      displayOrder: 1,
      playerName: name,
      profileId: null,
      isGoalkeeper: false,
      matchesPlayed: played,
      wins: 0,
      draws: 0,
      losses: 0,
      goals: goals,
      assists: assists,
      hdm: 0,
      cleanSheets: 0,
    );

TeamStatistics _team({
  required int played,
  required int wins,
  required int draws,
  required int losses,
  required int goalsFor,
  required int goalsAgainst,
  Map<int, int> scoreMarginDistribution = const {},
  TeamStreak? bestWinStreak,
}) {
  const noStreak = TeamStreak(length: 0, startDate: null, endDate: null);
  return TeamStatistics(
    period: StatisticsPeriod.current,
    periodLabel: 'Saison actuelle',
    matchesPlayed: played,
    wins: wins,
    draws: draws,
    losses: losses,
    goalsFor: goalsFor,
    goalsAgainst: goalsAgainst,
    goalDifference: goalsFor - goalsAgainst,
    recentResults: const ['V', 'N', 'D'],
    scoreMarginDistribution: scoreMarginDistribution,
    bestWinStreak: bestWinStreak ?? noStreak,
    bestUnbeatenStreak: noStreak,
    worstLossStreak: noStreak,
    worstWinlessStreak: noStreak,
  );
}

class _FakeStatisticsRepository implements StatisticsRepository {
  final players = <StatisticsPeriod, List<PlayerStatistics>>{};
  final team = <StatisticsPeriod, TeamStatistics>{};
  final requestedPlayers = <StatisticsPeriod>[];
  final requestedTeams = <StatisticsPeriod>[];
  Object? playersError;

  @override
  Future<StatisticsPeriodData> fetchPlayers(StatisticsPeriod period) async {
    requestedPlayers.add(period);
    final error = playersError;
    if (error != null) throw error;
    return StatisticsPeriodData(
      period: period,
      label: period.fallbackLabel,
      players: players[period] ?? const [],
    );
  }

  @override
  Future<TeamStatistics> fetchTeam(StatisticsPeriod period) async {
    requestedTeams.add(period);
    return team[period] ??
        _team(
          played: 0,
          wins: 0,
          draws: 0,
          losses: 0,
          goalsFor: 0,
          goalsAgainst: 0,
        );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  final _events = StreamController<Never>.broadcast();

  @override
  Stream<Never> get authStateChanges => _events.stream;

  @override
  bool get hasSession => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
