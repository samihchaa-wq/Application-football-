import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/app/shell/app_shell.dart';

void main() {
  testWidgets(
      'barre du bas : « Calendrier » reçoit plus de place que « Stats » et '
      'reste écrit en entier', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: ShellBottomNav(
            selectedIndex: 0,
            onSelect: (_) {},
          ),
        ),
      ),
    );

    final calendar = tester.getSize(
      find.ancestor(
        of: find.text('Calendrier'),
        matching: find.byType(ShellNavButton),
      ),
    );
    final stats = tester.getSize(
      find.ancestor(
        of: find.text('Stats'),
        matching: find.byType(ShellNavButton),
      ),
    );
    expect(calendar.width, greaterThan(stats.width));
    // Le libellé n'est jamais remplacé par « … » : il rétrécit au besoin.
    expect(find.byType(FittedBox), findsWidgets);
    final text = tester.widget<Text>(find.text('Calendrier'));
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(tester.takeException(), isNull);
  });
}
