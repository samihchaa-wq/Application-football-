import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/sticky_header_table.dart';

/// Tourner le téléphone ou redimensionner la fenêtre fait passer le tableau
/// d'une largeur où tout tient à une largeur où il défile. L'écran affichait
/// alors une erreur à la place du classement (incident du 21/12/2026).
void main() {
  testWidgets('le tableau survit au passage large → étroit → large',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> resize(double width) async {
      tester.view.physicalSize = Size(width, 700);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ErrorWidget), findsNothing);
      expect(find.text('Hugo'), findsOneWidget);
    }

    tester.view.physicalSize = const Size(1200, 700);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StickyHeaderTableCard(
            pinnedHeader: Text('Joueur'),
            scrollableHeader: Text('Buts'),
            rows: [
              StickyTableRow(pinned: Text('Hugo'), scrollable: Text('3')),
            ],
          ),
        ),
      ),
    );
    final hint = find.byKey(const ValueKey('table-scroll-hint'));
    await resize(1200);
    expect(hint, findsNothing);
    await resize(360);
    expect(hint, findsOneWidget);
    await resize(1200);
    expect(hint, findsNothing);
    await resize(360);
  });
}
