import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

void main() {
  testWidgets('Les mesures des fiches restent locales', (t) async {
    for (final match in [false, true]) {
      final bloc = Column(
        children: [
          NuitBullePliable(
            key: ValueKey(match),
            titre: 'Journal',
            child: const Text('Action'),
          ),
          NuitBouton.rouge('Valider', onTap: () {}),
        ],
      );
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: match ? NuitCadreMatch(child: bloc) : bloc),
      ));
      expect(t.getSize(find.byType(NuitBouton)).height, match ? 48 : 50);
      final titre = t.widget<Text>(find.text('Journal'));
      expect(titre.style?.fontSize, match ? 15 : 18);
      await t.tap(find.text('Journal'));
      await t.pumpAndSettle();
      expect(find.text('Action'), findsOneWidget);
    }
  });
}
