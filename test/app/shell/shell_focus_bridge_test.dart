import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';

void main() {
  test('onglet allumé : aucun hors du calendrier', () {
    expect(highlightedShellTab(branchIndex: 0, path: '/accueil'), 0);
    expect(highlightedShellTab(branchIndex: 1, path: '/matches'), 1);
    expect(highlightedShellTab(branchIndex: 1, path: '/matches/abc'), 1);
    expect(highlightedShellTab(branchIndex: 1, path: '/more'), -1);
    expect(highlightedShellTab(branchIndex: 1, path: '/admin/club'), -1);
    expect(highlightedShellTab(branchIndex: 1, path: '/profile'), -1);
    expect(highlightedShellTab(branchIndex: 2, path: '/stats'), 2);
  });

  test('nouveau design : un match ouvert depuis l’accueil allume Calendrier',
      () {
    int allume(String path) => highlightedShellTab(branchIndex: 0, path: path);
    expect(allume('/matches/abc/lineup'), 0);
    NouveauDesign.regle(actif: true);
    addTearDown(() => NouveauDesign.regle(actif: false));
    expect(allume('/matches/abc/lineup'), 1);
    expect(allume('/accueil'), 0);
  });

  test('une seule largeur de lecture, sauf le calendrier', () {
    expect(shellContentMaxWidth('/matches'), 1080);
    expect(shellContentMaxWidth('/stats'), 760);
    expect(shellContentMaxWidth('/profile'), 760);
    expect(shellContentMaxWidth('/admin/club'), 760);
  });

  testWidgets('Tab passe de la page à la barre de navigation et revient',
      (tester) async {
    final bridge = ShellFocusBridge();
    addTearDown(bridge.dispose);
    final page1 = FocusNode(debugLabel: 'page1');
    final page2 = FocusNode(debugLabel: 'page2');
    final nav1 = FocusNode(debugLabel: 'nav1');
    final nav2 = FocusNode(debugLabel: 'nav2');
    addTearDown(() {
      page1.dispose();
      page2.dispose();
      nav1.dispose();
      nav2.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: bridge.onKeyEvent,
          child: Column(
            children: [
              // La page vit dans sa propre zone, comme une route.
              Expanded(
                child: FocusScope(
                  child: Column(
                    children: [
                      TextButton(
                        focusNode: page1,
                        onPressed: () {},
                        child: const Text('p1'),
                      ),
                      TextButton(
                        focusNode: page2,
                        onPressed: () {},
                        child: const Text('p2'),
                      ),
                    ],
                  ),
                ),
              ),
              FocusScope(
                node: bridge.navScope,
                child: Row(
                  children: [
                    TextButton(
                      focusNode: nav1,
                      onPressed: () {},
                      child: const Text('n1'),
                    ),
                    TextButton(
                      focusNode: nav2,
                      onPressed: () {},
                      child: const Text('n2'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    page1.requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(page2.hasPrimaryFocus, isTrue);

    // Dernier élément de la page : Tab entre dans la barre de navigation.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(nav1.hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(nav2.hasPrimaryFocus, isTrue);

    // Dernier bouton de la barre : retour à la page, là où on était.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(page2.hasPrimaryFocus, isTrue);

    // Maj+Tab depuis le premier bouton de la barre : retour à la page.
    nav1.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(page2.hasPrimaryFocus, isTrue);
  });
}
