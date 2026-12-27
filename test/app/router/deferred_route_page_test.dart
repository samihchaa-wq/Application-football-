import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/app/router/deferred_route_page.dart';

void main() {
  Future<void> open(
    WidgetTester tester, {
    required Future<void> Function() load,
    required Future<String> Function() applyUpdate,
  }) =>
      tester.pumpWidget(
        MaterialApp(
          home: DeferredRoutePage(
            load: load,
            applyUpdate: applyUpdate,
            builder: (_) => const Text('Écran chargé'),
          ),
        ),
      );

  testWidgets('écran chargé : aucune mise à jour demandée', (tester) async {
    var updates = 0;
    await open(
      tester,
      load: () async {},
      applyUpdate: () async {
        updates++;
        return 'current';
      },
    );
    await tester.pump();
    expect(find.text('Écran chargé'), findsOneWidget);
    expect(updates, 0);
  });

  testWidgets('code déjà là : l’écran est là dès la première image',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DeferredRoutePage(
          ready: true,
          load: () async {},
          builder: (_) => const Text('Écran chargé'),
        ),
      ),
    );
    expect(find.text('Écran chargé'), findsOneWidget);
  });

  testWidgets('nouvelle version publiée : elle s’installe, sans erreur',
      (tester) async {
    await open(
      tester,
      load: () async => throw StateError('morceau d’une autre version'),
      applyUpdate: () async => 'applying',
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Écran indisponible'), findsNothing);

    // Rechargement resté sans effet : on ne laisse pas un écran vide.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('Écran indisponible'), findsOneWidget);
  });

  testWidgets('hors ligne : l’erreur s’affiche et Réessayer recharge l’écran',
      (tester) async {
    var online = false;
    await open(
      tester,
      load: () async => online ? null : throw StateError('hors ligne'),
      applyUpdate: () async => 'offline',
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Écran indisponible'), findsOneWidget);

    online = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Écran chargé'), findsOneWidget);
  });
}
