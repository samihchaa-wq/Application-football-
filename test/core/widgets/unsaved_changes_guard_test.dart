import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
