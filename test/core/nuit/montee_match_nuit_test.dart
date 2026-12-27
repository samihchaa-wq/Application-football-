import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

/// L'accueil et la fiche du dernier match, réduits à leurs morceaux, à des
/// places rondes : la bulle est à 440, la fenêtre à 60. Elle monte de 380.
const _bulle = Rect.fromLTRB(10, 440, 380, 540);
const _fenetre = Rect.fromLTRB(10, 60, 380, 260);
const _monte = 380.0;
const _courbe = Cubic(.5, 0, .1, 1);

const _vert = Color(0xFF00AA00);
const _jaune = Color(0xFFAAAA00);
const _violet = Color(0xFFAA00AA);
const _fond = Color(0xFF0B1F5E);
const _bandeau = Color(0xFF2244CC);
const _pied = Color(0xFF101010);
const _rouge = Color(0xFFAA0000);

Widget _a(Rect r, Widget child) => Positioned.fromRect(rect: r, child: child);

Widget _plein(Color c) => SizedBox.expand(child: ColoredBox(color: c));

Text _mot(String mot, [double taille = 12]) => Text(
      mot,
      style: TextStyle(fontSize: taille, height: 1, letterSpacing: 0),
    );

class _Essai {
  _Essai({this.avecScore = true}) {
    depart
      ..matchId = 'prochain'
      ..dernierId = 'm'
      ..fige = ({required oui, required sansDate}) => pelouse.add(
            !oui
                ? 'libre'
                : sansDate
                    ? 'figée sans la date'
                    : 'figée',
          );
  }

  /// Sinon, le compte rendu n'est pas encore fait.
  final bool avecScore;
  final depart = DepartNuit();
  final pelouse = <String>[];
  final _photo = GlobalKey();

  late final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (_, __) => NoTransitionPage(child: _accueil()),
      ),
      GoRoute(
        path: '/fiche',
        pageBuilder: (_, state) =>
            pageFicheMatch(state, matchId: 'm', child: _fiche()),
      ),
    ],
  );

  Widget _accueil() => PorteeNuit(
        cote: depart,
        child: Material(
          color: NuitCouleurs.sol,
          child: MorceauNuit(
            PieceNuit.corps,
            child: Stack(
              children: [
                _a(
                  const Rect.fromLTRB(0, 0, 390, 50),
                  MorceauNuit(PieceNuit.entete, child: _mot('Accueil')),
                ),
                _a(
                  const Rect.fromLTRB(10, 60, 380, 360),
                  MorceauNuit(
                    PieceNuit.bulle,
                    child: Stack(
                      children: [
                        _plein(_vert),
                        MorceauNuit(
                          PieceNuit.reste,
                          child: _mot('Prochain match'),
                        ),
                      ],
                    ),
                  ),
                ),
                _a(
                  const Rect.fromLTRB(10, 370, 380, 400),
                  MorceauNuit(PieceNuit.avis, child: _plein(_jaune)),
                ),
                _a(
                  _bulle,
                  MorceauNuit(
                    PieceNuit.dernier,
                    child: ClipRRect(
                      key: const Key('bulle'),
                      borderRadius:
                          BorderRadius.circular(NuitMesures.rayonBulle),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          _plein(_violet),
                          Positioned(
                            top: 46,
                            child: MorceauNuit(
                              PieceNuit.score,
                              child: _mot(avecScore ? '3 – 1' : '– –', 24),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _fiche() => Builder(
        builder: (context) => Material(
          color: PorteeNuit.enRouteDe(context)
              ? Colors.transparent
              : NuitCouleurs.sol,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 50,
                child: MorceauNuit(PieceNuit.entete, child: _mot('Match')),
              ),
              Expanded(
                child: MorceauNuit(
                  PieceNuit.corps,
                  child: ListView(
                    padding: const EdgeInsets.all(10),
                    children: [
                      SizedBox(height: 200, child: _laFenetre()),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 700,
                        child: MorceauNuit(
                          PieceNuit.bloc,
                          child: _plein(_rouge),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _laFenetre() => MorceauNuit(
        PieceNuit.fenetre,
        couleur: _fond,
        child: Column(
          key: const Key('fenêtre'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 60,
              child: MorceauNuit(
                PieceNuit.bandeau,
                couleur: _bandeau,
                child: Padding(
                  padding: const EdgeInsets.only(left: 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MotsNuit(
                        const {0: 'Dimanche', 1: '12 mai'},
                        child: _mot('Dimanche 12 mai 2027'),
                      ),
                      MorceauNuit(PieceNuit.type, child: _mot('Amical')),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 60,
              child: MorceauNuit(
                PieceNuit.equipes,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 7,
                  children: [
                    MorceauNuit(PieceNuit.equipe, child: _mot('Nous')),
                    if (avecScore)
                      for (final (i, s) in ['3', '–', '1'].indexed)
                        MorceauNuit(
                          PieceNuit.score,
                          rang: i,
                          child: _mot(s, i == 1 ? 24 : 44),
                        )
                    else
                      MorceauNuit(
                        PieceNuit.equipe,
                        rang: 2,
                        child: _mot('VS'),
                      ),
                    MorceauNuit(PieceNuit.equipe, rang: 1, child: _mot('Eux!')),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 30,
              child: MorceauNuit(PieceNuit.vote, child: _mot('Voter')),
            ),
            SizedBox(
              height: 50,
              child: MorceauNuit(
                PieceNuit.pied,
                couleur: _pied,
                child: Row(
                  children: [
                    const MorceauNuit(
                      PieceNuit.epingle,
                      child: Icon(Icons.place, size: 22),
                    ),
                    MorceauNuit(PieceNuit.adresse, child: _mot('Stade')),
                    const MorceauNuit(
                      PieceNuit.fleche,
                      child: Icon(Icons.chevron_right, size: 22),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  /// Le doigt vient de toucher la bulle du dernier match.
  Future<void> ouvre(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(390, 600)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: _photo,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await touche(t);
  }

  Future<void> touche(WidgetTester t) async {
    router.push('/fiche', extra: depart);
    await t.pump();
    await t.pump();
  }

  Future<void> revient(WidgetTester t) async {
    router.pop();
    await t.pump();
  }

  late ByteData _pixels;
  Future<void> regarde(WidgetTester t) async {
    final b = t.renderObject<RenderRepaintBoundary>(find.byKey(_photo));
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
}

/// [part] du trajet de 620 ms.
Future<void> _avance(WidgetTester t, double part) =>
    t.pump(Duration(microseconds: (620000 * part).round()));

Finder _piece(PieceNuit piece, [int rang = 0]) => find.byWidgetPredicate(
      (w) => w is MorceauNuit && w.piece == piece && w.rang == rang,
    );

/// Où l'on voit la fenêtre, et la bulle de l'accueil.
Rect _ici(WidgetTester t) => t.getRect(find.byKey(const Key('fenêtre')));
Rect _laBulle(WidgetTester t) => t.getRect(find.byKey(const Key('bulle')));

/// À quel point on voit ce morceau. La fiche est par-dessus : c'est le dernier
/// trouvé.
double _vu(WidgetTester t, PieceNuit piece, [int rang = 0]) =>
    t.renderObject<RenderMorceauNuit>(_piece(piece, rang).last).aspect.opacite;

double _vuAccueil(WidgetTester t, PieceNuit piece) =>
    t.renderObject<RenderMorceauNuit>(_piece(piece).first).aspect.opacite;

Matcher _environ(double v) => moreOrLessEquals(v, epsilon: .01);

/// [dessus], posé sur [dessous] avec cette opacité.
Matcher _melange(Color dessous, Color dessus, double opacite) {
  final attendu = Color.lerp(dessous, dessus, opacite)!;
  return isA<Color>()
      .having((c) => c.r, 'rouge', moreOrLessEquals(attendu.r, epsilon: .02))
      .having((c) => c.g, 'vert', moreOrLessEquals(attendu.g, epsilon: .02))
      .having((c) => c.b, 'bleu', moreOrLessEquals(attendu.b, epsilon: .02));
}

void main() {
  testWidgets('La fenêtre part de la bulle et monte à sa place, en 620 ms',
      (t) async {
    final e = _Essai();
    await e.ouvre(t);
    expect(_ici(t), _bulle.topLeft & _fenetre.size);
    await _avance(t, .5);
    expect(
      _ici(t).top,
      moreOrLessEquals(60 + _monte * (1 - _courbe.transform(.5)), epsilon: .5),
    );
    // Toute la suite de la page monte avec elle.
    expect(t.getRect(_piece(PieceNuit.bloc)).top - _ici(t).bottom, 10);
    await _avance(t, .49);
    expect(_vu(t, PieceNuit.entete), 1);
    expect(find.text('Accueil'), findsOneWidget);
    await _avance(t, .02);
    await t.pump();
    expect(_ici(t), _fenetre);
    expect(find.text('Accueil'), findsNothing);
  });

  testWidgets('L’accueil s’efface autour de la bulle', (t) async {
    final e = _Essai();
    await e.ouvre(t);
    await _avance(t, .2);
    expect(_vuAccueil(t, PieceNuit.entete), _environ(1 - .2 / .4));
    expect(_vuAccueil(t, PieceNuit.bulle), _environ(1 - .2 / .5));
    expect(_vuAccueil(t, PieceNuit.avis), _environ(1 - .2 / .3));
    // Ce que dit la bulle verte s'efface avec elle, pas deux fois.
    expect(_vuAccueil(t, PieceNuit.reste), 1);
    await _avance(t, .3);
    expect(_vuAccueil(t, PieceNuit.bulle), 0);
  });

  testWidgets('La bulle monte avec la fenêtre, qui la recouvre peu à peu',
      (t) async {
    final e = _Essai();
    await e.ouvre(t);
    await e.regarde(t);
    expect(e.couleur(30, 480), _violet, reason: 'la bulle, intacte');
    // Plus haute que la bulle, la fenêtre la dépasse déjà.
    expect(e.couleur(30, 570), _fond);

    await _avance(t, .225);
    final haut = _ici(t).top;
    expect(
      _laBulle(t).top,
      moreOrLessEquals(haut, epsilon: .01),
    );
    await e.regarde(t);
    expect(e.couleur(30, haut + 70), _melange(_violet, _fond, .5));
    expect(e.couleur(30, haut + 130), _fond);

    // Le bandeau et le pied arrivent avec ce qu'ils disent.
    await _avance(t, .25);
    final milieu = _ici(t).top;
    await e.regarde(t);
    expect(e.couleur(370, milieu + 30), _melange(_fond, _bandeau, .5));
    expect(e.couleur(370, milieu + 180), _melange(_fond, _pied, .5));
    expect(e.couleur(370, milieu + 100), _fond);
  });

  testWidgets('Les coins de la fenêtre sont ronds en route aussi', (t) async {
    final e = _Essai();
    await e.ouvre(t);
    await _avance(t, .5);
    final ici = _ici(t);
    await e.regarde(t);
    for (final (x, y) in [
      (ici.left + 1, ici.top + 1),
      (ici.right - 2, ici.top + 1),
      (ici.left + 1, ici.bottom - 2),
      (ici.right - 2, ici.bottom - 2),
    ]) {
      expect(e.couleur(x, y), NuitCouleurs.sol, reason: '$x, $y');
    }
  });

  testWidgets('Ses textes arrivent, puis le titre de la page', (t) async {
    final e = _Essai();
    await e.ouvre(t);
    await _avance(t, .3);
    const textes = [
      (PieceNuit.type, 0),
      (PieceNuit.equipe, 0),
      (PieceNuit.equipe, 1),
      (PieceNuit.vote, 0),
      (PieceNuit.epingle, 0),
      (PieceNuit.adresse, 0),
      (PieceNuit.fleche, 0),
    ];
    double date() => t
        .renderObject<RenderMotsNuit>(find.byType(MotsNuit))
        .aspectDe(1)
        .opacite;
    for (final (piece, rang) in textes) {
      expect(_vu(t, piece, rang), _environ(0), reason: '$piece $rang');
    }
    expect(date(), _environ(0));
    await _avance(t, .175);
    for (final (piece, rang) in textes) {
      expect(_vu(t, piece, rang), _environ(.5), reason: '$piece $rang');
    }
    expect(date(), _environ(.5));
    expect(_vu(t, PieceNuit.entete), _environ((.475 - .45) / .4));
    await _avance(t, .175);
    expect(_vu(t, PieceNuit.vote), 1);
    expect(_vu(t, PieceNuit.entete), _environ(.5));
  });

  testWidgets('Le score voyage d’un bloc, d’une bulle à l’autre', (t) async {
    final e = _Essai();
    await e.ouvre(t);
    expect(_vuAccueil(t, PieceNuit.score), 0, reason: 'un seul score');
    // Sur l'accueil : 24 de haut, à 46 du bord de la bulle.
    const depart = Offset(195, 440 + 46 + 12);
    Offset ou(int rang) => t.getCenter(find.text(['3', '–', '1'][rang]));
    expect(ou(1), offsetMoreOrLessEquals(depart, epsilon: .01));
    // « 3 » et « – » : 44 et 24 de large, 7 entre eux.
    const ecart = 22 + 7 + 12;
    expect(
      ou(0),
      offsetMoreOrLessEquals(
        depart - const Offset(ecart * 24 / 44, 0),
        epsilon: .01,
      ),
    );
    expect(
      ou(2),
      offsetMoreOrLessEquals(
        depart + const Offset(ecart * 24 / 44, 0),
        epsilon: .01,
      ),
    );
    expect(
      t.getRect(find.text('3')).height,
      moreOrLessEquals(24, epsilon: .01),
    );

    await _avance(t, .45);
    final monte = _monte * (1 - _courbe.transform(.45));
    final reste = 1 - _courbe.transform(.5);
    // Dans la fenêtre, il est à 90 du bord ; dans la bulle, à 58.
    expect(
      ou(1),
      offsetMoreOrLessEquals(
        Offset(195, 60 + monte + 90 + (58 - 90) * reste),
        epsilon: .5,
      ),
    );
    expect(
      t.getRect(find.text('3')).height,
      moreOrLessEquals(44 + (24 - 44) * reste, epsilon: .1),
    );
    await _avance(t, .46);
    expect(
      ou(1).dy - _ici(t).top,
      moreOrLessEquals(90, epsilon: .01),
      reason: 'posé un peu avant la fenêtre',
    );
    expect(ou(0).dx, 195 - ecart);
  });

  testWidgets('Pas encore de résultat : « VS » arrive avec les équipes',
      (t) async {
    final e = _Essai(avecScore: false);
    await e.ouvre(t);
    expect(_vuAccueil(t, PieceNuit.score), 1, reason: 'il part avec la bulle');
    await _avance(t, .475);
    expect(_vu(t, PieceNuit.equipe, 2), _environ(.5));
    await t.pumpAndSettle();
    expect(find.text('VS'), findsOneWidget);
  });

  testWidgets('Au retour, tout refait le chemin et la pelouse repart',
      (t) async {
    final e = _Essai();
    await e.ouvre(t);
    expect(e.pelouse.last, 'figée');
    await t.pumpAndSettle();
    await e.revient(t);
    expect(_ici(t).top, 60);
    await _avance(t, .5);
    expect(
      _ici(t).top,
      moreOrLessEquals(60 + _monte * _courbe.transform(.5), epsilon: .5),
    );
    expect(
      _laBulle(t).top,
      moreOrLessEquals(_ici(t).top, epsilon: .01),
    );
    expect(_vu(t, PieceNuit.entete), _environ(1 - (.5 - .15) / .4));
    await _avance(t, .25);
    expect(_vuAccueil(t, PieceNuit.bulle), _environ(.5));
    expect(_vuAccueil(t, PieceNuit.entete), _environ((.75 - .6) / .4));
    expect(_vu(t, PieceNuit.vote), 0);
    expect(e.pelouse.last, 'figée');
    await t.pumpAndSettle();
    expect(find.text('Match'), findsNothing);
    expect(_laBulle(t), _bulle);
    expect(_vuAccueil(t, PieceNuit.score), 1);
    expect(e.pelouse.last, 'libre');
  });

  testWidgets('Une fiche qu’on a fait défiler s’efface simplement', (t) async {
    final e = _Essai();
    await e.ouvre(t);
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, -120));
    await t.pumpAndSettle();
    await e.revient(t);
    await t.pump(const Duration(milliseconds: 120));
    final page = t.renderObject<RenderPapierNuit>(find.byType(PapierNuit));
    expect(page.efface.opacite, lessThan(1));
    // L'accueil est déjà en place dessous.
    expect(_laBulle(t), _bulle);
    expect(_vuAccueil(t, PieceNuit.bulle), 1);
    await t.pumpAndSettle();
    expect(find.text('Match'), findsNothing);
  });

  testWidgets('Un autre match a été joué entre-temps : la fiche s’efface',
      (t) async {
    final e = _Essai();
    await e.ouvre(t);
    await t.pumpAndSettle();
    e.depart.dernierId = 'autre';
    await e.revient(t);
    await t.pump(const Duration(milliseconds: 120));
    expect(_laBulle(t), _bulle);
    expect(
      t.renderObject<RenderPapierNuit>(find.byType(PapierNuit)).efface.opacite,
      lessThan(1),
    );
    await t.pumpAndSettle();
  });

  testWidgets('Rouvrir le même match rejoue le même trajet', (t) async {
    final e = _Essai();
    await e.ouvre(t);
    await t.pumpAndSettle();
    await e.revient(t);
    await t.pumpAndSettle();
    await e.touche(t);
    expect(_ici(t).top, _bulle.top);
    await t.pumpAndSettle();
    expect(_ici(t), _fenetre);
  });
}
