import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/pf_skeleton.dart';

void main() {
  testWidgets('petit écran : le chargement est coupé en bas sans déborder',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(height: 200, child: PfSkeleton.rows(itemCount: 8)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.bySemanticsLabel('Chargement en cours'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dans une page qui défile, il prend toute sa hauteur',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: const [PfSkeleton.rows(itemCount: 8)]),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      tester.getSize(find.byType(PfSkeleton)).height,
      8 * 52 + 7 * 10,
    );
  });
}
