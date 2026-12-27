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
}
