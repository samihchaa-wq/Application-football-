import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/ceremony_page.dart';

/// Vote de la cérémonie sur un très petit téléphone, texte au maximum : le nom
/// de chaque nominé se lit en entier, sinon deux « Hugo » se confondent.
void main() {
  // La vraie police : celle des tests dessine chaque lettre en carré.
  setUpAll(
    () => (FontLoader('Oswald')
          ..addFont(rootBundle.load('assets/fonts/Oswald-Light.ttf')))
        .load(),
  );

  testWidgets('les noms des nominés se lisent en entier', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const names = ['Éloïse N.', 'Hugo Ma.', 'Hugo Me.', 'Jean-Philippe D.'];
    final state = CeremonyState.fromJson({
      'enabled': true,
      'year': 2026,
      'phase': 'voting',
      'can_vote': true,
      'categories': [
        {
          'key': 'ballon_dor',
          'kind': 'general',
          'label': 'Homme de l’année',
          'hint': 'Le meilleur',
          'candidates': [
            for (final name in names) {'id': name, 'name': name},
          ],
        },
      ],
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ceremonyStateProvider.overrideWith((ref) async => state)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: const SeasonCeremonyPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('VOTER'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final name in names) {
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text(name),
          matching: find.byType(RichText),
        ),
      );
      expect(text.didExceedMaxLines, isFalse, reason: name);
      // Aucun mot coupé en deux, sauf après un trait d'union.
      for (final word in RegExp(r'[^\s-]+').allMatches(name)) {
        final boxes = text.getBoxesForSelection(
          TextSelection(baseOffset: word.start, extentOffset: word.end),
        );
        expect(
          boxes.map((box) => box.top.round()).toSet(),
          hasLength(1),
          reason: '$name : « ${word[0]} » coupé',
        );
      }
    }
  });
}
