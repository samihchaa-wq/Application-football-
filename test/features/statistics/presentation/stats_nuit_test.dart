import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';

/// Les Statistiques du nouveau design : tri, rangs, panne, page Équipe.
class _Compte extends Fake implements AuthRepository {
  @override
  Stream<Never> get authStateChanges => const Stream.empty();
  @override
  bool get hasSession => false;
}

/// Le calendrier : vide tant que la page ne l'a pas demandé.
class _Matchs extends StateNotifier<MatchesState> implements MatchesController {
  _Matchs(this._joues) : super(const MatchesState());
  final List<MatchModel> _joues;
  @override
  Future<void> load({
    String? seasonId,
    bool allSeasons = false,
    bool forceRefresh = false,
  }) async =>
      state = MatchesState(matches: _joues, includesAllSeasons: allSeasons);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Des matchs joués, un par semaine, le dernier en premier.
List<MatchModel> _joues(String resultats) => [
      for (final (i, r) in resultats.split('').indexed)
        MatchModel(
          id: '$i',
          seasonId: 's',
          opponentId: 'o',
          kickoffAt: DateTime(2026, 12, 20).subtract(Duration(days: 7 * i)),
          isHome: true,
          plannedDurationMinutes: 90,
          status: 'termine',
          ownScore: r == 'V' ? 2 : 1,
          opponentScore: r == 'D' ? 2 : 1,
        ),
    ];

PlayerStatistics _joueur(String nom, int matchs, int buts) => PlayerStatistics(
      period: StatisticsPeriod.current,
      periodLabel: '',
      rank: 1,
      displayOrder: 1,
      playerName: nom,
      profileId: nom,
      isGoalkeeper: false,
      matchesPlayed: matchs,
      wins: 0,
      draws: 0,
      losses: 0,
      goals: buts,
      assists: 0,
      hdm: 0,
      cleanSheets: 0,
    );

const _serie = TeamStreak(
  length: 4,
  startDate: '2026-09-13',
  endDate: '2026-10-11',
);
const _rien = TeamStreak(length: 0, startDate: null, endDate: null);

const _equipe = TeamStatistics(
  period: StatisticsPeriod.current,
  periodLabel: '',
  matchesPlayed: 11,
  wins: 7,
  draws: 2,
  losses: 2,
  goalsFor: 28,
  goalsAgainst: 12,
  goalDifference: 16,
  recentResults: ['V', 'V', 'D', 'N', 'V'],
  scoreMarginDistribution: {-7: 1, 0: 2, 14: 8},
  bestWinStreak: _serie,
  bestUnbeatenStreak: _serie,
  worstLossStreak: _rien,
  worstWinlessStreak: _rien,
);

void main() {
  setUp(() => NouveauDesign.regle(actif: true));
  tearDown(() => NouveauDesign.regle(actif: false));

  Future<void> ouvre(
    WidgetTester tester, {
    String? partie,
    Object? panne,
    Size taille = const Size(390, 844),
    double texte = 1,
    String resultats = 'VVVND',
    List<HistoricalMatchResult> archives = const [],
  }) async {
    await tester.binding.setSurfaceSize(taille);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider
              .overrideWith((ref) => AuthController(_Compte())),
          clubModulesProvider
              .overrideWith((ref) async => const ClubModules.allEnabled()),
          openSeasonIdProvider.overrideWith((ref) async => null),
          matchesControllerProvider
              .overrideWith((ref) => _Matchs(_joues(resultats))),
          allHistoricalMatchesProvider
              .overrideWith((ref) => Stream.value(archives)),
          statisticsBadgeEmblemsProvider.overrideWith((ref) async => const {}),
          teamStatisticsPeriodProvider
              .overrideWith((ref, periode) async => _equipe),
          statisticsPeriodProvider.overrideWith((ref, periode) async {
            if (panne != null) throw panne;
            return StatisticsPeriodData(
              period: periode,
              label: '',
              players: [
                _joueur('Karim', 12, 1),
                _joueur('Pierre-Emmanuel', 10, 9),
                _joueur('Bartholomé', 10, 0),
              ],
            );
          }),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(texte)),
            child: child!,
          ),
          home: StatsHubPage(initialSection: partie),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> ordre(WidgetTester tester) {
    final noms = ['Karim', 'Pierre-Emmanuel', 'Bartholomé'];
    double haut(String n) => tester.getCenter(find.text(n)).dy;
    return noms..sort((a, b) => haut(a).compareTo(haut(b)));
  }

  testWidgets('toucher une colonne classe, la toucher encore inverse',
      (tester) async {
    await ouvre(tester, taille: const Size(1000, 844));
    expect(find.text('Classés par matchs joués'), findsOneWidget);
    expect(ordre(tester), ['Karim', 'Pierre-Emmanuel', 'Bartholomé']);

    await tester.tap(find.text('Buts'));
    await tester.pumpAndSettle();
    expect(find.text('Classés par buts'), findsOneWidget);
    expect(ordre(tester), ['Pierre-Emmanuel', 'Karim', 'Bartholomé']);
    // Zéro but : pas de rang.
    expect(find.text('–'), findsOneWidget);

    await tester.tap(find.text('Buts'));
    await tester.pumpAndSettle();
    expect(ordre(tester), ['Bartholomé', 'Karim', 'Pierre-Emmanuel']);
  });

  testWidgets('les titres glissent avec les chiffres, le joueur reste à gauche',
      (tester) async {
    await ouvre(tester);
    final nom = tester.getTopLeft(find.text('Karim'));
    final titre = tester.getTopLeft(find.text('Buts'));
    await tester.drag(find.text('12'), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Karim')), nom);
    expect(tester.getTopLeft(find.text('Joueur')).dx, lessThan(60));
    expect(tester.getTopLeft(find.text('Buts')).dx, lessThan(titre.dx - 80));
  });

  testWidgets('une panne propose de réessayer', (tester) async {
    await ouvre(tester, panne: StateError('Serveur indisponible'));
    expect(find.text('Statistiques indisponibles'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('l’équipe : les dates en toutes lettres, zéro sans date',
      (tester) async {
    await ouvre(tester, partie: 'team', taille: const Size(390, 1600));
    expect(
      find.text('du 13 septembre au 11 octobre 2026'),
      findsNWidgets(2),
    );
    expect(find.text('défaite d’affilée'), findsOneWidget);
    expect(find.text('Aucune série'), findsNWidgets(2));
  });

  for (final (resultats, dit) in const [
    ('VVV', 'En ce moment\u00A0: 3 victoires d’affilée'),
    (
      'VVNVND',
      'En ce moment\u00A0: 2 victoires d’affilée\net 5 matchs sans défaite',
    ),
    ('NVD', 'En ce moment\u00A0: 2 matchs sans défaite'),
    ('VD', 'En ce moment\u00A0: 1 victoire d’affilée'),
    ('DVVV', 'Pas de série en cours'),
    ('', 'Pas de série en cours'),
  ]) {
    testWidgets('l’équipe : la série du moment ($resultats)', (tester) async {
      await ouvre(
        tester,
        partie: 'team',
        taille: const Size(390, 1600),
        resultats: resultats,
      );
      expect(find.text(dit), findsOneWidget);
      // Avant les records, qui restent les mêmes.
      expect(
        tester.getCenter(find.text(dit)).dy,
        lessThan(tester.getCenter(find.text('victoires d’affilée')).dy),
      );
    });
  }

  testWidgets('l’équipe : la série du moment compte les matchs d’avant l’appli',
      (tester) async {
    await ouvre(
      tester,
      partie: 'team',
      taille: const Size(390, 1600),
      resultats: 'V',
      archives: [
        for (var i = 1; i <= 2; i++)
          HistoricalMatchResult(
            id: 'a$i',
            date: DateTime(2026, 10, i),
            opponentName: 'Adverse',
            ownScore: 3,
            opponentScore: 0,
            isHome: true,
          ),
      ],
    );
    expect(
      find.text('En ce moment\u00A0: 3 victoires d’affilée'),
      findsOneWidget,
    );
  });

  testWidgets('l’équipe : pas de série du moment dans les saisons passées',
      (tester) async {
    await ouvre(tester, partie: 'team', taille: const Size(390, 1600));
    expect(find.textContaining('En ce moment'), findsOneWidget);
    for (final autre in ['Précédente', 'Toutes']) {
      await tester.tap(find.text(autre));
      await tester.pumpAndSettle();
      expect(find.text('Séries'), findsOneWidget);
      expect(find.textContaining('En ce moment'), findsNothing);
    }
  });

  for (final (taille, texte) in const [
    (Size(320, 568), 2.0),
    (Size(684, 390), 1.0),
    (Size(1280, 800), 1.3),
  ]) {
    testWidgets('rien ne déborde ($taille, texte × $texte)', (tester) async {
      for (final partie in ['players', 'team']) {
        await tester.pumpWidget(const SizedBox());
        await ouvre(tester, partie: partie, taille: taille, texte: texte);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
