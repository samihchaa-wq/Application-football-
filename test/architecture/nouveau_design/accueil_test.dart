// L'accueil, comparé à docs/refonte/sources/1-accueil.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/features/home/presentation/home_page.dart';

import 'accueil_outils.dart';
import 'photo_outils.dart';

const _heure = Duration(hours: 1);

void main() {
  /// L'accueil dans l'appli, avec le menu du bas.
  Future<void> ouvre(
    WidgetTester t,
    ListeDesMatchs liste, {
    direct,
    guide,
    double hauteur = 845,
  }) async {
    telephone(t, hauteur);
    await t.pumpWidget(
      appli(
        const HomePage(),
        onglet: 0,
        reglages: reglagesAccueil(liste, direct: direct, guide: guide),
      ),
    );
    await attends(t);
  }

  photographie('Le bouton Live bat pendant le match, pas avant ni après',
      (t) async {
    final direct = ValueNotifier(unDirect('not_started'));
    await ouvre(
      t,
      ListeDesMatchs([unMatch('m', const Duration(minutes: -10), 'Montcornu')]),
      direct: direct,
    );
    // L'onde blanche qui s'élargit autour du bouton.
    bool bat() => t
        .widgetList<Transform>(
          find.descendant(
            of: find.byKey(const ValueKey('Live')),
            matching: find.byType(Transform),
          ),
        )
        .any((w) => w.transform.getMaxScaleOnAxis() > 1.05);
    Future<bool> apres(String etat) async {
      direct.value = unDirect(etat, nous: 1);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      return bat();
    }

    expect(find.text('Live'), findsOneWidget);
    expect(bat(), isFalse, reason: 'pas commencé');
    expect(await apres('running'), isTrue, reason: 'en jeu');
    expect(await apres('halftime'), isTrue, reason: 'mi-temps');
    expect(await apres('paused'), isTrue, reason: 'en pause');
    expect(await apres('finished'), isFalse, reason: 'terminé');
  });

  photographie('« Rendez-vous » est juste sous l’adresse', (t) async {
    await ouvre(
      t,
      ListeDesMatchs([unMatch('m', _heure * 2, 'AS Montcornu')]),
    );
    final adresse = t.getRect(find.text(tilleuls));
    final quand = t.getRect(find.textContaining('Rendez-vous à'));
    expect(quand.top, adresse.bottom);
    expect(quand.left, adresse.left);
    if (!_petit(t)) expect(adresse.height, 22);
    await photo(t, 'jour');
  });

  photographie('Une adresse se touche sur la hauteur d’un doigt', (t) async {
    // Un peu au-dessus et un peu en dessous de sa ligne.
    for (final (lieu, de) in [
      (tilleuls, (Rect r) => r.topLeft + const Offset(60, -9)),
      (tilleuls, (Rect r) => r.bottomLeft + const Offset(60, 9)),
      (moulin, (Rect r) => r.topLeft + const Offset(60, -9)),
      (moulin, (Rect r) => r.bottomLeft + const Offset(60, 7)),
    ]) {
      await ouvre(
        t,
        ListeDesMatchs([
          unMatch('m', _heure * 2, 'AS Montcornu'),
          unMatch('d', _heure * -96, 'FC Pont-Merlan',
              nous: 3, eux: 1, adresse: moulin),
        ]),
      );
      await t.ensureVisible(find.text(lieu));
      await t.pump();
      await t.tapAt(de(t.getRect(find.text(lieu))));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Adresse du match'), findsOneWidget, reason: lieu);
    }
  });

  photographie('Une adresse très longue tient sur trois lignes', (t) async {
    const longue = 'Complexe sportif intercommunal de la Vallée-du-Lavoir, '
        'terrain synthétique numéro 2, 1250 avenue de la République, '
        '99123 Saint-Valbrume-en-Montcornu';
    const sansFin = '$longue, entrée des visiteurs par le parking du gymnase '
        'municipal, derrière la piste d’athlétisme';
    for (final adresse in [longue, sansFin]) {
      await ouvre(
        t,
        ListeDesMatchs([
          unMatch('m', _heure * 72, 'AS Montcornu', adresse: adresse),
          unMatch('d', _heure * -96, 'FC Pont-Merlan',
              nous: 3, eux: 1, adresse: adresse),
        ]),
      );
      if (_petit(t)) continue;
      final lignes = find.textContaining('Complexe sportif');
      expect(lignes, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        final texte = t.widget<Text>(lignes.at(i));
        expect(t.getSize(lignes.at(i)).height, lessThanOrEqualTo(3 * 22));
        // Entière, ou coupée entre deux mots.
        final ecrit = texte.data!;
        expect(
          ecrit == adresse ||
              ecrit.endsWith('…') &&
                  adresse.startsWith(ecrit.substring(0, ecrit.length - 1)),
          isTrue,
          reason: ecrit,
        );
        expect(ecrit == longue || adresse == sansFin, isTrue);
      }
      await photo(t, adresse == longue ? 'adresse-longue' : 'adresse-sans-fin');
    }
  });

  photographie('L’écusson est toujours avant le nom du club', (t) async {
    ClubIdentity.set(name: 'ES Valbrume', shortName: 'ESV');
    for (final chezNous in [true, false]) {
      await ouvre(
        t,
        ListeDesMatchs([
          unMatch('m', _heure * 72, 'US Carvannes', chezNous: chezNous),
        ]),
      );
      final ecusson = t.getRect(
        find.byWidgetPredicate(
          (w) => w is Image && w.image == ClubIdentity.crestImage,
        ),
      );
      final nom = t.getRect(_nom('ES Valbrume'));
      expect(ecusson.right, lessThan(nom.left),
          reason: 'chez nous : $chezNous');
      expect(nom.left - ecusson.right, lessThan(12));
    }
  });

  photographie('Des noms longs se plient côte à côte, avec l’écusson',
      (t) async {
    for (final (i, (nous, eux, avant)) in const [
      (
        'Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes',
        'Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume',
        'Olympique Football Club de Carvannes-la-Forêt',
      ),
      (
        'FC Saint-Valbrume-lès-Carvannes',
        'AS Montcornu',
        'Union Sportive Pont-Merlan',
      ),
      (
        'Racing Club de Valbrume',
        'Étoile de Montcornu',
        'Avenir de Pont-Merlan'
      ),
    ].indexed) {
      ClubIdentity.set(name: nous, shortName: nous);
      await ouvre(
        t,
        ListeDesMatchs([
          unMatch('m', _heure * 72, eux),
          unMatch('d', _heure * -96, avant, nous: 3, eux: 1),
        ]),
      );
      if (_petit(t)) continue;
      for (final (bloc, autre) in [(0, eux), (1, avant)]) {
        final a = t.getRect(_nom(nous).at(bloc));
        final b = t.getRect(_nom(autre));
        // Sur la même rangée, sur trois lignes au plus.
        expect(a.center.dy, moreOrLessEquals(b.center.dy, epsilon: 1));
        expect(a.right, lessThan(b.left));
        expect(a.height, lessThan(3 * 18 * 1.17 + 2), reason: '$nous, $bloc');
        expect(b.height, lessThan(3 * 18 * 1.17 + 2), reason: autre);
      }
      expect(find.textContaining('…'), findsNothing);
      await photo(t, 'longs-$i');
    }
  });
}

/// Le nom d'une équipe, sur une ou plusieurs lignes.
Finder _nom(String nom) => find.byWidgetPredicate(
      (w) => w is Text && w.semanticsLabel == nom,
    );

/// Le petit téléphone au texte agrandi.
bool _petit(WidgetTester t) => t.view.physicalSize.width < 700;
