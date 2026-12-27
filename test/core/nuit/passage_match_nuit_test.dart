import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

/// Un accueil et une fiche réduits à leurs morceaux, à des places rondes : la
/// bulle finit à 460, la fenêtre à 220. Son bord remonte donc de 240.
const _bulle = Rect.fromLTRB(10, 60, 380, 460);
const _fenetre = Rect.fromLTRB(10, 60, 380, 220);
const _courbe = Cubic(.5, 0, .1, 1);

Widget _a(Rect r, Widget child) => Positioned.fromRect(rect: r, child: child);

/// Compte les fois où la pelouse est montée, puis démontée.
class _Pelouse extends StatefulWidget {
  const _Pelouse(this.journal);

  final List<String> journal;

  @override
  State<_Pelouse> createState() => _PelouseState();
}

class _PelouseState extends State<_Pelouse> {
  @override
  void initState() {
    super.initState();
    widget.journal.add('montée');
  }

  @override
  void dispose() {
    widget.journal.add('démontée');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.green);
}

class _Essai {
  _Essai({
    this.jour = 'Dimanche',
    this.adresseLarge = 330,
    this.parLeNavigateur = false,
  }) {
    depart
      ..matchId = 'm'
      ..motsPeints = (() => [
            (mot: jour, milieu: const Offset(185, 150), taille: 36),
            (mot: '12 mai', milieu: const Offset(185, 190), taille: 36),
            (mot: '15h00', milieu: const Offset(185, 230), taille: 36),
          ])
      ..fige = ({required oui, required sansDate}) => pelouse.add(
            !oui
                ? 'libre'
                : sansDate
                    ? 'figée sans la date'
                    : 'figée',
          );
  }

  /// Ce que dit l'herbe : la fiche écrit toujours « Dimanche ».
  final String jour;
  final double adresseLarge;

  /// Sur un iPhone, le geste du navigateur a déjà montré la page d'avant.
  bool parLeNavigateur;
  final depart = DepartNuit();
  final pelouse = <String>[];
  var touchers = 0;

  static const adresse = 'Stade des Essais 1 rue du Test';

  late final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (_, __) => NoTransitionPage(child: _accueil()),
      ),
      GoRoute(
        path: '/fiche',
        pageBuilder: (_, state) => pageFicheMatch(
          state,
          matchId: 'm',
          retourNet: () => parLeNavigateur,
          child: _fiche(),
        ),
      ),
    ],
  );

  Widget _accueil() => PorteeNuit(
        cote: depart,
        child: Scaffold(
          body: MorceauNuit(
            PieceNuit.corps,
            child: Stack(
              children: [
                _a(
                  const Rect.fromLTRB(0, 0, 390, 50),
                  const MorceauNuit(PieceNuit.entete, child: Text('Accueil')),
                ),
                _a(
                  _bulle,
                  MorceauNuit(PieceNuit.bulle, child: _Pelouse(pelouse)),
                ),
                _a(
                  const Rect.fromLTWH(24, 380, 21, 21),
                  const MorceauNuit(
                    PieceNuit.epingle,
                    child: Icon(Icons.place, size: 21),
                  ),
                ),
                _a(
                  Rect.fromLTWH(50, 380, adresseLarge, 60),
                  const Align(
                    alignment: Alignment.topLeft,
                    child: MorceauNuit(
                      PieceNuit.adresse,
                      child: Text(adresse, style: TextStyle(fontSize: 10)),
                    ),
                  ),
                ),
                _a(
                  const Rect.fromLTWH(24, 400, 160, 50),
                  MorceauNuit(
                    PieceNuit.reponse,
                    key: const Key('présent, accueil'),
                    child: TextButton(
                      onPressed: () => touchers++,
                      child: const Text('Présent'),
                    ),
                  ),
                ),
                _a(
                  const Rect.fromLTRB(10, 480, 380, 560),
                  const MorceauNuit(
                    PieceNuit.reste,
                    child: Text('Dernier match'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _fiche() => Builder(
        builder: (context) => Scaffold(
          backgroundColor: PorteeNuit.enRouteDe(context)
              ? Colors.transparent
              : NuitCouleurs.sol,
          body: ListView(
            children: [
              SizedBox(
                height: 1200,
                child: Stack(
                  children: [
                    _a(
                      const Rect.fromLTRB(0, 0, 390, 50),
                      const MorceauNuit(PieceNuit.entete, child: Text('Match')),
                    ),
                    _a(
                      _fenetre,
                      const MorceauNuit(
                        PieceNuit.fenetre,
                        couleur: Color(0xFF0B1F5E),
                        child: SizedBox.expand(),
                      ),
                    ),
                    _a(
                      const Rect.fromLTWH(24, 67, 300, 28),
                      const MotsNuit(
                        {0: 'Dimanche', 1: '12 mai'},
                        child: Text(
                          'Dimanche 12 mai 2027',
                          style: TextStyle(
                              fontSize: 12, height: 1, letterSpacing: 0),
                        ),
                      ),
                    ),
                    _a(
                      const Rect.fromLTWH(306, 67, 60, 28),
                      const MotsNuit(
                        {2: '15h00'},
                        child: Text(
                          '15h00',
                          style: TextStyle(
                              fontSize: 12, height: 1, letterSpacing: 0),
                        ),
                      ),
                    ),
                    _a(
                      const Rect.fromLTRB(24, 100, 366, 170),
                      const MorceauNuit(PieceNuit.equipes, child: Text('VS')),
                    ),
                    _a(
                      const Rect.fromLTWH(22, 184, 22, 22),
                      const MorceauNuit(
                        PieceNuit.epingle,
                        child: Icon(Icons.place, size: 22),
                      ),
                    ),
                    _a(
                      const Rect.fromLTWH(52, 184, 330, 30),
                      const Align(
                        alignment: Alignment.topLeft,
                        child: MorceauNuit(
                          PieceNuit.adresse,
                          child: Text(adresse, style: TextStyle(fontSize: 10)),
                        ),
                      ),
                    ),
                    _a(
                      const Rect.fromLTRB(10, 230, 380, 280),
                      const MorceauNuit(
                        PieceNuit.onglets,
                        child: Text('Info'),
                      ),
                    ),
                    _a(
                      const Rect.fromLTRB(10, 290, 380, 340),
                      const MorceauNuit(
                        PieceNuit.panneau,
                        child: Text('Rendez-vous'),
                      ),
                    ),
                    _a(
                      const Rect.fromLTRB(10, 350, 380, 400),
                      const MorceauNuit(
                        PieceNuit.panneau,
                        rang: 1,
                        child: Text('Météo'),
                      ),
                    ),
                    _a(
                      const Rect.fromLTWH(20, 520, 165, 50),
                      MorceauNuit(
                        PieceNuit.reponse,
                        key: const Key('présent, fiche'),
                        child: TextButton(
                          onPressed: () => touchers++,
                          child: const Text('Présent'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  /// [cachee] : l'onglet qui les porte est derrière un autre.
  Future<void> ouvreAccueil(
    WidgetTester t, {
    ValueNotifier<bool>? cachee,
  }) async {
    t.view
      ..physicalSize = const Size(390, 600)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        builder: (_, pages) => cachee == null
            ? pages!
            : ValueListenableBuilder(
                valueListenable: cachee,
                child: pages,
                builder: (_, non, pages) => Offstage(
                  offstage: non,
                  child: TickerMode(enabled: !non, child: pages!),
                ),
              ),
      ),
    );
  }

  /// Le doigt vient de toucher : la fiche est là, rien n'a encore bougé.
  Future<void> part(WidgetTester t) async {
    router.push('/fiche', extra: depart);
    await t.pump();
    await t.pump();
  }

  Future<void> revient(WidgetTester t) async {
    router.pop();
    await t.pump();
  }
}

/// [part] du trajet de 560 ms.
Future<void> _avance(WidgetTester t, double part) =>
    t.pump(Duration(milliseconds: (560 * part).round()));

Finder _piece(PieceNuit piece, [int rang = 0]) => find.byWidgetPredicate(
      (w) => w is MorceauNuit && w.piece == piece && w.rang == rang,
    );

AspectNuit _aspect(WidgetTester t, Finder f) =>
    t.renderObject<RenderMorceauNuit>(f).aspect;

/// La fiche est par-dessus : c'est le dernier trouvé.
AspectNuit _surFiche(WidgetTester t, PieceNuit piece, [int rang = 0]) =>
    _aspect(t, _piece(piece, rang).last);

AspectNuit _mot(WidgetTester t, int rang) => t
    .renderObjectList<RenderMotsNuit>(
      find.byWidgetPredicate((w) => w is MotsNuit && w.mots.containsKey(rang)),
    )
    .single
    .aspectDe(rang);

void main() {
  testWidgets('Présent descend de l’accueil jusque sous le pouce', (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    await e.part(t);
    final fiche = find.descendant(
      of: find.byKey(const Key('présent, fiche')),
      matching: find.byType(TextButton),
    );
    // De (104, 425), son milieu sur l'accueil, à (102.5, 545), entre 0 et .9.
    expect(t.getCenter(fiche), offsetMoreOrLessEquals(const Offset(104, 425)));
    expect(
      _aspect(t, find.byKey(const Key('présent, accueil'))).opacite,
      0,
      reason: 'un seul « Présent » à l’écran',
    );
    await _avance(t, .45);
    final g = _courbe.transform(.5);
    expect(
      t.getCenter(fiche),
      offsetMoreOrLessEquals(Offset(104 - 1.5 * g, 425 + 120 * g), epsilon: .5),
    );
    await t.pumpAndSettle();
    expect(t.getCenter(fiche), const Offset(102.5, 545));
    expect(find.text('Accueil'), findsNothing);
  });

  testWidgets('Le bord de la bulle remonte et entraîne les onglets et la suite',
      (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    await e.part(t);
    expect(_surFiche(t, PieceNuit.onglets).ecart, const Offset(0, 240));
    expect(_surFiche(t, PieceNuit.onglets).opacite, 0);
    expect(_surFiche(t, PieceNuit.panneau).ecart, const Offset(0, 252));
    expect(_surFiche(t, PieceNuit.panneau, 1).ecart, const Offset(0, 264));
    await _avance(t, .5);
    final reste = 1 - _courbe.transform(.5);
    expect(
      _surFiche(t, PieceNuit.onglets).ecart.dy,
      moreOrLessEquals(240 * reste, epsilon: .5),
    );
    expect(
      _surFiche(t, PieceNuit.onglets).opacite,
      moreOrLessEquals((.5 - .28) / .27, epsilon: .01),
    );
    expect(
      _surFiche(t, PieceNuit.panneau, 1).ecart.dy,
      moreOrLessEquals(264 * reste, epsilon: .5),
    );
    // Ce qui n'est que sur l'accueil est déjà effacé ; les équipes attendent
    // que la date soit passée.
    expect(_aspect(t, _piece(PieceNuit.reste)).opacite, 0);
    expect(_surFiche(t, PieceNuit.equipes).opacite, 0);
    await t.pumpAndSettle();
    for (final p in [PieceNuit.onglets, PieceNuit.panneau, PieceNuit.equipes]) {
      expect(_surFiche(t, p), AspectNuit.repos);
    }
  });

  testWidgets('Chaque mot de la date quitte l’herbe pour la fenêtre',
      (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    await e.part(t);
    // « Dimanche » : 8 lettres de 12, donc 96 de large à partir de 24.
    final ici = _mot(t, 0);
    expect(ici.opacite, 1);
    expect(ici.echelle, moreOrLessEquals(3));
    expect(ici.ecart.dx, moreOrLessEquals(10 + 185 - (24 + 48), epsilon: .01));
    expect(
      ici.ecart.dy,
      moreOrLessEquals(60 + 150 + .036 * 36 - (67 + 6), epsilon: .01),
    );
    // La date peinte s'efface une fois que les mots sont par-dessus.
    expect(e.pelouse.last, 'figée sans la date');
    await _avance(t, .62);
    // De côté d'abord, puis elle monte : le jour avant la date, avant l'heure.
    for (final rang in [0, 1, 2]) {
      expect(_mot(t, rang).ecart.dx, moreOrLessEquals(0, epsilon: .5));
    }
    expect(_mot(t, 0).ecart.dy, lessThan(_mot(t, 1).ecart.dy));
    expect(_mot(t, 1).ecart.dy, lessThan(_mot(t, 2).ecart.dy));
    await t.pumpAndSettle();
    expect(_mot(t, 0), AspectNuit.repos);
  });

  testWidgets('Un autre mot dans l’herbe n’y vole pas, la date peinte reste',
      (t) async {
    final e = _Essai(jour: 'Demain');
    await e.ouvreAccueil(t);
    await e.part(t);
    expect(_mot(t, 0).opacite, 0);
    expect(_mot(t, 0).ecart, Offset.zero);
    expect(_mot(t, 1).opacite, 1, reason: 'elle est aussi écrite dans l’herbe');
    await _avance(t, .53);
    expect(_mot(t, 0).opacite, moreOrLessEquals(.5, epsilon: .01));
    // Les équipes n'ont pas à attendre la date : .18 plus tôt.
    expect(
      _surFiche(t, PieceNuit.equipes).opacite,
      moreOrLessEquals((.53 - .38) / .36, epsilon: .01),
    );
    expect(e.pelouse, isNot(contains('figée sans la date')));
    await t.pumpAndSettle();
  });

  testWidgets('L’adresse glisse si elle est coupée pareil, sinon elle s’efface',
      (t) async {
    for (final large in [330.0, 160.0]) {
      final e = _Essai(adresseLarge: large);
      await e.ouvreAccueil(t);
      await e.part(t);
      final accueil = _aspect(t, _piece(PieceNuit.adresse).first);
      final fiche = _surFiche(t, PieceNuit.adresse);
      final epingle = _surFiche(t, PieceNuit.epingle);
      if (large == 330) {
        expect(accueil.opacite, 0);
        expect(fiche.opacite, 1);
        expect(fiche.ecart, const Offset(50 - 52, 380 - 184));
        // L'épingle change de taille en route, de 21 à 22.
        expect(epingle.echelle, moreOrLessEquals(21 / 22));
        expect(epingle.ecart, const Offset(34.5 - 33, 390.5 - 195));
      } else {
        expect(accueil.opacite, 1);
        expect(fiche.opacite, 0);
        expect(epingle.opacite, 0);
        expect(fiche.ecart, const Offset(0, 240), reason: 'avec le bord');
      }
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Au retour, tout refait le chemin et la pelouse repart',
      (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    await e.part(t);
    await t.pumpAndSettle();
    await e.revient(t);
    expect(find.text('Accueil'), findsOneWidget);
    expect(_surFiche(t, PieceNuit.onglets), const AspectNuit());
    await _avance(t, .5);
    // Le retour a ses propres heures : les onglets sont partis à .36.
    expect(_surFiche(t, PieceNuit.onglets).opacite, 0);
    expect(_aspect(t, _piece(PieceNuit.reste)).opacite, 0);
    expect(
      _surFiche(t, PieceNuit.onglets).ecart.dy,
      moreOrLessEquals(240 * _courbe.transform(.5), epsilon: .5),
    );
    await _avance(t, .33);
    expect(
      _aspect(t, _piece(PieceNuit.reste)).opacite,
      moreOrLessEquals((.83 - .66) / .34, epsilon: .01),
    );
    await t.pumpAndSettle();
    expect(find.text('Match'), findsNothing);
    expect(
      _aspect(t, find.byKey(const Key('présent, accueil'))),
      AspectNuit.repos,
    );
    expect(e.pelouse.last, 'libre');
  });

  testWidgets('La pelouse n’est montée qu’une fois, même après trois matchs',
      (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    for (var i = 0; i < 3; i++) {
      await e.part(t);
      await t.pumpAndSettle();
      expect(find.text('Match'), findsOneWidget);
      await e.revient(t);
      await t.pumpAndSettle();
    }
    expect(e.pelouse.where((m) => m.contains('montée')), ['montée']);
  });

  testWidgets('Rien ne se touche pendant le passage', (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    await e.part(t);
    await _avance(t, .3);
    await t.tapAt(const Offset(104, 425));
    await t.tapAt(const Offset(102.5, 545));
    await t.pump();
    expect(e.touchers, 0);
    await t.pumpAndSettle();
    await t.tapAt(const Offset(102.5, 545));
    expect(e.touchers, 1);
  });

  testWidgets('Une fiche qu’on a fait défiler s’efface simplement', (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    await e.part(t);
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, -120));
    await t.pumpAndSettle();
    await e.revient(t);
    await t.pump(const Duration(milliseconds: 120));
    // L'accueil est déjà en place dessous, date peinte comprise.
    expect(_aspect(t, _piece(PieceNuit.reste)), AspectNuit.repos);
    expect(e.pelouse.last, 'figée');
    final page = t.renderObject<RenderPapierNuit>(find.byType(PapierNuit));
    final v = Curves.easeIn.transform(.5);
    expect(page.efface.opacite, moreOrLessEquals(1 - v, epsilon: .01));
    expect(page.efface.ecart.dy, moreOrLessEquals(26 * v, epsilon: .3));
    await t.pump(const Duration(milliseconds: 130));
    await t.pump();
    expect(find.text('Match'), findsNothing);
    expect(e.pelouse.last, 'libre');
  });

  testWidgets('iPhone : le geste de retour a déjà tout montré, rien ne rejoue',
      (t) async {
    final e = _Essai(parLeNavigateur: true);
    await e.ouvreAccueil(t);
    await e.part(t);
    await t.pumpAndSettle();
    await e.revient(t);
    await t.pump();
    expect(find.text('Match'), findsNothing);
    expect(e.pelouse.last, 'libre');
    // Par la flèche ou le menu, le passage se joue.
    e.parLeNavigateur = false;
    await e.part(t);
    await t.pumpAndSettle();
    await e.revient(t);
    await _avance(t, .5);
    expect(find.text('Match'), findsOneWidget);
    await t.pumpAndSettle();
  });

  testWidgets('L’accueil montre un autre match : la fiche s’efface', (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    await e.part(t);
    await t.pumpAndSettle();
    e.depart.matchId = 'autre';
    await e.revient(t);
    await _avance(t, .2);
    expect(_surFiche(t, PieceNuit.onglets), AspectNuit.repos);
    await t.pumpAndSettle();
  });

  testWidgets('Refermée derrière un autre onglet, elle ne rejoue rien',
      (t) async {
    final e = _Essai();
    final cachee = ValueNotifier(false);
    addTearDown(cachee.dispose);
    await e.ouvreAccueil(t, cachee: cachee);
    await e.part(t);
    await t.pumpAndSettle();
    cachee.value = true;
    await t.pump();
    // L'accueil revient au moment même où son onglet se rouvre.
    e.router.go('/');
    cachee.value = false;
    await t.pump();
    await t.pump();
    expect(find.text('Match'), findsNothing);
    expect(e.pelouse.last, 'libre');
  });

  testWidgets('Ouverte d’ailleurs, la fiche arrive comme toutes les pages',
      (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    e.router.push('/fiche');
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(_piece(PieceNuit.onglets), findsOneWidget);
    expect(find.byType(PapierNuit), findsNothing);
    await t.pumpAndSettle();
    expect(e.pelouse, ['montée']);
    await e.revient(t);
    await t.pumpAndSettle();
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('Le papier du match recouvre l’herbe jusqu’au bord', (t) async {
    final e = _Essai();
    await e.ouvreAccueil(t);
    await e.part(t);
    await _avance(t, .5);
    final bord = 220 + 240 * (1 - _courbe.transform(.5));
    final page = t.renderObject<RenderPapierNuit>(find.byType(PapierNuit));
    bool pres(Rect a, Rect b) =>
        (a.topLeft - b.topLeft).distance < .5 &&
        (a.bottomRight - b.bottomRight).distance < .5;
    // Sous le bord, un rideau de la couleur du fond, jusqu'au bas de la bulle ;
    // au-dessus, le papier, de la bulle à ce bord.
    expect(
      page,
      paints
        ..something(
          (methode, valeurs) =>
              methode == #clipRect &&
              pres(
                valeurs[0] as Rect,
                Rect.fromLTRB(10, bord - 26, 380, 460),
              ),
        )
        ..path(color: NuitCouleurs.sol)
        ..something(
          (methode, valeurs) =>
              methode == #clipRRect &&
              pres(
                (valeurs[0] as RRect).outerRect,
                Rect.fromLTRB(10, 60, 380, bord),
              ) &&
              (valeurs[0] as RRect).blRadiusX == 26,
        ),
    );
    await t.pumpAndSettle();
    expect(page, isNot(paints..path(color: NuitCouleurs.sol)));
  });
}
