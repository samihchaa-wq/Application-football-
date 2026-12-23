import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/connection_lost_banner.dart';

void main() {
  testWidgets('« Réessayer » dit que le réseau manque toujours', (
    tester,
  ) async {
    final answers = [Completer<bool>(), Completer<bool>()];
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ConnectionLostBanner(onRetry: () => answers[calls++].future),
      ),
    );
    expect(find.textContaining('peuvent être obsolètes'), findsOneWidget);

    await tester.tap(find.text('Réessayer'));
    await tester.pump();
    // Essai en cours : un second appui ne relance rien.
    await tester.tap(find.text('Essai…'));
    expect(calls, 1);

    answers.first.complete(false);
    await tester.pumpAndSettle();
    expect(find.textContaining('Toujours pas de réseau'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });
}
