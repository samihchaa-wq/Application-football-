import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/club_management_page.dart';

void main() {
  Future<GoRouter> pumpPage(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const ClubManagementPage()),
        GoRoute(
          path: '/:rest(.*)',
          builder: (_, state) => Text('page ${state.uri.path}'),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminDashboardProvider.overrideWith(
            (ref) async => const AdminDashboardData(
              profiles: [],
              openSeasonId: 's1',
              seasons: [
                AdminSeasonItem(
                  id: 's1',
                  name: '2026-2027',
                  status: 'open',
                ),
              ],
            ),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('quatre bulles, la saison ouverte est lisible', (tester) async {
    await pumpPage(tester);
    for (final title in [
      'CLUB',
      'EFFECTIF ET SAISON',
      'ÉQUIPES ET STADES',
      'ABONNEMENT ET DONNÉES',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text('2026-2027'), findsOneWidget);
  });

  testWidgets('chaque ligne ouvre son écran', (tester) async {
    final routes = {
      'management-settings': '/admin/club',
      'management-kits': '/admin/club/maillots',
      'management-roster': '/admin',
      'management-season': '/admin/season',
      'management-history': '/admin/history',
      'management-teams': '/admin/stadiums',
      'management-venues': '/admin/stadiums?onglet=stades',
      'management-subscription': '/admin/abonnement',
      'management-license': '/admin/licence',
    };
    for (final entry in routes.entries) {
      final router = await pumpPage(tester);
      final row = find.byKey(Key(entry.key));
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('page ${entry.value.split('?').first}'), findsOneWidget,
          reason: entry.key);
      router.dispose();
    }
  });
}
