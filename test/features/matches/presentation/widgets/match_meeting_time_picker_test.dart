import 'package:petit_filet/features/matches/presentation/widgets/match_meeting_time_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../core/nuit/gestes_nuit.dart';

void main() {
  testWidgets('meeting picker shows 30 min avant by default', (tester) async {
    await tester.pumpWidget(
      _harness(kickoffAt: DateTime(2026, 8, 26, 21), customMeetingAt: null),
    );

    expect(find.text('Heure de rendez-vous'), findsOneWidget);
    expect(find.text('30 min avant'), findsOneWidget);
    expect(find.text('Choisir'), findsOneWidget);
    expect(find.text('Rendez-vous à 20h30.'), findsOneWidget);
  });

  testWidgets('custom rendez-vous opens the scrolling time picker',
      (tester) async {
    await tester.pumpWidget(
      _harness(kickoffAt: DateTime(2026, 8, 26, 21), customMeetingAt: null),
    );

    await tester.tap(find.text('Choisir'));
    await tester.pumpAndSettle();

    expect(find.byType(ListWheelScrollView), findsNWidgets(2));
    expect(bouton('Choisir 20h30'), findsOneWidget);
  });

  testWidgets('meeting picker shows an explicit custom date and time',
      (tester) async {
    await tester.pumpWidget(
      _harness(
        kickoffAt: DateTime(2026, 8, 26, 21),
        customMeetingAt: DateTime(2026, 8, 25, 19, 45),
      ),
    );

    expect(
        find.textContaining(RegExp('mardi.25.août à.19h45')), findsOneWidget);
  });
}

Widget _harness({
  required DateTime kickoffAt,
  required DateTime? customMeetingAt,
}) {
  return MaterialApp(
    home: Scaffold(
      body: MatchMeetingTimePicker(
        kickoffAt: kickoffAt,
        customMeetingAt: customMeetingAt,
        enabled: true,
        onChanged: (_) {},
      ),
    ),
  );
}
