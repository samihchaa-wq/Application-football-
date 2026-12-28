import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/name_with_badges.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const twoBadges = <String, List<StatisticsBadgeEmblemData>>{
    'p1': [
      StatisticsBadgeEmblemData(
        emoji: '🔥',
        imageUrl: null,
        color: null,
        valueLabel: '12',
        descriptor: BadgeDescriptor('BUTS', 'SAISON'),
        hasStar: false,
        stars: 1,
        category: 'joueur_saison',
      ),
      StatisticsBadgeEmblemData(
        emoji: '⚽',
        imageUrl: null,
        color: null,
        valueLabel: null,
        descriptor: BadgeDescriptor('TRIPLÉ'),
        hasStar: false,
        stars: 1,
        category: 'joueur_saison',
      ),
    ],
  };

  Widget harness(String? profil) => ProviderScope(
        overrides: [
          statisticsBadgeEmblemsProvider.overrideWith((ref) async => twoBadges),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                const Text('Karim'),
                BadgeDuJoueur(profileId: profil, hauteur: 46),
              ],
            ),
          ),
        ),
      );

  testWidgets('un seul badge est arboré, même si le profil en a plusieurs',
      (tester) async {
    await tester.pumpWidget(harness('p1'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // Le premier badge s'affiche, le second n'a plus d'emplacement.
    expect(find.text('🔥'), findsOneWidget);
    expect(find.text('⚽'), findsNothing);
    expect(tester.getSize(find.byType(BadgeDuJoueur)).height, 46);
  });

  testWidgets('sans badge, aucune place n’est prise', (tester) async {
    for (final profil in ['p2', null]) {
      await tester.pumpWidget(harness(profil));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(BadgeDuJoueur)), Size.zero);
    }
  });
}
