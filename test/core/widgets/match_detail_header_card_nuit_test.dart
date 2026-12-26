import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/match_detail_header_card.dart';

void main() {
  setUp(() => NouveauDesign.regle(actif: true));
  tearDown(() => NouveauDesign.regle(actif: false));

  Future<void> montre(WidgetTester t, MatchDetailHeaderCard carte) =>
      t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: SingleChildScrollView(child: carte)),
        ),
      );

  testWidgets('avant le match : date entière, VS et l’adresse', (t) async {
    await montre(
      t,
      MatchDetailHeaderCard(
        homeName: 'Les Tilleuls',
        awayName: 'Montcornu',
        ownIsHome: true,
        kickoffAt: DateTime.utc(2027, 1, 10, 9),
        matchType: 'championnat',
        typeLabel: 'Championnat · J12',
        address: '4 rue du Lavoir',
      ),
    );
    expect(find.text('Dimanche 10 janvier 2027'), findsOneWidget);
    expect(find.text('10h00'), findsOneWidget);
    expect(find.text('VS'), findsOneWidget);
    await t.tap(find.text('4 rue du Lavoir'));
    await t.pumpAndSettle();
    expect(find.text('Adresse du match'), findsOneWidget);
    await t.tap(find.text('Choisir le GPS'));
    await t.pumpAndSettle();
    expect(find.text('Waze'), findsOneWidget);
  });

  testWidgets('après : le score dans la couleur du résultat, et le vote',
      (t) async {
    var vote = 0;
    await montre(
      t,
      MatchDetailHeaderCard(
        homeName: 'Montcornu',
        awayName: 'Les Tilleuls',
        ownIsHome: false,
        kickoffAt: DateTime.utc(2027, 1, 10, 9),
        matchType: 'championnat',
        homeScore: 1,
        awayScore: 3,
        finished: true,
        motmActionLabel: 'Voter pour l’Homme du match',
        onMotmTap: () => vote++,
      ),
    );
    expect(find.text('VS'), findsNothing);
    expect(t.widget<Text>(find.text('3')).style!.color, NuitCouleurs.gagne);
    await t.tap(find.text('Voter pour l’Homme du match'));
    expect(vote, 1);
  });
}
