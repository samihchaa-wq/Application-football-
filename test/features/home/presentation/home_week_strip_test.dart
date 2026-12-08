import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/features/home/presentation/home_week_strip.dart';

void main() {
  Future<void> pumpStrip(WidgetTester tester, DateTime today) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeWeekStrip(
              matches: const [],
              events: const [],
              today: today,
            ),
          ),
        ),
      );

  testWidgets('aujourd’hui est au milieu, trois jours avant et trois après',
      (tester) async {
    await pumpStrip(tester, DateTime(2026, 12, 9));
    for (final n in ['6', '7', '8', '9', '10', '11', '12']) {
      expect(find.text(n), findsOneWidget);
    }
    // Le 9 est le quatrième des sept jours, donc au milieu de la bande.
    final centerX = tester.getCenter(find.byType(HomeWeekStrip)).dx;
    expect(tester.getCenter(find.text('9')).dx, closeTo(centerX, 1));
  });

  testWidgets('la bande passe sans accroc d’un mois à l’autre', (tester) async {
    await pumpStrip(tester, DateTime(2026, 12, 31));
    for (final n in ['28', '29', '30', '31', '1', '2', '3']) {
      expect(find.text(n), findsOneWidget);
    }
    final centerX = tester.getCenter(find.byType(HomeWeekStrip)).dx;
    expect(tester.getCenter(find.text('31')).dx, closeTo(centerX, 1));
  });

  testWidgets('une bulle montre son titre en bandeau et son contenu',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PfBubble(
            surface: Colors.blue,
            border: Colors.white,
            title: 'DERNIER MATCH',
            onTap: () => tapped = true,
            child: const Text('Contenu'),
          ),
        ),
      ),
    );
    expect(find.text('DERNIER MATCH'), findsOneWidget);
    await tester.tap(find.text('Contenu'));
    expect(tapped, isTrue);
  });
}
