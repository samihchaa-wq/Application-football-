import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/matches/domain/convocation_launch.dart';
import 'package:petit_filet/features/matches/presentation/widgets/convocation_launch_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Point 13 de l'audit : une ouverture automatique déjà passée ne doit pas
/// être affichée comme une date à venir.
void main() {
  final now = DateTime(2026, 11, 25, 10);

  // L'année ne s'affiche que si ce n'est pas celle en cours : l'appli se croit
  // le même jour que l'essai.
  setUp(() {
    final la = DateTime.now();
    ServerClock.calibrate(serverNow: now, sentAt: la, receivedAt: la);
  });
  tearDown(ServerClock.reset);

  Future<void> pump(WidgetTester tester, DateTime kickoffAt) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConvocationLaunchPicker(
            kickoffAt: kickoffAt,
            mode: ConvocationLaunchMode.automatic,
            customAt: null,
            now: now,
            onModeChanged: (_) {},
            onCustomAtChanged: (_) {},
          ),
        ),
      ),
    );
  }

  testWidgets('match dans 3 jours : ouverture immédiate annoncée',
      (tester) async {
    await pump(tester, DateTime(2026, 11, 28, 21));

    expect(
      find.textContaining(RegExp('déjà passé.*22.novembre')),
      findsOneWidget,
    );
    expect(
      find.textContaining('les disponibilités s’ouvrent tout de suite'),
      findsOneWidget,
    );
  });

  testWidgets('match dans 10 jours : date d’ouverture à venir', (tester) async {
    await pump(tester, DateTime(2026, 12, 5, 21));

    expect(
      find.textContaining(RegExp('Ouverture dimanche.29.novembre à.12h00')),
      findsOneWidget,
    );
    expect(find.textContaining('déjà passé'), findsNothing);
    expect(
      find.textContaining('La composition et les pronostics ouvrent aussi.'),
      findsOneWidget,
    );
  });

  testWidgets('match sans pronostics : le texte n’en promet pas',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConvocationLaunchPicker(
            kickoffAt: DateTime(2026, 12, 5, 21),
            now: DateTime(2026, 11, 25, 12),
            mode: ConvocationLaunchMode.automatic,
            customAt: null,
            onModeChanged: (_) {},
            onCustomAtChanged: (_) {},
            opensPredictions: false,
          ),
        ),
      ),
    );
    expect(find.textContaining('La composition ouvre aussi.'), findsOneWidget);
    expect(find.textContaining('pronostics'), findsNothing);
  });
}
