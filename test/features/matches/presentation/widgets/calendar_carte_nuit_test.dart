import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/domain/calendar_ligne.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';

import '../../../../core/nuit/gestes_nuit.dart';

/// La carte d'un rendez-vous dans le calendrier.
void main() {
  const adresse = 'INP - 223 Rue des Arts - 31670 - Labège';

  Future<void> montre(
    WidgetTester t, {
    String chez = 'Les Tilleuls',
    String loin = 'FC Booster',
    bool nousAGauche = true,
    (int, int)? score,
    String? lieu,
    CalendarGenreNuit genre = CalendarGenreNuit.championnat,
  }) async {
    await vraiePolice(t);
    t.view.physicalSize = const Size(375, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CalendarCarteNuit(
              ligne: CalendarLigne(
                when: DateTime.utc(2027, 1, 10, 9),
                title: '$chez - $loin',
                homeName: chez,
                awayName: loin,
                address: lieu,
              ),
              genre: genre,
              type: 'Championnat',
              nousAGauche: nousAGauche,
              score: score,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('le lecteur d’écran annonce victoire, défaite ou nul', (t) async {
    final lecteur = t.ensureSemantics();
    for (final (score, mot) in [
      ((3, 1), '3 – 1, Victoire'),
      ((1, 3), '1 – 3, Défaite'),
      ((2, 2), '2 – 2, Nul'),
    ]) {
      await montre(t, score: score);
      expect(find.bySemanticsLabel(RegExp(mot)), findsOneWidget);
    }
    // À l'extérieur, le score suit l'ordre des noms.
    await montre(t, score: (3, 1), nousAGauche: false);
    expect(find.bySemanticsLabel(RegExp('1 – 3, Victoire')), findsOneWidget);
    lecteur.dispose();
  });

  testWidgets('seul notre club porte son écusson, de son côté', (t) async {
    await montre(t, score: (3, 4));
    final ecusson = find.byType(Image);
    expect(ecusson, findsOneWidget);
    expect(
      t.getCenter(ecusson).dx,
      lessThan(t.getCenter(find.text('3 – 4')).dx),
    );
    await montre(t, score: (3, 4), nousAGauche: false);
    expect(
      t.getCenter(ecusson).dx,
      greaterThan(t.getCenter(find.text('4 – 3')).dx),
    );
  });

  testWidgets('un nom très long est écrit en entier', (t) async {
    const long = 'Racing Club Toulouse Métropole Saint-Agne';
    await montre(t, loin: long);
    final nom = t.widget<Text>(find.text(long));
    expect(nom.maxLines, isNull);
    expect(nom.overflow, isNull);
    expect(t.takeException(), isNull);
  });

  testWidgets('l’adresse s’affiche quand elle est connue, et s’ouvre',
      (t) async {
    await montre(t);
    expect(find.byIcon(NuitIcones.locationOn), findsNothing);

    await montre(t, lieu: adresse);
    await t.tap(find.text(adresse));
    await t.pumpAndSettle();
    expect(find.text('Adresse du match'), findsOneWidget);
  });

  test('chaque sorte de rendez-vous a sa couleur, avant et après le match', () {
    for (final archive in [false, true]) {
      CalendarGenreNuit genre(String type) =>
          CalendarGenreNuit.duMatch(type, archive: archive);
      expect(genre('championnat'), CalendarGenreNuit.championnat);
      expect(genre('amical'), CalendarGenreNuit.amical);
      expect(genre('entre_nous'), CalendarGenreNuit.entreNous);
    }
    expect(
      CalendarGenreNuit.duMatch('autre', archive: true),
      CalendarGenreNuit.inconnu,
    );
    expect(
      CalendarGenreNuit.duMatch('amical', annule: true),
      CalendarGenreNuit.annule,
    );
    final fonds = {for (final g in CalendarGenreNuit.values) g.fond};
    expect(fonds, hasLength(CalendarGenreNuit.values.length));
  });

  test('le texte blanc se lit sur chaque couleur (4,5:1 au moins)', () {
    double contraste(Color fond) => 1.05 / (fond.computeLuminance() + .05);
    for (final g in CalendarGenreNuit.values) {
      for (final fond in [g.fond, g.bandeau, g.pied]) {
        expect(contraste(fond), greaterThanOrEqualTo(4.5), reason: g.name);
      }
    }
  });
}
