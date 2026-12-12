import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/starry_badge_background.dart';

void main() {
  Future<void> pump(WidgetTester tester, String? color) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BadgeEmblem(
            emoji: '🏆',
            color: color,
            size: 160,
            descriptor: const BadgeDescriptor('TROPHÉE YASHIN'),
          ),
        ),
      ),
    );
  }

  testWidgets('le badge du Ballon d’or a le fond étoilé', (tester) async {
    await pump(tester, kBallonDorBadgeColorHex);
    expect(find.byType(StarryBadgeBackground), findsOneWidget);
  });

  testWidgets('les autres badges gardent leur fond', (tester) async {
    await pump(tester, kCustomBadgeColorHex);
    expect(find.byType(StarryBadgeBackground), findsNothing);
  });
}
