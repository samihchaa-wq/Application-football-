import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/joueur_glisse.dart';

void main() {
  late int recus;
  late int appuis;

  Future<void> ouvre(WidgetTester tester) {
    recus = appuis = 0;
    return tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            JoueurGlisse<String>(
              data: 'Yanis',
              feedback: const SizedBox.square(dimension: 40),
              child: GestureDetector(
                onTap: () => appuis++,
                child: const SizedBox(height: 60, child: Text('Yanis')),
              ),
            ),
            const SizedBox(height: 200),
            DragTarget<String>(
              onAcceptWithDetails: (_) => recus++,
              builder: (_, __, ___) =>
                  const SizedBox(height: 60, child: Text('terrain')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> glisse(
    WidgetTester tester,
    PointerDeviceKind pointeur, {
    Duration attente = Duration.zero,
  }) async {
    final geste = await tester.startGesture(
      tester.getCenter(find.text('Yanis')),
      kind: pointeur,
    );
    await tester.pump(attente);
    await geste.moveBy(const Offset(0, 20));
    await geste.moveTo(tester.getCenter(find.text('terrain')));
    await tester.pump();
    await geste.up();
    await tester.pump();
  }

  testWidgets('à la souris, le joueur suit tout de suite', (tester) async {
    await ouvre(tester);
    await glisse(tester, PointerDeviceKind.mouse);
    expect(recus, 1);
  });

  testWidgets('au doigt, il faut appuyer un moment', (tester) async {
    await ouvre(tester);
    await glisse(tester, PointerDeviceKind.touch);
    expect(recus, 0);
    await glisse(
      tester,
      PointerDeviceKind.touch,
      attente: const Duration(milliseconds: 600),
    );
    expect(recus, 1);
  });

  testWidgets('un clic qui tremble reste un clic', (tester) async {
    await ouvre(tester);
    final geste = await tester.startGesture(
      tester.getCenter(find.text('Yanis')),
      kind: PointerDeviceKind.mouse,
    );
    await geste.moveBy(const Offset(2, 1));
    await geste.up();
    await tester.pump();
    expect((appuis, recus), (1, 0));
  });
}
