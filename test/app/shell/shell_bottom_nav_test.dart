import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/theme/app_theme.dart';

void main() {
  testWidgets(
      'barre du bas : « Calendrier » et « Stats » restent écrits en entier, '
      'même sur un petit téléphone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 200));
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

    // Le libellé n'est jamais remplacé par « … » : il rétrécit au besoin.
    for (final nom in ['Accueil', 'Calendrier', 'Stats']) {
      expect(
        find.ancestor(of: find.text(nom), matching: find.byType(FittedBox)),
        findsOneWidget,
      );
      final text = tester.widget<Text>(find.text(nom));
      expect(text.overflow, isNot(TextOverflow.ellipsis));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'onglet choisi sur ordinateur : texte lisible sur une couleur claire',
    (tester) async {
      addTearDown(AppTheme.resetClubColors);
      for (final club in const [Color(0xFFFFEB00), Color(0xFF00E5FF)]) {
        AppTheme.applyClubColors(primary: club);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ShellNavButton(
                label: 'Accueil',
                selected: true,
                onTap: () {},
              ),
            ),
          ),
        );
        final color = tester.widget<Text>(find.text('Accueil')).style!.color!;
        expect(
          AppTheme.contrastRatio(color, AppTheme.primary),
          greaterThanOrEqualTo(AppTheme.minAccentContrast),
        );
        expect(
          AppTheme.contrastRatio(color, AppTheme.primaryLit),
          greaterThanOrEqualTo(AppTheme.minAccentContrast),
        );
      }
    },
  );
}
