import 'dart:io';

import 'package:petit_filet/core/sync/resume_refresh_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('une courte absence ne recharge pas tout', () {
    expect(shouldFullyRefreshOnResume(const Duration(seconds: 20)), isFalse);
    expect(shouldFullyRefreshOnResume(const Duration(minutes: 29)), isFalse);
  });

  test('une longue absence ou une durée inconnue recharge tout', () {
    expect(shouldFullyRefreshOnResume(const Duration(minutes: 30)), isTrue);
    expect(shouldFullyRefreshOnResume(const Duration(hours: 5)), isTrue);
    expect(shouldFullyRefreshOnResume(null), isTrue);
  });

  test('le retour au premier plan relit toujours le signal et la cloche',
      () async {
    final app = await File('lib/app/app.dart').readAsString();
    final start = app.indexOf('void didChangeAppLifecycleState(');
    final policy = app.indexOf('shouldFullyRefreshOnResume(awayFor)', start);
    final reconnect = app.indexOf('_reconnect();', start);
    final full = app.indexOf(').refreshAll()', start);

    expect(start, isNonNegative);
    expect(reconnect, inInclusiveRange(start, policy));
    expect(full, greaterThan(policy));

    final body = app.indexOf('void _reconnect() {');
    final end = app.indexOf('  }', body);
    for (final provider in [
      'sharedDataSignalProvider',
      'unreadNotificationCountProvider',
    ]) {
      expect(
        app.indexOf('ref.invalidate($provider);', body),
        inInclusiveRange(body, end),
        reason: provider,
      );
    }
  });

  test('le retour du réseau relit tout ce qui a échoué pendant la coupure',
      () async {
    final app = await File('lib/app/app.dart').readAsString();
    final start = app.indexOf('(onlineStatusProvider, (previous, next) {');
    final end = app.indexOf('    });', start);
    expect(start, isNonNegative);
    expect(app.indexOf('_reconnect();', start), inInclusiveRange(start, end));
    expect(
      app.indexOf(').refreshAll()', start),
      inInclusiveRange(start, end),
    );
  });

  test('une simple perte de focus ne relit rien', () {
    expect(shouldRefreshOnResume(wasBackgrounded: false), isFalse);
    expect(shouldRefreshOnResume(wasBackgrounded: true), isTrue);
  });
}
