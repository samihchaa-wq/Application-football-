import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';

/// Audit 73 : le retour ne jette pas une saisie sans prévenir.
void main() {
  Future<void> open(WidgetTester tester, {required bool dirty}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => UnsavedChangesGuard(
                    hasChanges: () => dirty,
                    child: const Scaffold(body: Text('formulaire')),
                  ),
                ),
              ),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('sans changement, le retour quitte tout de suite',
      (tester) async {
    await open(tester, dirty: false);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('formulaire'), findsNothing);
    expect(find.text('Quitter sans enregistrer\u00A0?'), findsNothing);
  });

  testWidgets('avec des changements, on demande confirmation', (tester) async {
    await open(tester, dirty: true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans enregistrer\u00A0?'), findsOneWidget);

    await tester.tap(find.text('Continuer la saisie'));
    await tester.pumpAndSettle();
    expect(find.text('formulaire'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(find.text('formulaire'), findsNothing);
  });

  testWidgets('nouveau design : des changements, pas une saisie', (t) async {
    addTearDown(() => NouveauDesign.regle(actif: false));
    Future<void> demande({required bool actif}) async {
      NouveauDesign.regle(actif: actif);
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => confirmDiscardEdits(context),
              child: const Text('demande'),
            ),
          ),
        ),
      );
      await t.tap(find.text('demande'));
      await t.pumpAndSettle();
    }

    await demande(actif: true);
    expect(find.text('Tes changements seront perdus.'), findsOneWidget);
    await t.tap(find.text('Rester'));
    await t.pumpAndSettle();

    await demande(actif: false);
    expect(find.text('Ce que tu as saisi sera perdu.'), findsOneWidget);
    expect(find.text('Continuer la saisie'), findsOneWidget);
  });

  // Lecteur d'écran : le deuxième appui ferme déjà le formulaire ; la réponse
  // ne doit pas fermer en plus la page du dessous.
  testWidgets('« Quitter » activé deux fois ne ferme qu’une page', (
    tester,
  ) async {
    await open(tester, dirty: true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final quit = find.widgetWithText(FilledButton, 'Quitter');
    tester.widget<FilledButton>(quit)
      ..onPressed!()
      ..onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('formulaire'), findsNothing);
    expect(find.text('ouvrir'), findsOneWidget);
  });
}
