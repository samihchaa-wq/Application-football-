import 'dart:async';

import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/core/widgets/sticky_header_table.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/predictions/data/leaderboard_repository.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
    double textScale = 1,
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
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: StatsHubPage(initialSection: section),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> playerOrder(WidgetTester tester) {
    final names = {'Karim', 'Maxime', 'Julien'};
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

  // On tourne le téléphone pour voir toutes les colonnes : il ne restait qu'un
  // joueur à l'écran, entre les deux rangées d'onglets et la légende.
  testWidgets('téléphone en largeur : quatre joueurs visibles, onglets utiles',
      (tester) async {
    for (final period in [
      StatisticsPeriod.current,
      StatisticsPeriod.allTime,
    ]) {
      repository.players[period] = [
        for (var i = 0; i < 12; i++) _player('Joueur$i', played: 12, goals: i),
      ];
    }
    await pumpStats(tester, size: const Size(684, 390));
    expect(tester.takeException(), isNull);
    final table = tester.getRect(find.byType(StickyHeaderTableCard));
    final seen = [
      for (var i = 0; i < 12; i++)
        if (find.text('Joueur$i').evaluate().isNotEmpty &&
            tester.getRect(find.text('Joueur$i')).bottom <= table.bottom)
          i,
    ];
    expect(seen.length, greaterThanOrEqualTo(3));
    expect(
      tester.getTopLeft(find.text('Joueurs')).dy,
      closeTo(tester.getTopLeft(find.text('Actuelle')).dy, 3),
    );
    await tester.tap(find.text('Toutes'));
    await tester.pumpAndSettle();
    expect(repository.requestedPlayers.last, StatisticsPeriod.allTime);
    expect(tester.takeException(), isNull);

    // Téléphone droit : les deux rangées et la légende sont toujours là.
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Actuelle')).dy,
      greaterThan(tester.getTopLeft(find.text('Joueurs')).dy + 30),
    );
    expect(find.byKey(const ValueKey('stats-columns-legend')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('petit écran, texte au plus grand et bandeau : tableau lisible',
      (tester) async {
    repository.players[StatisticsPeriod.current] = [
      for (var i = 0; i < 12; i++) _player('Joueur$i', played: 12, goals: i),
    ];
    await pumpStats(tester, size: const Size(320, 402), textScale: 1.6);
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(StickyHeaderTableCard)).height,
      greaterThan(180),
    );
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
    expect(find.text('12'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('HDM'), findsOneWidget);
    // La saison en cours montre toujours la colonne des passes décisives.
    expect(find.text('PD'), findsOneWidget);
  });

  testWidgets('petit téléphone, texte agrandi : rien ne sort du cadre',
      (tester) async {
    await pumpStats(
      tester,
      section: 'rankings',
      size: const Size(320, 568),
      textScale: 1.6,
    );
    await tester.tap(find.text('Précédente'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // Le mot entier, rétréci, pas « Précéd… ».
    expect(
      tester
          .renderObject<RenderParagraph>(find.text('Précédente'))
          .didExceedMaxLines,
      isFalse,
    );
    final message = find.text('Aucun match noté sur la saison précédente.');
    await tester.ensureVisible(message);
    await tester.pumpAndSettle();
    expect(message.hitTestable(), findsOneWidget);
  });

  testWidgets('chaque colonne abrégée donne son nom complet', (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 7, assists: 3),
    ];

    await pumpStats(tester);

    for (final fullName in [
      'Matchs joués',
      'Buts',
      'Passes décisives',
      'Clean sheets : matchs sans but encaissé',
      'Homme du match',
      'Matchs gagnés',
      'Matchs nuls',
      'Matchs perdus',
    ]) {
      expect(
        find.byWidgetPredicate((w) => w is Tooltip && w.message == fullName),
        findsOneWidget,
        reason: fullName,
      );
    }
  });

  testWidgets('trier par buts range les joueurs du meilleur au moins bon',
      (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 1),
      _player('Maxime', played: 10, goals: 9),
      _player('Julien', played: 8, goals: 4),
    ];

    await pumpStats(tester);
    expect(playerOrder(tester), ['Karim', 'Maxime', 'Julien']);

    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(playerOrder(tester), ['Maxime', 'Julien', 'Karim']);

    // Un second appui inverse l'ordre.
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(playerOrder(tester), ['Karim', 'Julien', 'Maxime']);
  });

  testWidgets(
      'toucher l’onglet Statistiques ramène à Joueurs, saison actuelle, '
      'sans tri', (tester) async {
    repository.players[StatisticsPeriod.current] = [
      _player('Karim', played: 12, goals: 1),
      _player('Maxime', played: 10, goals: 9),
      _player('Julien', played: 8, goals: 4),
    ];
    repository.players[StatisticsPeriod.previous] = [
      _player('Maxime', played: 20, goals: 11),
    ];

    await pumpStats(tester);
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Précédente'));
    await tester.pumpAndSettle();
    expect(find.text('Karim'), findsNothing);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(StatsHubPage)),
    );
    container.read(statsResetRequestProvider.notifier).state++;
    await tester.pumpAndSettle();

    // Saison actuelle, ordre d'origine : le tri par buts a été oublié.
    expect(playerOrder(tester), ['Karim', 'Maxime', 'Julien']);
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
    // La rangée Actuelle / Précédente / Toutes est la même que pour Équipe.
    await tester.tap(find.text('Précédente'));
    await tester.pumpAndSettle();

    expect(
      repository.requestedPlayers,
      [StatisticsPeriod.current, StatisticsPeriod.previous],
    );
    expect(find.text('Maxime'), findsOneWidget);
    expect(find.text('Karim'), findsNothing);
    // Les colonnes ne changent pas d'une période à l'autre, même sans passe.
    expect(find.text('PD'), findsOneWidget);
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

  testWidgets(
      'Joueurs : la rangée des périodes est sous les catégories, sans icône',
      (tester) async {
    for (final period in StatisticsPeriod.values) {
      repository.players[period] = [_player('Karim', played: 12, goals: 7)];
    }
    await pumpStats(tester);

    for (final label in ['Actuelle', 'Précédente', 'Toutes']) {
      expect(find.text(label), findsOneWidget);
    }
    // Plus de sélecteur à flèches dans le coin du tableau.
    expect(find.byKey(const ValueKey('stats-period-cycle')), findsNothing);
    expect(find.byIcon(Icons.today_rounded), findsNothing);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    final categories = tester.getTopLeft(find.text('Joueurs')).dy;
    expect(tester.getTopLeft(find.text('Toutes')).dy, greaterThan(categories));

    await tester.tap(find.text('Toutes'));
    await tester.pumpAndSettle();
    expect(repository.requestedPlayers.last, StatisticsPeriod.allTime);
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

  testWidgets('le classement Prono n’a pas de podium (comme AS Grinta)',
      (tester) async {
    leaderboard = [
      _predictor('Karim', pronos: 10, bons: 6, exacts: 2, points: 2.47),
      _predictor('Lina', pronos: 10, bons: 5, exacts: 1, points: 1.9),
      _predictor('Marc', pronos: 10, bons: 4, exacts: 1, points: 1.2),
    ];

    await pumpStats(tester, section: 'rankings');

    expect(find.byKey(const ValueKey('leaderboard-podium')), findsNothing);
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
