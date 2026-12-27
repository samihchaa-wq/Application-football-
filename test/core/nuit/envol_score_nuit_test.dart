import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

/// Une saisie et un match terminé réduits à leurs morceaux, à des places
/// rondes. La saisie a défilé de 150 ; sa fenêtre fait 170 de haut, celle du
/// match terminé 250 : 80 de plus, pour le vote.
const _defile = 150.0;
const _plus = 80.0;
const _course = Cubic(.45, .05, .15, 1);

const _titre = Color(0xFF333333);
const _fenetre = Color(0xFF0B1F5E);
const _onglets = Color(0xFF00AA00);
const _bloc0 = Color(0xFFAA00AA);
const _bloc1 = Color(0xFF00AAAA);
const _jeu = Color(0xFF225522);
const _barre = Color(0xFFAA0000);
const _neuf = Color(0xFFAAAA00);
const _sol = Color(0xFF000000);

Widget _bande(double h, Color c, [Key? cle]) => SizedBox(
      key: cle,
      height: h,
      width: double.infinity,
      child: ColoredBox(color: c),
    );

class _Essai {
  final question = QuestionNuit();
  final pret = ValueNotifier(false);
  final _navigateur = GlobalKey<NavigatorState>();
  final _photo = GlobalKey();
  final _saisie = GlobalKey();
  var touchers = 0;
  var fermetures = 0;

  /// La fenêtre n'a pas encore son score.
  var sansScore = false;
  EnvolNuit? envol;

  Widget _page({
    required List<Widget> enfants,
    Widget? bas,
    ScrollController? defilement,
  }) =>
      TraceNuit(
        PieceNuit.page,
        child: Material(
          color: _sol,
          child: Column(
            children: [
              _bande(50, _titre),
              Expanded(
                child: RestesNuit(
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          controller: defilement,
                          padding: EdgeInsets.zero,
                          children: enfants,
                        ),
                      ),
                      if (bas != null) TraceNuit(PieceNuit.barre, child: bas),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _saisir() => _page(
        defilement: ScrollController(initialScrollOffset: _defile),
        bas: _bande(80, _barre),
        enfants: [
          TraceNuit(PieceNuit.fenetre, child: _bande(170, _fenetre)),
          const SizedBox(height: 10),
          TraceNuit(PieceNuit.onglets, child: _bande(50, _onglets)),
          const SizedBox(height: 10),
          Column(
            key: _saisie,
            children: [
              TraceNuit(PieceNuit.bloc, child: _bande(150, _bloc0)),
              const SizedBox(height: 10),
              TraceNuit(PieceNuit.bloc, child: _bande(90, _bloc1)),
              const SizedBox(height: 10),
              TraceNuit(PieceNuit.jeu, child: _bande(400, _jeu)),
            ],
          ),
        ],
      );

  static TextStyle _style(double taille, Color couleur) => TextStyle(
        fontSize: taille,
        height: 1,
        letterSpacing: 0,
        color: couleur,
      );

  static List<Widget> _score(double grand, double petit, Color couleur) => [
        for (final (i, s) in ['3', '–', '1'].indexed)
          MorceauNuit(
            PieceNuit.score,
            rang: i,
            child: Text(s, style: _style(i == 1 ? petit : grand, couleur)),
          ),
      ];

  Widget _finie() => _page(
        enfants: [
          MorceauNuit(
            PieceNuit.fenetre,
            child: SizedBox(
              key: const Key('fenêtre'),
              height: 170 + _plus,
              child: ColoredBox(
                color: _fenetre,
                child: Column(
                  children: [
                    SizedBox(
                      height: 130,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 7,
                        children: sansScore
                            ? const []
                            : _score(44, 24, NuitCouleurs.gagne),
                      ),
                    ),
                    MorceauNuit(PieceNuit.vote, child: _bande(80, Colors.red)),
                    MorceauNuit(
                      PieceNuit.pied,
                      child: _bande(40, Colors.black, const Key('pied')),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          MorceauNuit(
            PieceNuit.jeu,
            child: GestureDetector(
              onTap: () => touchers++,
              child: _bande(400, _jeu, const Key('jeu')),
            ),
          ),
          const SizedBox(height: 10),
          MorceauNuit(
            PieceNuit.bloc,
            child: _bande(100, _neuf, const Key('bloc')),
          ),
        ],
      );

  /// La saisie, sa question ouverte par-dessus.
  Future<void> questionne(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: _photo,
        child: MaterialApp(
          navigatorKey: _navigateur,
          home: const SizedBox(),
          onGenerateRoute: (_) => null,
        ),
      ),
    );
    _navigateur.currentState!.push(_sansPassage((_) => _saisir()));
    await t.pumpAndSettle();
    showDialog<void>(
      context: _navigateur.currentContext!,
      // Sans voile, pour lire les vraies couleurs de la page.
      barrierColor: Colors.transparent,
      builder: (_) => PorteeNuit(
        cote: question,
        child: Center(
          child: ColoredBox(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: _score(24, 24, NuitCouleurs.encre),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    question.ferme = () {
      fermetures++;
      _navigateur.currentState?.pop();
    };
  }

  static Route<void> _sansPassage(WidgetBuilder page) => PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, _, __) => page(context),
      );

  /// Validé : la page du match terminé remplace la saisie, sous la question.
  Future<void> valide(WidgetTester t) async {
    envol = EnvolNuit.depuis(_saisie.currentContext!, question);
    montre(envol);
    await t.pump();
  }

  void montre(EnvolNuit? envol) {
    final navigateur = _navigateur.currentState!;
    final dessous = ModalRoute.of(_saisie.currentContext!)!;
    navigateur.replace(
      oldRoute: dessous,
      newRoute: _sansPassage(
        (_) => ValueListenableBuilder(
          valueListenable: pret,
          builder: (_, pret, child) =>
              SceneEnvol(envol: envol, pret: pret, child: child!),
          child: _finie(),
        ),
      ),
    );
  }

  /// Tout est arrivé : la question se ferme, puis la page change.
  Future<void> decolle(WidgetTester t) async {
    pret.value = true;
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
  }

  late ByteData _pixels;
  Future<void> regarde(WidgetTester t) async {
    final b = t.renderObject<RenderRepaintBoundary>(
        find.byKey(_photo, skipOffstage: false));
    await t.runAsync(() async {
      final image = await b.toImage();
      _pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      image.dispose();
    });
  }

  /// Ce que montre l'écran à cet endroit.
  Color couleur(double x, double y) {
    final i = (y.floor() * 390 + x.floor()) * 4;
    return Color.fromARGB(
      255,
      _pixels.getUint8(i),
      _pixels.getUint8(i + 1),
      _pixels.getUint8(i + 2),
    );
  }

  RenderSignesNuit signes(WidgetTester t) =>
      t.renderObject<RenderSignesNuit>(find.byType(SignesNuit));
}

RenderMorceauNuit _morceau(WidgetTester t, PieceNuit piece) => t
    .renderObjectList<RenderMorceauNuit>(find.byWidgetPredicate(
      (w) => w is MorceauNuit && w.piece == piece,
    ))
    .first;

void main() {
  testWidgets('en attendant la suite, la saisie reste à l’écran', (t) async {
    final e = _Essai();
    await e.questionne(t);
    await e.regarde(t);
    final avant = {
      for (final (x, y) in const [
        (20.0, 60.0),
        (20.0, 105.0),
        (20.0, 200.0),
        (20.0, 340.0),
        (20.0, 600.0),
        (20.0, 800.0)
      ])
        (x, y): e.couleur(x, y),
    };
    expect(avant.values.toSet(), hasLength(6), reason: 'six morceaux');

    await e.valide(t);
    expect(e.envol, isNotNull);
    expect(e._saisie.currentContext, isNull, reason: 'la saisie est fermée');
    await e.regarde(t);
    for (final MapEntry(key: (x, y), value: c) in avant.entries) {
      expect(e.couleur(x, y), c, reason: '$x, $y');
    }
    expect(find.byKey(const Key('fenêtre')), findsOneWidget);
    expect(e.fermetures, 0, reason: 'la question attend');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('la question se ferme, son score reste, puis la page change',
      (t) async {
    final e = _Essai();
    await e.questionne(t);
    final depart = [
      for (var i = 0; i < 3; i++) e.question.place(PieceNuit.score, i)!.center,
    ];
    await e.valide(t);
    e.pret.value = true;
    await t.pump();
    await t.pump();
    expect(e.fermetures, 1);
    await t.pump(const Duration(milliseconds: 110));

    // La saisie est encore là, et le score opaque au-dessus de la question.
    final signes = e.signes(t).signes;
    for (final (i, s) in signes.indexed) {
      expect(s.milieu, offsetMoreOrLessEquals(depart[i], epsilon: .01));
      expect(s.echelle, moreOrLessEquals(i == 1 ? 1 : 24 / 44, epsilon: 1e-6));
      expect(s.couleur, NuitCouleurs.encre);
    }
    await e.regarde(t);
    expect(e.couleur(depart[0].dx, depart[0].dy), NuitCouleurs.encre);
    expect(e.couleur(20, 800).r, greaterThan(.4), reason: 'la barre');
    await t.pump(const Duration(milliseconds: 10));
    expect(e.envol!.avance.status, AnimationStatus.forward);
    await t.pumpAndSettle();
  });

  testWidgets('le score vole jusqu’à la fenêtre, et y prend sa couleur',
      (t) async {
    final e = _Essai();
    await e.questionne(t);
    final de = e.question.place(PieceNuit.score)!.center;
    await e.valide(t);
    await e.decolle(t);
    final vers = e.envol!.auRepos(PieceNuit.score)!.center;
    expect(vers.dy, 50 + 65, reason: 'la place finale, pas celle du moment');

    for (final ms in [0, 200, 380, 600, 740]) {
      final p = _course.transform(ms / 760);
      final s = e.signes(t).signes.first;
      expect(
        s.milieu,
        offsetMoreOrLessEquals(Offset.lerp(de, vers, p)!, epsilon: .1),
        reason: '$ms',
      );
      expect(
        s.echelle,
        moreOrLessEquals(24 / 44 + (1 - 24 / 44) * p, epsilon: .01),
      );
      expect(
        s.couleur,
        isSameColorAs(
          Color.lerp(
            NuitCouleurs.encre,
            NuitCouleurs.gagne,
            ((p - .6) / .4).clamp(0, 1),
          )!,
          threshold: .02,
        ),
      );
      expect(_morceau(t, PieceNuit.score).aspect, AspectNuit.absent);
      await t.pump(Duration(
          milliseconds: switch (ms) {
        0 => 200,
        200 => 180,
        380 => 220,
        600 => 140,
        _ => 20,
      }));
    }
    // Arrivé : le vrai score est là, les copies ne se voient plus.
    expect(_morceau(t, PieceNuit.score).aspect, AspectNuit.repos);
    expect(e.signes(t).signes, isEmpty);
    await t.pumpAndSettle();
    expect(find.byType(SignesNuit), findsNothing);
  });

  testWidgets('chaque bloc va de son ancienne place à la nouvelle', (t) async {
    final e = _Essai();
    await e.questionne(t);
    await e.valide(t);
    await e.decolle(t);
    double y(String cle) => t.getTopLeft(find.byKey(Key(cle))).dy;
    for (final ms in [0, 100, 300, 600]) {
      final reste = 1 - _course.transform(ms / 760);
      expect(y('fenêtre'), moreOrLessEquals(50 - _defile * reste, epsilon: .1),
          reason: '$ms');
      expect(
        y('pied'),
        moreOrLessEquals(y('fenêtre') + 210 - _plus * reste, epsilon: .1),
      );
      expect(y('jeu'), moreOrLessEquals(310 + 90 * reste, epsilon: .1));
      final v = NuitMouvement.doux.transform((ms / 420).clamp(0, 1));
      expect(y('bloc'), moreOrLessEquals(720 - 14 * (1 - v), epsilon: .1));
      expect(
        _morceau(t, PieceNuit.bloc).aspect.opacite,
        moreOrLessEquals(v, epsilon: .01),
      );
      expect(_morceau(t, PieceNuit.vote).aspect.opacite, 0);
      await t.pump(Duration(
          milliseconds: switch (ms) {
        0 => 100,
        100 => 200,
        300 => 300,
        _ => 250,
      }));
    }
    // 850 : le score est posé, le bouton du vote arrive.
    expect(y('fenêtre'), 50);
    expect(y('jeu'), 310);
    final vote = _morceau(t, PieceNuit.vote).aspect;
    final v = const Cubic(.2, .7, .2, 1).transform((850 / 1050 - .62) / .38);
    expect(vote.opacite, moreOrLessEquals(v, epsilon: .01));
    expect(vote.echelle, moreOrLessEquals(.94 + .06 * v, epsilon: .001));
    await t.pumpAndSettle();
    for (final p in [PieceNuit.vote, PieceNuit.fenetre, PieceNuit.jeu]) {
      expect(_morceau(t, p).aspect, AspectNuit.repos);
    }
  });

  testWidgets('la fenêtre garde d’abord son ancienne hauteur', (t) async {
    final e = _Essai();
    await e.questionne(t);
    await e.valide(t);
    await e.decolle(t);
    // Son bas est à 70 : dessous, ce sont encore les onglets.
    await e.regarde(t);
    expect(e.couleur(20, 60), isNot(_onglets));
    expect(e.couleur(20, 105), _onglets);
    await t.pumpAndSettle();
    await e.regarde(t);
    expect(e.couleur(20, 105), _fenetre);
  });

  testWidgets('ce qui n’est plus dans la page s’efface à son ancienne place',
      (t) async {
    final e = _Essai();
    await e.questionne(t);
    await e.valide(t);
    await e.decolle(t);
    await e.regarde(t);
    expect(e.couleur(20, 105), _onglets);
    expect(e.couleur(20, 200), _bloc0);
    expect(e.couleur(20, 340), _bloc1);
    expect(e.couleur(20, 800), _barre);
    // La barre descend, les blocs rapetissent un peu en s'effaçant.
    await t.pump(const Duration(milliseconds: 130));
    await e.regarde(t);
    final v = Curves.easeIn.transform(130 / 260);
    expect(
      e.couleur(200, 340),
      isSameColorAs(Color.lerp(_bloc1, _sol, v)!, threshold: .03),
    );
    final gauche = 195 * .04 * v;
    expect(e.couleur(gauche - 1.5, 340), _sol);
    expect(e.couleur(gauche + 1.5, 340), isNot(_sol));
    final descente = 80 * Curves.easeIn.transform(130 / 170);
    expect(e.couleur(20, 764 + descente - 4), isNot(_barre));
    expect(e.couleur(20, 764 + descente + 4), _barre);
    await t.pump(const Duration(milliseconds: 140));
    await e.regarde(t);
    expect(e.couleur(20, 800), isNot(_barre));
    expect(e.couleur(20, 340), _sol, reason: 'le jeu n’y est pas encore');
    await t.pumpAndSettle();
  });

  testWidgets('rien ne se touche pendant le vol', (t) async {
    final e = _Essai();
    await e.questionne(t);
    await e.valide(t);
    await e.decolle(t);
    await t.pump(const Duration(milliseconds: 300));
    await t.tapAt(const Offset(200, 600));
    expect(e.touchers, 0);
    await t.pump(const Duration(milliseconds: 470));
    await t.tapAt(const Offset(200, 600));
    expect(e.touchers, 1);
    await t.pumpAndSettle();
  });

  testWidgets('trop long, et sans score : la page s’ouvre simplement',
      (t) async {
    // Le score n'est pas arrivé dans la fenêtre : rien vers quoi voler.
    final e = _Essai()..sansScore = true;
    await e.questionne(t);
    await e.valide(t);
    await t.pump(const Duration(milliseconds: 2400));
    expect(e.fermetures, 0);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(e.fermetures, 1);
    expect(find.byType(SignesNuit), findsNothing);
    await t.pumpAndSettle();
    await e.regarde(t);
    expect(e.couleur(20, 105), _fenetre);
    expect(t.getTopLeft(find.byKey(const Key('fenêtre'))).dy, 50);
  });

  testWidgets('trop long, mais le score est là : il vole quand même',
      (t) async {
    final e = _Essai();
    await e.questionne(t);
    await e.valide(t);
    await t.pump(const Duration(milliseconds: 2510));
    await t.pump();
    expect(e.fermetures, 1);
    expect(find.byType(SignesNuit), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.byType(SignesNuit), findsNothing);
  });

  testWidgets('la page fermée avant l’arrivée : la question se ferme aussi',
      (t) async {
    final e = _Essai();
    await e.questionne(t);
    await e.valide(t);
    final navigateur = e._navigateur.currentState!;
    navigateur.replace(
      oldRoute: ModalRoute.of(t.element(find.byKey(const Key('fenêtre'))))!,
      newRoute: _Essai._sansPassage((_) => const Text('Ailleurs')),
    );
    await t.pumpAndSettle();
    expect(e.fermetures, 1);
    expect(find.text('3'), findsNothing);
    expect(find.text('Ailleurs'), findsOneWidget);
  });

  testWidgets('un vol ne se rejoue pas', (t) async {
    final e = _Essai();
    await e.questionne(t);
    await e.valide(t);
    await e.decolle(t);
    await t.pumpAndSettle();
    await t.pumpWidget(
      MaterialApp(
        home: SceneEnvol(envol: e.envol, pret: true, child: e._finie()),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byType(SignesNuit), findsNothing);
    expect(t.getTopLeft(find.byKey(const Key('jeu'))).dy, 310);
    await t.pumpAndSettle();
  });

  testWidgets('une page qui n’est pas à l’écran ne prête rien', (t) async {
    final ici = GlobalKey();
    await t.pumpWidget(MaterialApp(home: SizedBox(key: ici)));
    expect(EnvolNuit.depuis(ici.currentContext!, QuestionNuit()), isNull);
  });
}
