// Le petit message du bas : au-dessus des boutons, à la taille de son texte,
// et il laisse passer les touches. Comme dans les maquettes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/season_wrapped/presentation/scene_nuit.dart';

const _mot = 'C’est enregistré.';

late BuildContext _ici;
int _touches = 0;

Future<void> _ouvre(
  WidgetTester t,
  Widget page, {
  bool actif = true,
  bool calme = false,
  int? onglet = 0,
}) async {
  NouveauDesign.regle(actif: actif);
  _touches = 0;
  t.view
    ..physicalSize = const Size(390, 845)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: calme),
        child: MessagesNuit(child: child!),
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) {
            _ici = context;
            return page;
          },
        ),
        bottomNavigationBar:
            onglet == null ? null : NuitMenu(choisi: onglet, onChange: (_) {}),
      ),
    ),
  );
}

Widget _bouton(String nom) => NuitBouton.rouge(nom, onTap: () => _touches += 1);

/// La bulle blanche autour du texte.
Rect _bulle(WidgetTester t, [String mot = _mot]) => t.getRect(
      find
          .ancestor(of: find.text(mot), matching: find.byType(DecoratedBox))
          .first,
    );

double _opacite(WidgetTester t, [String mot = _mot]) => t
    .widget<Opacity>(
      find.ancestor(of: find.text(mot), matching: find.byType(Opacity)).first,
    )
    .opacity;

void _dit(String mot, {SnackBarAction? action, bool croix = false}) =>
    ScaffoldMessenger.of(_ici).showSnackBar(
      SnackBar(
        content: Text(mot),
        action: action,
        persist: false,
        showCloseIcon: croix ? true : null,
        duration:
            Duration(milliseconds: action == null && !croix ? 4000 : 6000),
      ),
    );

/// Arrivé, posé.
Future<void> _pose(WidgetTester t) async {
  await t.pump();
  await t.pump();
  await t.pump(const Duration(milliseconds: 460));
}

void main() {
  tearDown(() => NouveauDesign.regle(actif: false));

  testWidgets('au-dessus du menu, centré, à la taille de son texte', (t) async {
    await _ouvre(t, const SizedBox.expand());
    _dit(_mot);
    await _pose(t);
    final b = _bulle(t);
    expect(b.bottom, t.getRect(find.byType(NuitMenu)).top - 16);
    expect(b.center.dx, 195);
    final texte = t.getRect(find.text(_mot));
    expect(b.width, texte.width + 36);
    expect(b.height, texte.height + 22);
    expect(find.text(_mot), findsOneWidget);
  });

  testWidgets('sans menu : au bas de l’écran', (t) async {
    await _ouvre(t, const SizedBox.expand(), onglet: null);
    _dit(_mot);
    await _pose(t);
    expect(_bulle(t).bottom, 845 - 16);
  });

  testWidgets('juste au-dessus du bouton du bas d’une page', (t) async {
    await _ouvre(t, NuitPage(titre: 'Page', bas: _bouton('Enregistrer')));
    _dit(_mot);
    await _pose(t);
    final bulle = t.getRect(find
        .descendant(
            of: find.byType(NuitBas), matching: find.byType(DecoratedBox))
        .first);
    expect(bulle.height, 70);
    expect(_bulle(t).bottom, bulle.top - 6);
  });

  testWidgets('juste au-dessus de la bulle du bas d’un match', (t) async {
    await _ouvre(
      t,
      Column(
        children: [
          const Expanded(child: SizedBox.expand()),
          BarreNuit(child: _bouton('Valider le compte rendu')),
        ],
      ),
    );
    _dit(_mot);
    await _pose(t);
    final bouton = t.getRect(find.byType(NuitBouton));
    expect(_bulle(t).bottom, bouton.top - 10 - 10);
  });

  testWidgets('au-dessus des boutons du bilan de saison', (t) async {
    await _ouvre(
      t,
      SceneNuit(
        titre: 'Bilan',
        surFerme: () {},
        corps: const SizedBox(),
        bas: [_bouton('Partager'), _bouton('Quitter')],
      ),
      onglet: null,
    );
    ScaffoldMessenger.of(_ici).showSnackBar(
      const SnackBar(content: Text(_mot)),
    );
    await t.pumpAndSettle();
    expect(
      _bulle(t).bottom,
      lessThan(t.getRect(find.byType(NuitBouton).first).top),
    );
  });

  testWidgets('il laisse passer les touches', (t) async {
    await _ouvre(
      t,
      Align(
        alignment: Alignment.bottomCenter,
        child: _bouton('Dessous'),
      ),
    );
    _dit(_mot);
    await _pose(t);
    final b = _bulle(t);
    expect(t.getRect(find.byType(NuitBouton)).overlaps(b), isTrue);
    await t.tapAt(b.center);
    expect(_touches, 1);
  });

  testWidgets('une feuille ouverte : au-dessus de ses boutons, et devant elle',
      (t) async {
    await _ouvre(t, NuitPage(titre: 'Page', bas: _bouton('Enregistrer')));
    nuitFeuille<void>(
      _ici,
      titre: 'Ajouter des joueurs',
      contenu: (_) => const SizedBox(height: 300),
      bas: (_) => _bouton('Ajouter'),
    );
    await t.pumpAndSettle();
    _dit(_mot);
    await _pose(t);
    final bouton = t.getRect(find.widgetWithText(NuitBouton, 'Ajouter'));
    expect(_bulle(t).bottom, bouton.top - 10);
    // Peint après la feuille : on le voit.
    final ordre = <String>[];
    void parcourt(Element e) {
      final w = e.widget;
      if (w is Text && (w.data == 'Ajouter' || w.data == _mot)) {
        ordre.add(w.data!);
      }
      e.visitChildren(parcourt);
    }

    WidgetsBinding.instance.rootElement!.visitChildren(parcourt);
    expect(ordre, ['Ajouter', _mot]);
    await t.pump(const Duration(seconds: 7));
  });

  testWidgets('une feuille qui se ferme ne compte plus', (t) async {
    await _ouvre(t, const SizedBox.expand());
    nuitFeuille<void>(
      _ici,
      titre: 'Ajouter des joueurs',
      contenu: (_) => const SizedBox(height: 300),
      bas: (context) => NuitBouton.rouge(
        'Ajouter',
        onTap: () {
          Navigator.pop(context);
          _dit(_mot);
        },
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Ajouter'));
    await _pose(t);
    expect(_bulle(t).bottom, t.getRect(find.byType(NuitMenu)).top - 16);
  });

  testWidgets('une question au milieu : sous elle, pas sur son texte',
      (t) async {
    await _ouvre(t, NuitPage(titre: 'Page', bas: _bouton('Enregistrer')));
    nuitQuestion(_ici, titre: 'Supprimer ?', oui: 'Supprimer');
    await t.pumpAndSettle();
    _dit(_mot);
    await _pose(t);
    final boutons = t.getSize(find.byType(NuitDuo)).height;
    expect(_bulle(t).bottom, 845 - boutons - 20 - 10);
    await t.pump(const Duration(seconds: 7));
  });

  testWidgets('le bouton du bas d’un onglet caché ne compte pas', (t) async {
    await _ouvre(
      t,
      Stack(
        children: [
          const SizedBox.expand(),
          Offstage(
            child: TickerMode(
              enabled: false,
              child: NuitPage(titre: 'Cachée', bas: _bouton('Enregistrer')),
            ),
          ),
        ],
      ),
    );
    _dit(_mot);
    await _pose(t);
    expect(_bulle(t).bottom, t.getRect(find.byType(NuitMenu)).top - 16);
  });

  testWidgets('il monte si la bulle du bas grandit, et ne redescend pas',
      (t) async {
    final haut = ValueNotifier<double?>(50);
    addTearDown(haut.dispose);
    await _ouvre(
      t,
      Column(
        children: [
          const Expanded(child: SizedBox.expand()),
          ValueListenableBuilder(
            valueListenable: haut,
            builder: (_, h, __) => BarreNuit(
              child: h == null ? null : SizedBox(height: h, width: 300),
            ),
          ),
        ],
      ),
    );
    final menu = t.getRect(find.byType(NuitMenu)).top;
    _dit(_mot);
    await _pose(t);
    expect(_bulle(t).bottom, menu - 10 - 70 - 10);
    haut.value = 90;
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
      expect(
        _bulle(t).bottom,
        lessThanOrEqualTo(menu - 10 - 70 - 10),
      );
    }
    await t.pump();
    expect(_bulle(t).bottom, closeTo(menu - 10 - 110 - 10, 1));
    haut.value = null;
    await t.pump(const Duration(milliseconds: 100));
    expect(_bulle(t).bottom, closeTo(menu - 10 - 110 - 10, 1));
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('il monte de 24 points en rebondissant, puis s’efface',
      (t) async {
    await _ouvre(t, const SizedBox.expand());
    final repos = t.getRect(find.byType(NuitMenu)).top - 16;
    _dit(_mot);
    await t.pump();
    await t.pump();
    expect(_opacite(t), lessThan(.2));
    expect(_bulle(t).bottom, greaterThan(repos + 15));
    await t.pump(const Duration(milliseconds: 150));
    expect(_opacite(t), 1);
    // Le rebond passe un peu au-dessus de sa place.
    expect(_bulle(t).bottom, lessThan(repos));
    await t.pump(const Duration(milliseconds: 310));
    expect(_bulle(t).bottom, repos);
    // 1,7 seconde en tout pour un message court.
    await t.pump(const Duration(milliseconds: 1200));
    expect(_opacite(t), 1);
    await t.pump(const Duration(milliseconds: 60));
    await t.pump(const Duration(milliseconds: 75));
    expect(_opacite(t), inExclusiveRange(0, 1));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    expect(find.text(_mot), findsNothing);
  });

  testWidgets('un long message reste le temps de le lire', (t) async {
    const long = 'Valide ou annule les remplacements en attente avant de '
        'changer de dispositif.';
    await _ouvre(t, const SizedBox.expand());
    _dit(long);
    await _pose(t);
    final b = _bulle(t, long);
    expect(b.width, lessThanOrEqualTo(350));
    expect(b.height, greaterThan(43));
    // 62 millièmes de seconde par lettre.
    await t.pump(Duration(milliseconds: long.length * 62 - 700));
    expect(_opacite(t, long), 1);
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(find.text(long), findsNothing);
  });

  testWidgets('avec un bouton : il se touche, et le message s’en va',
      (t) async {
    var remis = 0;
    SnackBarClosedReason? raison;
    await _ouvre(t, const SizedBox.expand());
    ScaffoldMessenger.of(_ici)
        .showSnackBar(
          SnackBar(
            content: const Text('But supprimé.'),
            action: SnackBarAction(label: 'Annuler', onPressed: () => remis++),
          ),
        )
        .closed
        .then((r) => raison = r);
    await _pose(t);
    expect(t.getSize(find.text('Annuler')).height, greaterThan(0));
    expect(_bulle(t, 'But supprimé.').height, 50);
    await t.tap(find.text('Annuler'));
    await t.tap(find.text('Annuler'), warnIfMissed: false);
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(remis, 1);
    expect(raison, SnackBarClosedReason.action);
    expect(find.text('But supprimé.'), findsNothing);
  });

  testWidgets('un message du Live se ferme d’une touche', (t) async {
    await _ouvre(t, const SizedBox.expand());
    _dit(_mot, croix: true);
    await _pose(t);
    await t.tap(find.text(_mot));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(find.text(_mot), findsNothing);
  });

  testWidgets('deux messages de suite : l’un après l’autre', (t) async {
    await _ouvre(t, const SizedBox.expand());
    _dit(_mot);
    _dit('Et puis.');
    await _pose(t);
    expect(find.text(_mot), findsOneWidget);
    expect(find.text('Et puis.'), findsNothing);
    await t.pump(const Duration(milliseconds: 1400));
    await t.pump(const Duration(milliseconds: 200));
    await _pose(t);
    expect(find.text(_mot), findsNothing);
    expect(find.text('Et puis.'), findsOneWidget);
  });

  testWidgets('un message qui en remplace un autre arrive tout de suite',
      (t) async {
    await _ouvre(t, const SizedBox.expand());
    _dit(_mot);
    _dit('En attente.');
    await _pose(t);
    ScaffoldMessenger.of(_ici).clearSnackBars();
    nuitMot(_ici, 'Remplaçant.');
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await _pose(t);
    expect(find.text(_mot), findsNothing);
    expect(find.text('En attente.'), findsNothing);
    expect(find.text('Remplaçant.'), findsOneWidget);
    expect(_opacite(t, 'Remplaçant.'), 1);
  });

  testWidgets('moins d’animations : posé tout de suite', (t) async {
    await _ouvre(t, const SizedBox.expand(), calme: true);
    _dit(_mot);
    await t.pump();
    await t.pump();
    expect(_opacite(t), 1);
    expect(_bulle(t).bottom, t.getRect(find.byType(NuitMenu)).top - 16);
  });

  testWidgets('au-dessus du clavier', (t) async {
    await _ouvre(t, const SizedBox.expand());
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await t.pump();
    _dit(_mot);
    await _pose(t);
    expect(_bulle(t).bottom, 845 - 300 - 16);
  });

  testWidgets('lu à voix haute par les lecteurs d’écran', (t) async {
    final lecture = t.ensureSemantics();
    await _ouvre(t, const SizedBox.expand());
    _dit(_mot);
    await _pose(t);
    expect(
      t.getSemantics(find.text(_mot)),
      matchesSemantics(
        label: _mot,
        isLiveRegion: true,
        hasDismissAction: true,
      ),
    );
    lecture.dispose();
  });

  testWidgets('ancien design : le message d’avant, à sa place d’avant',
      (t) async {
    await _ouvre(t, const SizedBox.expand(), actif: false);
    _dit(_mot);
    await _pose(t);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text(_mot), findsOneWidget);
    expect(
      find.descendant(of: find.byType(Scaffold), matching: find.text(_mot)),
      findsOneWidget,
    );
  });

  testWidgets('le grossissement du texte ne le fait pas sortir', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await _ouvre(t, const SizedBox.expand());
    const long = 'Impossible d’enregistrer. Vérifie ta connexion puis '
        'réessaie dans un instant.';
    _dit(long);
    await _pose(t);
    expect(_bulle(t, long).left, greaterThanOrEqualTo(20));
    expect(t.takeException(), isNull);
  });
}
