import 'dart:async';

import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Inbox implements NotificationInboxRepository {
  final List<(List<String>, String?)> marked = [];

  /// Réponse du serveur retenue, comme sur un réseau lent.
  Completer<void>? gate;

  @override
  Future<List<NotificationHistoryEntry>> fetchHistory() async => const [];
  @override
  Future<int> unreadCount() async => 0;
  @override
  Future<int> markAllRead() async => 0;
  @override
  Future<void> delete(int id) async {}
  @override
  Future<int> deleteAll() async => 0;
  @override
  Future<int> markReadFor(List<String> kinds, {String? matchId}) async {
    marked.add((kinds, matchId));
    await gate?.future;
    return 1;
  }
}

void main() {
  test('chaque onglet de la fiche annonce ses propres types', () {
    expect(
      notificationKindsForMatchSection('info'),
      containsAll([
        'match_rescheduled_time',
        'match_address_changed',
        'match_jersey_changed',
        'match_meeting_changed',
        'match_location_changed',
      ]),
    );
    expect(
      notificationKindsForMatchSection('composition'),
      ['composition_published'],
    );
    expect(
      notificationKindsForMatchSection('effectif'),
      ['convocation_promoted', 'convocation_demoted'],
    );
    expect(notificationKindsForMatchSection('prediction'), ['prediction_j5']);
    expect(notificationKindsForMatchSection('inconnu'), isEmpty);
  });

  testWidgets('arriver sur l’écran marque ses notifications lues', (
    tester,
  ) async {
    final inbox = _Inbox();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationInboxRepositoryProvider.overrideWithValue(inbox)
        ],
        child: const MaterialApp(
          home: NotificationSeenMarker(
            matchId: 'm1',
            kinds: ['composition_published'],
            child: Text('écran'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('écran'), findsOneWidget);
    expect(inbox.marked, hasLength(1));
    expect(inbox.marked.single.$1, ['composition_published']);
    expect(inbox.marked.single.$2, 'm1');
  });

  testWidgets('quitter l’écran avant la réponse met la cloche à jour', (
    tester,
  ) async {
    final inbox = _Inbox();
    final gate = inbox.gate = Completer<void>();
    var counts = 0;
    Widget app(Widget home) => ProviderScope(
          overrides: [
            notificationInboxRepositoryProvider.overrideWithValue(inbox),
            unreadNotificationCountProvider.overrideWith((ref) async {
              counts += 1;
              return 0;
            }),
          ],
          child: MaterialApp(
            home: Column(
              children: [
                Consumer(
                  builder: (_, ref, __) {
                    ref.watch(unreadNotificationCountProvider);
                    return const SizedBox.shrink();
                  },
                ),
                home,
              ],
            ),
          ),
        );
    await tester.pumpWidget(
      app(
        const NotificationSeenMarker(
          matchId: 'm1',
          kinds: ['composition_published'],
          child: Text('écran'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(counts, 1);
    await tester.pumpWidget(app(const Text('ailleurs')));
    gate.complete();
    await tester.pumpAndSettle();
    expect(counts, 2);
  });

  testWidgets('sans type, rien n’est demandé au serveur', (tester) async {
    final inbox = _Inbox();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationInboxRepositoryProvider.overrideWithValue(inbox)
        ],
        child: const MaterialApp(
          home: NotificationSeenMarker(kinds: [], child: Text('écran')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(inbox.marked, isEmpty);
  });
}
