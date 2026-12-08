import 'package:petit_filet/core/widgets/fixture_score.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/historical_match_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  HistoricalMatchResult historical({String? address}) => HistoricalMatchResult(
        id: 'history-1',
        date: DateTime(2025, 10, 6, 20, 30),
        hasTime: true,
        opponentName: 'Ancien adversaire',
        ownScore: 3,
        opponentScore: 1,
        isHome: false,
        matchType: 'championnat',
        championshipRound: 7,
        address: address,
      );

  Widget app(HistoricalMatchResult match) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 500,
            child: HistoricalMatchCard(match: match),
          ),
        ),
      );

  testWidgets('historical card shows a clickable address when known',
      (tester) async {
    const address =
        'Stade Michel Saraiba - 8 bis Rue Claudius Rougenet - 31500 - Toulouse';
    await tester.pumpWidget(app(historical(address: address)));

    // La ligne serrée donne la date, l'adversaire et le score ; le type se lit
    // à la couleur et au lecteur d'écran.
    expect(find.text('Ancien\nadversaire'), findsOneWidget);
    // Match à l'extérieur : le score suit l'ordre du match (eux d'abord).
    expect(
        find.byWidgetPredicate((w) => w is FixtureScore && w.text == '1 – 3'),
        findsOneWidget);
    expect(find.text(address), findsOneWidget);
    // L'adresse s'affiche sans icône devant.
    expect(find.byIcon(Icons.place_outlined), findsNothing);

    await tester.tap(find.text(address));
    await tester.pumpAndSettle();

    expect(find.text('Adresse du match'), findsOneWidget);
    expect(find.text('Choisir le GPS'), findsOneWidget);
  });

  testWidgets('historical card omits the address row when unknown',
      (tester) async {
    await tester.pumpWidget(app(historical()));

    expect(find.text('Ancien\nadversaire'), findsOneWidget);
    expect(find.textContaining('Rue'), findsNothing);
  });
}
