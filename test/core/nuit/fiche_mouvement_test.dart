import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/rendu_nuit.dart';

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

  testWidgets('La pelouse reste en place au retour du match', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => PassageMatchNuit(
            matchId: 'm',
            equipes: const Text('A – B'),
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(
                    body: PassageMatchNuit(
                      matchId: 'm',
                      child: Text('Info'),
                    ),
                  ),
                ),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('Ouvrir'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('A – B'), findsOneWidget);
    await t.pumpAndSettle();
    Navigator.of(t.element(find.text('Info'))).pop();
    await t.pumpAndSettle();
    expect(find.text('Ouvrir'), findsOneWidget);
  });

  testWidgets('Le score disparaît et respecte les animations réduites',
      (t) async {
    final cle = GlobalKey();
    for (final calme in [false, true]) {
      await t.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            disableAnimations: calme,
          ),
          child: Scaffold(body: Text('Résultat', key: cle)),
        ),
      ));
      envoleScoreNuit(
        cle.currentContext!,
        source: cle,
        cible: null,
        gauche: 1,
        droite: 3,
      );
      await t.pump();
      expect(find.text('1 – 3'), calme ? findsNothing : findsOneWidget);
      await t.pumpAndSettle();
      expect(find.text('1 – 3'), findsNothing);
    }
  });
}
