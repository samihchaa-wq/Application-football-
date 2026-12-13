import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/calendar_scoreline.dart';

void main() {
  Future<void> pump(WidgetTester t, int home, int away, bool ownIsHome) =>
      t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CalendarScoreline(
              homeName: 'A',
              awayName: 'B',
              ownIsHome: ownIsHome,
              homeScore: home,
              awayScore: away,
              finished: true,
            ),
          ),
        ),
      );

  testWidgets('le lecteur d’écran annonce victoire, défaite ou nul', (t) async {
    final handle = t.ensureSemantics();
    await pump(t, 3, 1, true);
    expect(find.bySemanticsLabel('A 3, B 1, victoire'), findsOneWidget);
    await pump(t, 3, 1, false);
    expect(find.bySemanticsLabel('A 3, B 1, défaite'), findsOneWidget);
    await pump(t, 2, 2, true);
    expect(find.bySemanticsLabel('A 2, B 2, match nul'), findsOneWidget);
    handle.dispose();
  });
}
