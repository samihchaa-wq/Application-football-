import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/data/featured_badges_repository.dart';
import 'package:petit_filet/features/badges/domain/badge_admin_access.dart';
import 'package:petit_filet/features/badges/presentation/armoire_page.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';

import '../../../core/nuit/gestes_nuit.dart';

/// Les emblèmes « En progression » prennent la hauteur du texte voisin. Un
/// texte long ou agrandi les faisait grossir sans fin : l'emblème mangeait la
/// carte et le texte tombait à une lettre par ligne.
void main() {
  Future<void> pumpArmoire(
    WidgetTester tester, {
    required double width,
    required double textScale,
    String longDescription = '',
  }) async {
    await vraiePolice(tester);
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myArmoireProvider.overrideWith(
            (ref) async => Armoire(
              validated: const [],
              inProgress: [
                _inProgress('a', 'Participer à 15 matchs dans la saison.'),
                _inProgress(
                  'b',
                  longDescription.isEmpty
                      ? 'Marquer dans trois matchs consécutifs du club.'
                      : longDescription,
                ),
              ],
              locked: const [],
            ),
          ),
          myFeaturedCodesProvider.overrideWith((ref) async => <String>{}),
          isAdminViewProvider.overrideWithValue(false),
          canManageBadgesProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 844),
              textScaler: TextScaler.linear(textScale),
            ),
            child: const ArmoirePage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectReadable(WidgetTester tester) {
    expect(tester.takeException(), isNull);
    final emblem = tester.getSize(find.byType(BadgeEmblem).first).width;
    expect(emblem, lessThanOrEqualTo(90));
    expect(
      tester.getSize(find.text('Badge a')).height,
      lessThan(120),
      reason: 'le nom du badge ne tombe pas à une lettre par ligne',
    );
  }

  for (final width in [320.0, 390.0]) {
    testWidgets('très grand texte sur $width px : la page reste lisible',
        (tester) async {
      await pumpArmoire(tester, width: width, textScale: 1.6);
      expectReadable(tester);
    });

    testWidgets('description de 300 caractères sur $width px', (tester) async {
      await pumpArmoire(
        tester,
        width: width,
        textScale: 1.1,
        longDescription: List.filled(50, 'mots ').join('').padRight(300, 'x'),
      );
      expectReadable(tester);
    });
  }
}

ArmoireBadge _inProgress(String code, String description) => ArmoireBadge(
      def: BadgeDef(
        code: code,
        name: 'Badge $code',
        description: description,
        emoji: '⚽',
        imageUrl: null,
        color: null,
        family: 'joueur',
        kind: 'tier',
        category: 'saison',
        metric: null,
        threshold: 10,
        sortOrder: 1,
      ),
      state: BadgeState.inProgress,
      current: 2,
      target: 10,
    );
