import 'package:petit_filet/core/widgets/fixture_score.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/match_history_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MatchModel finishedMatch({required String matchType, String? address}) =>
      MatchModel(
        id: 'match',
        seasonId: 'season',
        opponentId: matchType == 'entre_nous' ? '' : 'opponent',
        kickoffAt: DateTime.utc(2026, 8, 10, 17),
        isHome: true,
        plannedDurationMinutes: 90,
        status: 'termine',
        ownScore: null,
        opponentScore: null,
        matchType: matchType,
        address: address,
      );

  Future<void> pumpCard(WidgetTester tester, MatchModel match) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: MatchHistoryCard(match: match)),
        ),
      ),
    );
  }

  testWidgets(
    'un Match entre nous terminé garde son libellé et ne se clique pas',
    (tester) async {
      await pumpCard(tester, finishedMatch(matchType: 'entre_nous'));

      expect(find.text('Match entre nous'), findsOneWidget);
      expect(find.text('Adversaire'), findsNothing);
      expect(find.byType(InkWell), findsNothing);
    },
  );

  testWidgets(
    'un match classique terminé conserve sa navigation',
    (tester) async {
      await pumpCard(tester, finishedMatch(matchType: 'championnat'));

      expect(find.byType(InkWell), findsOneWidget);
    },
  );

  testWidgets(
    'un match annulé dont la date est passée ne se clique pas et annonce '
    'son annulation',
    (tester) async {
      await pumpCard(
        tester,
        MatchModel(
          id: 'match',
          seasonId: 'season',
          opponentId: 'opponent',
          kickoffAt: DateTime.utc(2026, 10, 20, 19),
          isHome: false,
          plannedDurationMinutes: 90,
          status: 'annule',
          ownScore: null,
          opponentScore: null,
          matchType: 'amical',
          opponentName: 'TOAC Foot Loisir 2',
        ),
      );

      expect(find.textContaining('Match annulé'), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
    },
  );

  testWidgets('un match terminé affiche son adresse', (tester) async {
    const address =
        'Complexe Sportif de Toulouse INP - 223 Rue des Arts - 31670 - Labège';
    await pumpCard(
      tester,
      finishedMatch(matchType: 'championnat', address: address),
    );

    expect(find.byIcon(Icons.place_outlined), findsNothing);
    expect(find.text(address), findsOneWidget);
  });

  MatchModel scored({
    required bool isHome,
    String matchType = 'championnat',
    String? opponentName = 'FC Booster',
  }) =>
      MatchModel(
        id: 'match',
        seasonId: 'season',
        opponentId: matchType == 'entre_nous' ? '' : 'opponent',
        kickoffAt: DateTime.utc(2026, 8, 10, 17),
        isHome: isHome,
        plannedDurationMinutes: 90,
        status: 'termine',
        ownScore: 0,
        opponentScore: 2,
        opponentName: opponentName,
        matchType: matchType,
      );

  testWidgets(
    'à l’extérieur : « Adversaire — Club », score dans l’ordre du match',
    (tester) async {
      await pumpCard(tester, scored(isHome: false));

      final left = tester.getCenter(find.text('FC Booster')).dx;
      final right = tester.getCenter(find.text('AS Grinta')).dx;
      expect(left, lessThan(right));
      // Nous perdons 0-2 chez eux : eux (2) d'abord.
      expect(
          find.byWidgetPredicate((w) => w is FixtureScore && w.text == '2 – 0'),
          findsOneWidget);
    },
  );

  testWidgets(
    'à domicile : « Club — Adversaire », score centré entre les deux noms',
    (tester) async {
      await pumpCard(tester, scored(isHome: true));

      final left = tester.getCenter(find.text('AS Grinta')).dx;
      final right = tester.getCenter(find.text('FC Booster')).dx;
      expect(left, lessThan(right));
      final score = tester
          .getCenter(find
              .byWidgetPredicate((w) => w is FixtureScore && w.text == '0 – 2'))
          .dx;
      expect(score, greaterThan(left));
      expect(score, lessThan(right));
    },
  );

  testWidgets(
    'un Match entre nous terminé montre son score',
    (tester) async {
      await pumpCard(
        tester,
        scored(isHome: true, matchType: 'entre_nous', opponentName: null),
      );

      expect(find.text('Match entre nous'), findsOneWidget);
      expect(find.text('0 – 2'), findsOneWidget);
    },
  );
}
