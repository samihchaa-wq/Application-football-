import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/badges/data/badge_inbox_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_trophy_button.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('le bouton attend les modules sans lire les badges',
      (tester) async {
    final modules = Completer<ClubModules>();
    var badgeReads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        clubModulesProvider.overrideWith((ref) => modules.future),
        hasUnseenBadgeProvider.overrideWith((ref) async {
          badgeReads += 1;
          return true;
        }),
      ],
      child: const MaterialApp(home: Scaffold(body: BadgeTrophyButton())),
    ));
    await tester.pump();
    expect(find.byIcon(NuitIcones.workspacePremium), findsNothing);
    expect(badgeReads, 0);

    modules.complete(const ClubModules.allEnabled());
    await tester.pumpAndSettle();
    expect(find.byIcon(NuitIcones.workspacePremium), findsOneWidget);
    expect(badgeReads, 1);
  });

  testWidgets('une erreur de réglages ne révèle pas le bouton ni les badges',
      (tester) async {
    var badgeReads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        clubModulesProvider.overrideWith((ref) async {
          throw StateError('réglages indisponibles');
        }),
        hasUnseenBadgeProvider.overrideWith((ref) async {
          badgeReads += 1;
          return true;
        }),
      ],
      child: const MaterialApp(home: Scaffold(body: BadgeTrophyButton())),
    ));
    await tester.pumpAndSettle();
    expect(find.byIcon(NuitIcones.workspacePremium), findsNothing);
    expect(badgeReads, 0);
  });

  testWidgets(
    'affiche un indicateur lorsqu’un badge est nouveau',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clubModulesProvider.overrideWith(
              (ref) async => const ClubModules.allEnabled(),
            ),
            hasUnseenBadgeProvider.overrideWith((ref) async => true),
          ],
          child: const MaterialApp(
            home: Scaffold(body: BadgeTrophyButton()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(NuitIcones.workspacePremium), findsOneWidget);
      expect(
        find.byKey(const ValueKey('badge-unseen-indicator')),
        findsOneWidget,
      );
    },
  );

  testWidgets('masque l’indicateur lorsque tout est vu', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubModulesProvider.overrideWith(
            (ref) async => const ClubModules.allEnabled(),
          ),
          hasUnseenBadgeProvider.overrideWith((ref) async => false),
        ],
        child: const MaterialApp(
          home: Scaffold(body: BadgeTrophyButton()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(NuitIcones.workspacePremium), findsOneWidget);
    expect(find.byKey(const ValueKey('badge-unseen-indicator')), findsNothing);
  });

  testWidgets('l’armoire s’ouvre sans attendre un serveur lent',
      (tester) async {
    final answer = Completer<void>();
    var unseen = true;
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: BadgeTrophyButton()),
      ),
      GoRoute(path: '/armoire', builder: (_, __) => const Text('ARMOIRE')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        clubModulesProvider
            .overrideWith((ref) async => const ClubModules.allEnabled()),
        hasUnseenBadgeProvider.overrideWith((ref) async => unseen),
        badgeInboxRepositoryProvider
            .overrideWithValue(_SlowInbox(answer.future)),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Badges, un nouveau'));
    await tester.pumpAndSettle();
    expect(find.text('ARMOIRE'), findsOneWidget);

    // La pastille s'éteint quand le serveur a répondu.
    unseen = false;
    answer.complete();
    router.pop();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('badge-unseen-indicator')),
      findsNothing,
    );
  });
}

class _SlowInbox extends Fake implements BadgeInboxRepository {
  _SlowInbox(this.answer);

  final Future<void> answer;

  @override
  Future<void> markSeen() => answer;
}
