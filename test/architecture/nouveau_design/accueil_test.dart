// L'accueil, comparé à docs/refonte/sources/1-accueil.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/home/presentation/home_page.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  /// Un club tout neuf, sur les pages où mènent ses étapes.
  Future<GoRouter> ouvreNeuf(
    WidgetTester t,
    ClubStartProgress ou, {
    List<MatchModel> matchs = const [],
    Duration ouvreDans = const Duration(days: 6),
  }) async {
    SharedPreferences.setMockInitialValues({});
    telephone(t);
    final routeur = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: HomePage()),
        ),
        for (final page in ['/admin/club', '/admin/season', '/admin'])
          GoRoute(path: page, builder: (_, __) => Text(page)),
      ],
    );
    await t.pumpWidget(
      appli(
        const SizedBox(),
        routeur: routeur,
        reglages: reglagesAccueil(
          ListeDesMatchs(matchs),
          guide: ou,
          ouvreDans: ouvreDans,
        ),
      ),
    );
    await attends(t);
    return routeur;
  }

  ClubStartProgress faites(int n) => ClubStartProgress(
        hasLogo: n > 0,
        hasOpenSeason: n > 1,
        hasMatches: n > 2,
        activeMembers: n > 3 ? 15 : 1,
      );

  /// Le rond d'une étape : sa couleur, et l'épaisseur de son trait.
  (Color?, double) rond(WidgetTester t, String etape) {
    final d = t
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byKey(Key('club-start-step-$etape')),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((w) => w.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((d) => d.shape == BoxShape.circle);
    final trait = d.border?.top;
    return trait == null ? (d.color, 0) : (trait.color, trait.width);
  }

  photographie('Un club tout neuf suit ses quatre étapes', (t) async {
    const etapes = {
      'identity': 'Logo et couleurs du club',
      'season': 'Créer la saison',
      'match': 'Ajouter le prochain match',
      'players': 'Inviter les joueurs',
    };
    for (var n = 0; n < 3; n++) {
      await ouvreNeuf(t, faites(n));
      expect(find.text('Aucun match pour le moment.'), findsOneWidget);
      expect(
        find.text('Quatre étapes pour lancer ton club, dans cet ordre.'),
        findsOneWidget,
      );
      for (final titre in ['Bien démarrer', '$n/4']) {
        expect(t.widget<Text>(find.text(titre)).style!.fontSize, 24);
      }
      for (final (i, e) in etapes.entries.indexed) {
        expect(find.text(e.value), findsOneWidget);
        expect(
          rond(t, e.key),
          i < n
              ? (NuitCouleurs.gagne, 0)
              : i == n
                  ? (NuitCouleurs.perdu, 3)
                  : (NuitCouleurs.bord, 2),
          reason: '${e.value}, $n faites',
        );
      }
      // Rien d'autre : les précisions sont dans le Calendrier.
      expect(find.textContaining('Réglages du club'), findsNothing);
      await photo(t, 'neuf-$n');
    }
  });

  photographie('Une étape s’ouvre au toucher, si elle est possible', (t) async {
    Future<void> touche(String etape) async {
      final la = find.byKey(Key('club-start-step-$etape'));
      await t.ensureVisible(la);
      await t.pump();
      await t.tap(la);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    for (final (etape, page) in [
      ('identity', '/admin/club'),
      ('season', '/admin/season'),
      ('players', '/admin'),
    ]) {
      await ouvreNeuf(t, faites(0));
      await touche(etape);
      expect(find.text(page), findsOneWidget);
    }
    // Sans saison ouverte, aucun match ne peut être créé : il le dit.
    await ouvreNeuf(t, faites(1));
    expect(find.text('Possible une fois la saison créée.'), findsNothing);
    await touche('match');
    expect(find.text('Possible une fois la saison créée.'), findsOneWidget);
    // Une étape faite ne mène plus nulle part.
    await touche('identity');
    expect(find.text('/admin/club'), findsNothing);
  });

  photographie('Le premier match ajouté, le guide se fait petit', (t) async {
    final match = unMatch('m', _heure * 24 * 13, 'AS Montcornu', journee: 12);
    await ouvreNeuf(t, faites(3), matchs: [match]);
    expect(find.text('Prochain match'), findsOneWidget);
    for (final titre in ['Bien démarrer', '3/4']) {
      expect(t.widget<Text>(find.text(titre)).style!.fontSize, 18);
    }
    // Il ne reste que ce qui n'est pas fait.
    expect(find.text('Inviter les joueurs'), findsOneWidget);
    expect(rond(t, 'players'), (NuitCouleurs.perdu, 3.0));
    for (final fait in [
      'Logo et couleurs du club',
      'Créer la saison',
      'Ajouter le prochain match',
      'Quatre étapes pour lancer ton club, dans cet ordre.',
    ]) {
      expect(find.text(fait), findsNothing);
    }
    if (!_petit(t)) {
      final reste = t.getRect(find.text('Inviter les joueurs'));
      final masque = t.getRect(find.text('Masquer le guide'));
      expect(masque.center.dy, moreOrLessEquals(reste.center.dy, epsilon: 1));
      expect(masque.left, greaterThan(reste.right));
    }
    await photo(t, 'neuf-3');

    await t.ensureVisible(find.text('Masquer le guide'));
    await t.pump();
    await t.tap(find.text('Masquer le guide'));
    await t.pump(const Duration(seconds: 1));
    final gardees = await SharedPreferences.getInstance();
    expect(gardees.getBool('pf-club-start-guide-hidden'), isTrue);
  });
}

/// Le nom d'une équipe, sur une ou plusieurs lignes.
Finder _nom(String nom) => find.byWidgetPredicate(
      (w) => w is Text && w.semanticsLabel == nom,
    );

/// Le petit téléphone au texte agrandi.
bool _petit(WidgetTester t) => t.view.physicalSize.width < 700;
