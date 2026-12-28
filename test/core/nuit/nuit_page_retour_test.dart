import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

void main() {
  Future<GoRouter> ouvre(WidgetTester t, String depart) async {
    final router = GoRouter(
      initialLocation: depart,
      routes: [
        GoRoute(path: '/accueil', builder: (_, __) => const Text('Accueil')),
        GoRoute(path: '/matches', builder: (_, __) => const Text('Matchs')),
        GoRoute(
          path: '/fiche',
          builder: (_, __) => const NuitPage(titre: 'Fiche'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(MaterialApp.router(routerConfig: router));
    await t.pumpAndSettle();
    return router;
  }

  testWidgets('la flèche ramène à l’écran d’où l’on vient', (t) async {
    final router = await ouvre(t, '/matches');
    router.push('/fiche');
    await t.pumpAndSettle();
    expect(find.text('Fiche'), findsOneWidget);

    await t.tap(find.byTooltip('Retour'));
    await t.pumpAndSettle();
    expect(find.text('Matchs'), findsOneWidget);
  });

  testWidgets('sans écran précédent, la flèche ramène à l’accueil', (t) async {
    await ouvre(t, '/fiche');
    await t.tap(find.byTooltip('Retour'));
    await t.pumpAndSettle();
    expect(find.text('Accueil'), findsOneWidget);
  });
}
