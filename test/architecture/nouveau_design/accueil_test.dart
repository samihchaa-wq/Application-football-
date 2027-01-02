import 'package:petit_filet/core/utils/club_time.dart';
// L'accueil, comparé à docs/refonte/valides/1-accueil.html.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/home/presentation/home_page.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'accueil_outils.dart';
import 'effectif_outils.dart';
import 'photo_outils.dart';

const _heure = Duration(hours: 1);

/// Note de qui l'accueil demande la fiche.
class _Fiches implements PlayerCardRepository {
  final demandes = <String>[];

  @override
  Future<PlayerCardKey?> keyForSeasonPlayer(String seasonPlayerId) async {
    demandes.add(seasonPlayerId);
    return (profileId: 'p1', fullName: 'Karim', isGoalkeeper: false);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  // Il est 10h : « dans deux heures » reste aujourd'hui, même si l'essai tourne
  // le soir.
  setUp(() {
    final jour = ServerClock.now().toClub();
    onEst(ClubTime.wallClock(jour.year, jour.month, jour.day, 10));
  });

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

  testWidgets('Deux touchers de suite sur un joueur ouvrent sa fiche',
      (t) async {
    final fiches = _Fiches();
    telephone(t, 845);
    final routeur = GoRouter(
      routes: [
        GoRoute(
            path: '/', builder: (_, __) => const Scaffold(body: HomePage())),
        GoRoute(
          path: '/stats/joueur',
          builder: (_, state) =>
              Text('Fiche ${state.uri.queryParameters['nom']}'),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    await t.pumpWidget(
      appli(
        const SizedBox(),
        routeur: routeur,
        reglages: [
          ...reglagesAccueil(
            ListeDesMatchs([unMatch('m', _heure * 48, 'AS Montcornu')]),
            effectif: UnEffectif(convoques: ['Hugo', 'Karim']),
          ),
          playerCardRepositoryProvider.overrideWithValue(fiches),
        ],
      ),
    );
    await attends(t);

    // La pelouse en 3D n'existe que dans un navigateur : on répond à sa place.
    final pelouse = find.byType(Pelouse);
    final noms = <Offset>[];
    t.widget<Pelouse>(pelouse).controleur.branche(
          touche: (p) {
            noms.add(p);
            return true;
          },
          joueur: (_) => 'Karim',
          date: () => const [],
          fige: ({required oui, required sansDate}) {},
        );
    final la =
        t.getRect(pelouse).topLeft + t.widget<Pelouse>(pelouse).zone.center;

    await t.tapAt(la);
    await t.pump();
    expect(noms, hasLength(1), reason: 'le prénom, tout de suite');
    expect(fiches.demandes, isEmpty);

    await t.tapAt(la + const Offset(45, 0));
    await t.pump();
    expect(fiches.demandes, ['sp-Karim']);
    expect(noms, hasLength(1));
    await attends(t);
    expect(find.text('Fiche Karim'), findsOneWidget);
  });

  testWidgets('Le cercle part de la fin du dernier match', (t) async {
    // Fini il y a presque 20 jours ; les réponses ouvrent dans presque 10.
    final liste = ListeDesMatchs([
      unMatch('s', _heure * 24 * 16, 'US Carvannes'),
      unMatch('d', _heure * -24 * 20, 'FC Pont-Merlan', nous: 3, eux: 1),
    ]);
    telephone(t, 845);
    await t.pumpWidget(
      appli(
        const HomePage(),
        onglet: 0,
        reglages: reglagesAccueil(liste, ouvreDans: _heure * 24 * 10),
      ),
    );
    await attends(t);
    final trace = t.widget<Pelouse>(find.byType(Pelouse)).etat.trace!;
    expect(trace, inInclusiveRange(.6, .75));
  });

  testWidgets('Ton joueur est reconnu avant que ta réponse soit relue',
      (t) async {
    // Présent touché, le serveur rend la liste d'abord, ta réponse ensuite.
    telephone(t, 845);
    await t.pumpWidget(
      appli(
        const HomePage(),
        onglet: 0,
        reglages: reglagesAccueil(
          ListeDesMatchs([unMatch('s', _heure * 24 * 3, 'US Carvannes')]),
          effectif: UnEffectif(convoques: ['Adam', 'moi', 'Basile']),
        ),
      ),
    );
    await attends(t);
    final joueurs = t.widget<Pelouse>(find.byType(Pelouse)).etat.joueurs;
    expect(joueurs, hasLength(3));
    expect([
      for (final j in joueurs)
        if (j.moi) j.id
    ], [
      'moi'
    ]);
  });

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

  final suivant = unMatch('s', _heure * 24 * 7, 'US Carvannes',
      chezNous: false, journee: 13, adresse: moulin);
  final avant =
      unMatch('d', _heure * -24 * 7, 'FC Pont-Merlan', nous: 3, eux: 1);

  /// Un direct à 2 – 1, que l'arbitre va siffler.
  Future<(ListeDesMatchs, ValueNotifier<MatchLiveStateBundle>)> finDeMatch(
    WidgetTester t,
  ) async {
    MatchModel match(String direct) => unMatch(
          'm',
          const Duration(minutes: -98),
          'AS Montcornu',
          journee: 12,
          direct: direct,
          scoreDirect: (2, 1),
        );
    final direct = ValueNotifier(
      unDirect('running', nous: 2, eux: 1, mi: 2, secondes: 5390),
    );
    final liste = ListeDesMatchs([match('running'), suivant, avant])
      ..aRelire = [match('finished'), suivant, avant];
    await ouvre(t, liste, direct: direct);
    expect(find.text('En direct'), findsOneWidget);
    return (liste, direct);
  }

  Future<void> siffle(
    WidgetTester t,
    ValueNotifier<MatchLiveStateBundle> direct,
  ) async {
    direct.value = unDirect('finished', nous: 2, eux: 1, mi: 2, secondes: 5400);
    await t.pump();
    await t.pump();
  }

  /// Le score de « Dernier match » : son milieu, combien de fois il est agrandi
  /// et sa couleur.
  (Offset, double, Color?) score(WidgetTester t, String ecrit) {
    final la = find.text(ecrit);
    final place = t.getRect(la);
    return (
      place.center,
      place.height / t.getSize(la).height,
      t.widget<Text>(la).style!.color,
    );
  }

  /// Rien ne cache le bout d'un texte.
  bool entier(WidgetTester t, String ecrit) {
    final place = t.getRect(find.text(ecrit));
    var enfant = t.renderObject(find.text(ecrit));
    for (var p = enfant.parent; p != null; enfant = p, p = p.parent) {
      final coupe = p.describeApproximatePaintClip(enfant);
      if (coupe == null) continue;
      final vu = MatrixUtils.transformRect(p.getTransformTo(null), coupe);
      if (vu.intersect(place) != place) return false;
    }
    return true;
  }

  photographie('Au coup de sifflet final, le score reste, puis il tombe',
      (t) async {
    final (liste, direct) = await finDeMatch(t);
    await siffle(t, direct);
    expect(liste.relue, 1, reason: 'le match est fini : la liste a changé');

    // Il reste quelques secondes.
    await t.pump(const Duration(seconds: 6));
    expect(find.text('En direct'), findsOneWidget);
    final cercle = t.getCenter(find.textContaining('Terminé'));
    expect(find.text('3 – 1'), findsOneWidget);

    // Le match suivant prend la pelouse. Le score part du milieu du cercle.
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('En direct'), findsNothing);
    expect(find.text('Prochain match'), findsOneWidget);
    expect(find.text('3 – 1'), findsNothing);
    var (milieu, echelle, couleur) = score(t, '2 – 1');
    expect((milieu - cercle).distance, lessThan(1));
    expect(echelle, moreOrLessEquals(3, epsilon: .01));
    expect(couleur, Colors.white);
    expect(entier(t, '2 – 1'), isTrue, reason: 'il est sorti de sa bulle');

    // Il fait un tiers du chemin en blanc, puis prend sa couleur.
    const course = Cubic(.45, 0, .2, 1);
    for (final (ms, blanc) in [(200, true), (620, false)]) {
      await t.pump(Duration(milliseconds: ms == 200 ? 200 : 420));
      final v = course.transform(ms / 950);
      (milieu, echelle, couleur) = score(t, '2 – 1');
      expect(couleur, blanc ? Colors.white : NuitCouleurs.gagne, reason: '$ms');
      expect(
        echelle,
        moreOrLessEquals(
          v < .34 ? 3 - .7 * v / .34 : 2.3 - 1.3 * (v - .34) / .66,
          epsilon: .02,
        ),
        reason: '$ms',
      );
      await photo(t, 'fin-chute-$ms');
    }
    await t.pump(const Duration(milliseconds: 400));
    (milieu, echelle, couleur) = score(t, '2 – 1');
    expect(echelle, 1);
    expect(couleur, NuitCouleurs.gagne);
    expect(milieu.dy, greaterThan(cercle.dy));
    // Il est entre les deux équipes.
    if (!_petit(t)) {
      final nous = t.getRect(_nom(ClubIdentity.name).last);
      expect(milieu.dx, greaterThan(nous.right));
      expect(milieu.dx, lessThan(t.getRect(_nom('AS Montcornu')).left));
    }
    await photo(t, 'fin-pose');
  });

  photographie('Une liste relue trop tôt attend que le score soit resté',
      (t) async {
    final (liste, direct) = await finDeMatch(t);
    await siffle(t, direct);
    // La nouvelle liste est là, et le Calendrier la relit encore.
    await liste.load(forceRefresh: true);
    await t.pump(const Duration(seconds: 3));
    expect(find.textContaining('Terminé'), findsOneWidget);
    expect(find.text('2 – 1'), findsNothing);
    await t.pump(const Duration(seconds: 4));
    expect(find.text('2 – 1'), findsOneWidget);
  });

  photographie('Réseau coupé à la fin, le score attend la liste', (t) async {
    final (liste, direct) = await finDeMatch(t);
    final finie = liste.aRelire;
    liste.aRelire = null;
    await siffle(t, direct);
    await t.pump(const Duration(seconds: 20));
    expect(find.textContaining('Terminé'), findsOneWidget);
    liste.aRelire = finie;
    await liste.load(forceRefresh: true);
    await t.pump();
    expect(find.textContaining('Terminé'), findsNothing);
    expect(score(t, '2 – 1').$2, moreOrLessEquals(3, epsilon: .01));
  });

  photographie('Sans mouvement, le score change de place d’un coup', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (_, direct) = await finDeMatch(t);
    await siffle(t, direct);
    await t.pump(const Duration(milliseconds: 6500));
    final (_, echelle, couleur) = score(t, '2 – 1');
    expect((echelle, couleur), (1, NuitCouleurs.gagne));
  });

  photographie('Sans compte rendu, « Dernier match » dit le score du direct',
      (t) async {
    for (final (chezNous, eux, ecrit, couleur) in [
      (true, 1, '2 – 1', NuitCouleurs.gagne),
      (false, 1, '1 – 2', NuitCouleurs.gagne),
      (true, 2, '2 – 2', NuitCouleurs.nul),
      (false, 4, '4 – 2', NuitCouleurs.perdu),
    ]) {
      await ouvre(
        t,
        ListeDesMatchs([
          unMatch('m', _heure * -20, 'AS Montcornu',
              chezNous: chezNous, direct: 'finished', scoreDirect: (2, eux)),
        ]),
      );
      expect(score(t, ecrit).$2, 1);
      expect(score(t, ecrit).$3, couleur, reason: ecrit);
    }
    // Un direct que personne n'a terminé n'a pas de score final.
    await ouvre(
      t,
      ListeDesMatchs([
        unMatch('m', _heure * -20, 'AS Montcornu',
            direct: 'running', scoreDirect: (2, 1)),
      ]),
    );
    expect(find.text('– –'), findsOneWidget);
    expect(find.text('2 – 1'), findsNothing);
  });

  photographie('Sans direct, le match quitte la pelouse à l’heure prévue',
      (t) async {
    addTearDown(ServerClock.reset);
    await ouvre(
      t,
      ListeDesMatchs([
        unMatch('m', const Duration(minutes: -104), 'AS Montcornu'),
        suivant,
      ]),
    );
    expect(find.text('En direct'), findsOneWidget);
    final la = DateTime.now();
    ServerClock.calibrate(
      serverNow: ServerClock.now().add(const Duration(minutes: 2)),
      sentAt: la,
      receivedAt: la,
    );
    await t.pump(const Duration(seconds: 30));
    await t.pump();
    expect(find.text('En direct'), findsNothing);
    expect(find.text('Dernier match'), findsOneWidget);
  });

  photographie('La pelouse ne se refait pas quand les matchs arrivent',
      (t) async {
    final liste = ListeDesMatchs(const [], charge: true);
    await ouvre(t, liste);
    final pelouse = t.element(find.byType(Pelouse));
    liste.aRelire = [suivant];
    await liste.load(forceRefresh: true);
    await t.pump();
    expect(find.text('Prochain match'), findsOneWidget);
    expect(t.element(find.byType(Pelouse)), same(pelouse));
  });

  photographie('« Match entre nous » n’est écrit qu’une fois', (t) async {
    await ouvre(
      t,
      ListeDesMatchs([unMatch('m', _heure * 48, '', type: 'entre_nous')]),
    );
    expect(find.text('Match entre nous'), findsOneWidget);
    await photo(t, 'entre-nous-accueil');
  });

  photographie('Dernier match sans score : on dit pourquoi', (t) async {
    await ouvre(
      t,
      ListeDesMatchs([
        unMatch('m', _heure * 48, 'AS Montcornu'),
        unMatch('d', _heure * -48, 'FC Pont-Merlan'),
      ]),
    );
    expect(find.text('Dernier match'), findsOneWidget);
    expect(find.text('Résultat en attente'), findsOneWidget);
    await photo(t, 'score-attendu');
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
        for (final page in [
          '/admin/club/maillots',
          '/admin/season',
          '/admin',
        ])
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
      ('identity', '/admin/club/maillots'),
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
    expect(find.text('/admin/club/maillots'), findsNothing);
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
