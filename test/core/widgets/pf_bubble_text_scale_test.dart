import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';

void main() {
  testWidgets(
      'texte très agrandi : la mention de droite passe sous le titre, sans « … »',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 800),
            textScaler: TextScaler.linear(2),
          ),
          child: const Scaffold(
            body: SizedBox(
              width: 360,
              child: PfBubble(
                surface: Colors.blue,
                border: Colors.white,
                title: 'PROCHAIN MATCH',
                trailing: 'Championnat',
                child: Text('x'),
              ),
            ),
          ),
        ),
      ),
    );

    final trailing = tester.widget<Text>(find.text('Championnat'));
    expect(trailing.overflow, isNot(TextOverflow.ellipsis));
    final title = tester.getRect(find.text('PROCHAIN MATCH'));
    final mention = tester.getRect(find.text('Championnat'));
    // Sur deux lignes : la mention est sous le titre, entière.
    expect(mention.top, greaterThanOrEqualTo(title.bottom - 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('texte normal : titre à gauche, mention à droite sur une ligne',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 700,
            child: PfBubble(
              surface: Colors.blue,
              border: Colors.white,
              title: 'PROCHAIN MATCH',
              trailing: 'Championnat',
              child: Text('x'),
            ),
          ),
        ),
      ),
    );

    final title = tester.getRect(find.text('PROCHAIN MATCH'));
    final mention = tester.getRect(find.text('Championnat'));
    expect((title.center.dy - mention.center.dy).abs(), lessThan(4));
    expect(mention.left, greaterThan(title.right));
  });
}
