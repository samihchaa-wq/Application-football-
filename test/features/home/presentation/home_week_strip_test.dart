import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/features/home/presentation/home_week_strip.dart';

void main() {
  testWidgets('la bande de la semaine montre sept jours', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeWeekStrip(
            matches: const [],
            events: const [],
            today: DateTime(2026, 12, 9),
          ),
        ),
      ),
    );
    for (final n in ['7', '8', '9', '10', '11', '12', '13']) {
      expect(find.text(n), findsOneWidget);
    }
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
