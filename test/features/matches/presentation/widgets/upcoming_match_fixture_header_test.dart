import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required String status,
    int? ownScore,
    int? opponentScore,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          matchCoreProvider('m').overrideWith(
            (ref) async => MatchCore(
              kickoffAt: DateTime(2026, 12, 21, 10, 41),
              address: 'Stade municipal',
              opponentId: 'o',
              status: status,
              location: 'exterieur',
              opponentName: 'AS Muret',
              ownScore: ownScore,
              opponentScore: opponentScore,
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: UpcomingMatchFixtureHeader(matchId: 'm')),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('match terminé ouvert par une ancienne notification : son score',
      (tester) async {
    await pump(tester, status: 'termine', ownScore: 1, opponentScore: 3);

    expect(find.text('AS Muret'), findsOneWidget);
    // À l'extérieur : l'adversaire, à domicile, s'écrit en premier.
    expect(find.text('3 – 1'), findsOneWidget);
    expect(find.text('Stade municipal'), findsOneWidget);
  });

  testWidgets('match à venir : pas de score', (tester) async {
    await pump(tester, status: 'a_venir');

    expect(find.text('AS Muret'), findsOneWidget);
    expect(find.text('VS'), findsOneWidget);
  });

  testWidgets('match annulé : pas d’en-tête', (tester) async {
    await pump(tester, status: 'annule');

    expect(find.text('AS Muret'), findsNothing);
  });
}
