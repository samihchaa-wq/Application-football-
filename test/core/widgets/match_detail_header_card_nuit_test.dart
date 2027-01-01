import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/match_detail_header_card.dart';

void main() {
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

  testWidgets(
      'date, type et heure sur une ligne ; trop étroit, le type passe '
      'dessous', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    final carte = MatchDetailHeaderCard(
      homeName: 'Les Tilleuls',
      awayName: 'Montcornu',
      ownIsHome: true,
      kickoffAt: DateTime.utc(2027, 1, 7, 19, 30),
      matchType: 'championnat',
      typeLabel: 'Championnat · J9',
    );
    double milieu(String mot) => t.getCenter(find.text(mot)).dy;

    t.view.physicalSize = const Size(1400, 800);
    await montre(t, carte);
    expect(milieu('20h30'), milieu('Jeudi 7 janvier 2027'));
    expect(milieu('Champ. · J9'), milieu('Jeudi 7 janvier 2027'));
    expect(
      {
        for (final mot in ['Jeudi 7 janvier 2027', 'Champ. · J9', '20h30'])
          t.widget<Text>(find.text(mot)).style!.fontSize,
      },
      hasLength(1),
    );

    t.view.physicalSize = const Size(320, 800);
    await montre(t, carte);
    expect(
      milieu('Championnat · J9'),
      greaterThan(milieu('Jeudi 7 janvier 2027')),
    );
    expect(t.takeException(), isNull);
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

  testWidgets('un nom très long est écrit en entier, jamais coupé', (t) async {
    const long = 'Association Sportive Rouffiac Tolosan Football Club Loisir '
        'Vétérans du Dimanche Matin';
    await montre(
      t,
      MatchDetailHeaderCard(
        homeName: long,
        awayName: 'Les Tilleuls',
        ownIsHome: false,
        kickoffAt: DateTime.utc(2027, 1, 10, 9),
        typeLabel: 'Championnat · J12',
        address: 'Complexe sportif municipal Jean Bouin - 12 avenue '
            'des Sports - Bâtiment B - 31130 - Balma',
      ),
    );
    for (final text in t.widgetList<Text>(find.byType(Text))) {
      expect(text.overflow, isNot(TextOverflow.ellipsis), reason: text.data);
      expect(text.maxLines, isNull, reason: text.data);
    }
    final nom = find.byWidgetPredicate(
      (w) => w is Text && w.semanticsLabel == long,
    );
    expect(t.widget<Text>(nom).data!.replaceAll('\n', ' '), long);
    expect(t.takeException(), isNull);
  });

  testWidgets('seul notre club porte son écusson, de son côté', (t) async {
    await montre(
      t,
      MatchDetailHeaderCard(
        homeName: 'Montcornu',
        awayName: 'Les Tilleuls',
        ownIsHome: false,
        kickoffAt: DateTime.utc(2027, 1, 10, 9),
      ),
    );
    final ecusson = find.byType(Image);
    expect(ecusson, findsOneWidget);
    expect(
      t.getCenter(ecusson).dx,
      greaterThan(t.getCenter(find.text('VS')).dx),
    );
  });
}
