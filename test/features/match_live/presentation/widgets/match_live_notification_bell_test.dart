import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/match_live/data/match_live_notification_repository.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_notification_bell.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';

class _Push implements PushSubscriptionsRepository {
  final gate = Completer<void>();

  @override
  Future<bool> enable() async {
    await gate.future;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Alerts implements MatchLiveNotificationRepository {
  final sent = <(String, bool)>[];

  @override
  Future<MatchLiveNotificationStatus> fetchStatus(String matchId) async =>
      const MatchLiveNotificationStatus(eligible: true, subscribed: false);

  @override
  Future<MatchLiveNotificationStatus> setEnabled({
    required String matchId,
    required bool enabled,
  }) async {
    sent.add((matchId, enabled));
    return MatchLiveNotificationStatus(eligible: true, subscribed: enabled);
  }
}

void main() {
  // L'appareil s'abonne d'abord, puis le match : quitter la fiche entre les
  // deux abandonnait l'alerte sans rien dire.
  testWidgets('quitter la fiche n’abandonne pas l’alerte demandée', (
    tester,
  ) async {
    final push = _Push();
    final alerts = _Alerts();
    Widget app(Widget home) => ProviderScope(
          overrides: [
            clubModuleEnabledProvider(ClubModule.liveMode)
                .overrideWithValue(true),
            pushSubscriptionsRepositoryProvider.overrideWithValue(push),
            matchLiveNotificationRepositoryProvider.overrideWithValue(alerts),
          ],
          child: MaterialApp(home: Scaffold(body: home)),
        );
    await tester.pumpWidget(
      app(const MatchLiveNotificationBell(matchId: 'm1', subscribed: false)),
    );
    await tester.tap(find.byType(MatchLiveNotificationBell));
    await tester.pump();
    await tester.pumpWidget(app(const Text('Calendrier')));
    push.gate.complete();
    await tester.pumpAndSettle();
    expect(alerts.sent, [('m1', true)]);
  });
}
