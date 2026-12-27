// Comment s'ouvrent les questions et les feuilles, au rythme de la maquette.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';

void main() {
  setUp(() => NouveauDesign.regle(actif: true));
  tearDown(() => NouveauDesign.regle(actif: false));

  late BuildContext ici;
  Future<void> ouvre(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 845);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              ici = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
  }

  double large(WidgetTester t) => t.getRect(find.byType(NuitDuo)).width;

  testWidgets('une question grandit en s’ouvrant', (t) async {
    await ouvre(t);
    nuitQuestion(ici, titre: 'Supprimer ?', oui: 'Supprimer');
    await t.pump();
    await t.pump();
    final depart = large(t);
    await t.pump(const Duration(milliseconds: 100));
    final vite = large(t);
    await t.pump(const Duration(milliseconds: 330));
    final fin = large(t);
    expect(depart / fin, moreOrLessEquals(.92, epsilon: .001));
    // L'essentiel est fait tout de suite, le reste se pose.
    expect(vite / fin, inExclusiveRange(.96, 1));
    await t.pump(const Duration(seconds: 1));
    expect(large(t), fin);
  });

  testWidgets('une question garde sa taille quand son texte change', (t) async {
    await ouvre(t);
    final titre = ValueNotifier('Envoyer ?');
    addTearDown(titre.dispose);
    showDialog<void>(
      context: ici,
      builder: (_) => ValueListenableBuilder(
        valueListenable: titre,
        builder: (_, titre, __) => NuitBoite(
          titre: titre,
          bas: NuitDuo(
            NuitBouton.noir('Non', onTap: () {}),
            NuitBouton.rouge('Oui', onTap: () {}),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final avant = large(t);
    titre.value = 'C’est envoyé';
    await t.pump();
    expect(large(t), avant);
  });

  testWidgets('moins d’animations : la question est là, à sa taille',
      (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await ouvre(t);
    nuitQuestion(ici, titre: 'Supprimer ?', oui: 'Supprimer');
    await t.pump();
    await t.pump();
    final depart = large(t);
    await t.pump(const Duration(seconds: 1));
    expect(large(t), depart);
  });

  testWidgets('une feuille monte, puis redescend plus vite', (t) async {
    await ouvre(t);
    nuitFeuille<void>(
      ici,
      titre: 'Choisir',
      contenu: (_) => const SizedBox(height: 200, child: Text('Le contenu')),
    );
    await t.pump();
    await t.pump();
    double haut() => t.getTopLeft(find.text('Le contenu')).dy;
    await t.pump(const Duration(milliseconds: 300));
    final presque = haut();
    await t.pump(const Duration(milliseconds: 125));
    final pose = haut();
    expect(presque, greaterThan(pose));
    await t.pump(const Duration(seconds: 1));
    expect(haut(), pose);

    Navigator.of(ici, rootNavigator: true).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 160));
    expect(find.text('Le contenu'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 15));
    await t.pump();
    expect(find.text('Le contenu'), findsNothing);
  });

  // Les mesures sont celles de la maquette du Live.
  testWidgets('une feuille longue : titre et croix restent, la liste défile',
      (t) async {
    await ouvre(t);
    nuitFeuilleLongue<void>(
      ici,
      titre: 'Journal',
      contenu: (_) => Column(
        children: [
          for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('n$i')),
        ],
      ),
    );
    await t.pumpAndSettle();
    final titre = t.getTopLeft(find.text('Journal'));
    expect(titre, const Offset(20, 44 + 20));
    final croix = t.getRect(find.byIcon(NuitIcones.close));
    expect(croix.size, const Size(24, 24));
    expect(croix.topLeft, const Offset(390 - 46, 44 + 22));
    // Quatorze points sous le titre, vingt de chaque côté.
    expect(t.getRect(find.byType(Column).last).top, titre.dy + 28 + 14);

    await t.drag(find.text('n3'), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('Journal')), titre);
    expect(find.text('n0').hitTestable(), findsNothing);
    // Tout en bas, il reste vingt-deux points sous la dernière ligne.
    await t.drag(find.text('n10'), const Offset(0, -4000));
    await t.pumpAndSettle();
    expect(t.getRect(find.byType(Column).last).bottom, 845 - 22);

    await t.tap(find.byTooltip('Fermer'));
    await t.pumpAndSettle();
    expect(find.text('Journal'), findsNothing);
  });

  testWidgets('une feuille longue courte prend juste sa place', (t) async {
    await ouvre(t);
    nuitFeuilleLongue<void>(
      ici,
      titre: 'Plus',
      annule: 'Annuler',
      contenu: (_) => const SizedBox(height: 50, child: Text('Remise à 0')),
    );
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('Plus')).dy, 845 - 22 - 50 - 14 - 28);
    // Un mot à la place de la croix.
    expect(find.byIcon(NuitIcones.close), findsNothing);
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    expect(find.text('Plus'), findsNothing);
  });

  testWidgets('une feuille longue s’ouvre sur ce qui est déjà choisi',
      (t) async {
    await ouvre(t);
    nuitFeuilleLongue<void>(
      ici,
      titre: 'Système',
      contenu: (_) => Column(
        children: [
          for (var i = 0; i < 40; i++)
            if (i == 25)
              NuitEnVue(
                child: NuitChoixLong('n$i', choisi: true, onTap: () {}),
              )
            else
              NuitChoixLong('n$i', onTap: () {}),
        ],
      ),
    );
    await t.pumpAndSettle();
    // Au milieu de ce qui défile, sous le titre.
    expect(
      t.getCenter(find.text('n25')).dy,
      moreOrLessEquals((44 + 60 + 845) / 2, epsilon: 1),
    );
    expect(find.text('n0').hitTestable(), findsNothing);
  });

  testWidgets('un prénom composé se coupe à son trait, les autres rétrécissent',
      (t) async {
    await ouvre(t);
    nuitFeuilleLongue<void>(
      ici,
      titre: 'Qui ?',
      contenu: (_) => Row(
        children: [
          for (final nom in ['Pierre-Emmanuel', 'Maximilienne'])
            SizedBox(width: 90, child: NuitChoixLong(nom, onTap: () {})),
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(t.getSize(find.text('Pierre-Emmanuel')).height, greaterThan(30));
    expect(t.getSize(find.text('Maximilienne')).height, lessThan(25));
    expect(
      t.getRect(find.byType(FittedBox)).width,
      lessThanOrEqualTo(90 - 12),
    );
  });
}
