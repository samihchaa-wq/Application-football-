import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_goal_actions_editor.dart';

void main() {
  Future<List<int?>> open(WidgetTester tester, {int? minute}) async {
    final minutes = <int?>[];
    var goal = MatchGoalAction(
      localKey: 'but-1',
      teamSide: MatchGoalTeamSide.own,
      minute: minute,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: MatchGoalActionsEditor(
                goalActions: [goal],
                squad: const [],
                opponentName: 'Adversaire',
                editable: true,
                onReorder: (_, __) {},
                onChanged: (updated) => setState(() {
                  goal = updated;
                  minutes.add(updated.minute);
                }),
              ),
            ),
          ),
        ),
      ),
    );
    return minutes;
  }

  String shown(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  testWidgets('un but en prolongation se note à sa vraie minute',
      (tester) async {
    final minutes = await open(tester);

    await tester.enterText(find.byType(TextField), '105');
    await tester.pump();

    expect(shown(tester), '105');
    expect(minutes.last, 105);
  });

  testWidgets('la minute affichée est toujours celle qui sera enregistrée',
      (tester) async {
    final minutes = await open(tester);

    await tester.enterText(find.byType(TextField), '99');
    await tester.enterText(find.byType(TextField), '999');
    await tester.pump();

    expect(shown(tester), '99');
    expect(minutes.last, 99);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(minutes.last, isNull);
  });
}
