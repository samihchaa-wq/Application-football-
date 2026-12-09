import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/count_up.dart';

void main() {
  testWidgets('les nombres défilent de 0 à leur valeur, le suffixe reste', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: CountUpText('Joueurs 10', suffix: '/14')),
    );
    expect(find.text('Joueurs 0/14'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Joueurs 0/14'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Joueurs 10/14'), findsOneWidget);
  });

  testWidgets('sans animations système, valeur directe', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: CountUpText('2'),
        ),
      ),
    );
    expect(find.text('2'), findsOneWidget);
  });
}
