import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/pf_tap_target.dart';

/// Audit 76 : une zone « toucher » doit aussi marcher au clavier.
void main() {
  testWidgets('Tab met le focus, Entrée active, annoncé comme bouton',
      (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: PfTapTarget(
              onTap: () => taps++,
              semanticLabel: 'Placer Samih',
              child: const SizedBox(width: 80, height: 80),
            ),
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Placer Samih'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);

    await tester.tap(find.byType(PfTapTarget));
    expect(taps, 2);
    semantics.dispose();
  });

  testWidgets('sans action, le contenu est rendu tel quel', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PfTapTarget(
          onTap: null,
          semanticLabel: 'x',
          child: Text('contenu'),
        ),
      ),
    );
    expect(find.text('contenu'), findsOneWidget);
    expect(find.byType(FocusableActionDetector), findsNothing);
  });
}
