import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/main.dart';

/// Du logo de la page à la vraie appli.
void main() {
  Widget app(Future<void> Function() prepare) => BootstrapApp(
        prepare: prepare,
        app: const MaterialApp(home: Text('Accueil')),
      );

  testWidgets('le logo de la page laisse la place directement à l’appli',
      (tester) async {
    tester.binding.resetFirstFrameSent();
    final ready = Completer<void>();
    await tester.pumpWidget(app(() => ready.future));

    // Rien n'est envoyé à l'écran : le logo de la page y reste, au lieu d'une
    // première appli dessinée pour rien juste dessous.
    expect(tester.binding.sendFramesToEngine, isFalse);
    expect(find.byType(MaterialApp), findsNothing);

    ready.complete();
    await tester.pump();
    await tester.pump();
    expect(tester.binding.sendFramesToEngine, isTrue);
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('préparation ratée : on le dit, et « Réessayer » relance',
      (tester) async {
    tester.binding.resetFirstFrameSent();
    var tries = 0;
    final second = Completer<void>();
    await tester.pumpWidget(app(() async {
      tries++;
      if (tries == 1) throw StateError('réseau');
      await second.future;
    }));
    await tester.pump();
    await tester.pump();
    expect(tester.binding.sendFramesToEngine, isTrue);
    expect(find.text('Impossible de démarrer l’application'), findsOneWidget);

    await tester.tap(find.text('Réessayer'));
    await tester.pump();
    // Le logo de la page est parti : celui de l'appli le remplace.
    expect(find.byType(PfStartupProgressBar), findsOneWidget);

    second.complete();
    await tester.pump();
    await tester.pump();
    expect(tries, 2);
    expect(find.text('Accueil'), findsOneWidget);
  });
}
