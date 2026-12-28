import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/ceremony_page.dart';

import '../../core/nuit/gestes_nuit.dart';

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
    await vraiePolice(tester);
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
    await tester.tap(find.text('Voter'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // Un nom trop long passe à la ligne entre deux mots, jamais au milieu.
    for (final mot in ['Éloïse N.', 'Hugo', 'Me.', 'Jean-', 'Philippe']) {
      final textes = find.descendant(
        of: find.text(mot),
        matching: find.byType(RichText),
      );
      expect(textes, findsWidgets, reason: mot);
      expect(
        tester.renderObject<RenderParagraph>(textes.first).didExceedMaxLines,
        isFalse,
        reason: mot,
      );
    }
  });
}
