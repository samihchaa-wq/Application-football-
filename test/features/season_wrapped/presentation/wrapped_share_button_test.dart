import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_page.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_share_sheet.dart';

/// La dernière page du bilan porte le bouton de partage sur toute la largeur.
/// Toucher sa moitié gauche doit partager, pas revenir à la page d'avant.
void main() {
  Future<void> openLastPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mySeasonWrappedProvider
              .overrideWith((ref) async => demoSeasonWrapped('2026')),
          wrappedPlayerNameProvider.overrideWithValue('Samih'),
          wrappedPlayerPhotoProvider.overrideWithValue(null),
          myArmoireProvider.overrideWith(
            (ref) async => Armoire(
                validated: const [], inProgress: const [], locked: const []),
          ),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: SeasonWrappedPage(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 30; i += 1) {
      if (find.text('PARTAGER MON ANNÉE').evaluate().isNotEmpty) break;
      await tester.tapAt(const Offset(300, 400));
      await tester.pump();
      await tester.pump();
    }
    expect(find.text('PARTAGER MON ANNÉE'), findsOneWidget);
  }

  for (final (nom, part) in [
    ('à gauche', .15),
    ('au milieu', .5),
    ('à droite', .85),
  ]) {
    testWidgets('toucher le bouton de partage $nom partage', (tester) async {
      await openLastPage(tester);
      final button = tester.getRect(
        find.ancestor(
          of: find.text('PARTAGER MON ANNÉE'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      await tester.tapAt(
        Offset(button.left + button.width * part, button.center.dy),
      );
      await tester.pump();
      // La page n'a pas changé, et une seconde fiche est dessinée hors écran
      // pour être photographiée.
      expect(find.text('PARTAGER MON ANNÉE'), findsOneWidget);
      expect(find.byType(SeasonWrappedFullShareSheet), findsNWidgets(2));
    });
  }
}
