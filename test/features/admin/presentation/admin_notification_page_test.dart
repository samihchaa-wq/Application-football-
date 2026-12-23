import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/admin_notification_page.dart';

class _FakeAdminRepository implements AdminRepository {
  final sent = <List<String>>[];

  @override
  Future<int> sendCustomNotification({
    required String title,
    required String body,
    required List<String> profileIds,
  }) async {
    sent.add(profileIds);
    return profileIds.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AdminProfileItem _profile(String id, String first, {String role = 'joueur'}) =>
    AdminProfileItem(
      id: id,
      firstName: first,
      lastName: 'Test',
      surnom: '',
      username: first.toLowerCase(),
      passwordSet: true,
      role: role,
      status: 'active',
    );

Future<_FakeAdminRepository> _pump(WidgetTester tester) async {
  final repository = _FakeAdminRepository();
  tester.view
    ..physicalSize = const Size(390, 1800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminRepositoryProvider.overrideWithValue(repository),
        adminDashboardProvider.overrideWith(
          (ref) async => AdminDashboardData(
            profiles: [
              _profile('a', 'Samih', role: 'admin'),
              _profile('b', 'Karim'),
              _profile('c', 'Maxime'),
            ],
            seasons: const [],
            openSeasonId: null,
          ),
        ),
      ],
      child: const MaterialApp(home: AdminNotificationPage()),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  testWidgets('deux bulles : message puis destinataires', (tester) async {
    await _pump(tester);
    expect(find.text('MESSAGE'), findsOneWidget);
    expect(find.text('DESTINATAIRES (0)'), findsOneWidget);
    expect(find.text('Karim Test'), findsOneWidget);
  });

  testWidgets('un message écrit ne se perd pas sans prévenir', (tester) async {
    await _pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Message'), 'Repas');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans envoyer\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Continuer la saisie'));
    await tester.pumpAndSettle();
    expect(find.text('Repas'), findsOneWidget);
  });

  testWidgets('les raccourcis choisissent tout le monde, les admins, personne',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('notification-select-all')));
    await tester.pump();
    expect(find.text('DESTINATAIRES (3)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('notification-select-admins')));
    await tester.pump();
    expect(find.text('DESTINATAIRES (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('notification-select-none')));
    await tester.pump();
    expect(find.text('DESTINATAIRES (0)'), findsOneWidget);
  });

  testWidgets('envoi aux admins après confirmation', (tester) async {
    final repository = await _pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Titre'), 'Match');
    await tester.enterText(
      find.widgetWithText(TextField, 'Message'),
      'Rendez-vous à 19 h.',
    );
    await tester.tap(find.byKey(const Key('notification-select-admins')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('notification-send')));
    await tester.tap(find.byKey(const Key('notification-send')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Envoyer').last);
    await tester.pumpAndSettle();

    expect(repository.sent, [
      ['a'],
    ]);
    expect(find.textContaining('Envoi lancé pour 1 personne'), findsOneWidget);
  });
}
