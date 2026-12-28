import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/matches/presentation/widgets/season_required_dialog.dart';

import '../../../../core/nuit/gestes_nuit.dart';

void main() {
  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, _) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => showSeasonRequiredDialog(context),
                      child: const Text('Ajouter'),
                    ),
                  ),
                ),
              ),
              GoRoute(
                path: '/admin/season',
                builder: (_, __) => const Scaffold(body: Text('Saison')),
              ),
            ],
          ),
        ),
      );

  testWidgets('le bouton mène à la création de la saison', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    expect(find.text('Crée d’abord la saison'), findsOneWidget);

    await tester.tap(bouton('Créer la saison'));
    await tester.pumpAndSettle();
    expect(find.text('Saison'), findsOneWidget);
  });

  testWidgets('« Plus tard » ferme la fenêtre sans quitter l’écran', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(find.text('Crée d’abord la saison'), findsNothing);
    expect(find.text('Ajouter'), findsOneWidget);
  });
}
