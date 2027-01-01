import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/ligne_de_rencontres.dart';

import '../../../../core/nuit/gestes_nuit.dart';

/// Les derniers matchs contre un adversaire : page du match et pronos.
void main() {
  MatchEncounter joue(DateTime jour, int chezEux, int nous) => MatchEncounter(
        ownScore: nous,
        opponentScore: chezEux,
        date: jour,
        id: '$jour',
        ownIsHome: false,
      );
  final cinq = [
    joue(DateTime.utc(2026, 3, 26, 12), 1, 10),
    joue(DateTime.utc(2025, 11, 27, 12), 0, 7),
    joue(DateTime.utc(2024, 12, 19, 12), 4, 4),
    joue(DateTime.utc(2024, 3, 21, 12), 1, 3),
    joue(DateTime.utc(2023, 12, 14, 12), 6, 3),
  ];
  const dates = ['26/03/26', '27/11/25', '19/12/24', '21/03/24', '14/12/23'];
  const scores = ['1 – 10', '0 – 7', '4 – 4', '1 – 3', '6 – 3'];

  Future<void> montre(WidgetTester t, double largeur,
      [double texte = 1]) async {
    await vraiePolice(t);
    t.view.physicalSize = Size(largeur, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp.router(
        builder: (context, page) => MediaQuery.withClampedTextScaling(
          minScaleFactor: texte,
          maxScaleFactor: texte,
          child: page!,
        ),
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              // La bulle laisse 10 points de chaque côté de la page.
              builder: (_, __) => Material(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(children: [LigneDeRencontres(cinq)]),
                ),
              ),
            ),
            GoRoute(
              path: '/matches/:id',
              builder: (_, __) => const Text('le match'),
            ),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('les cinq sur une seule ligne, sans rétrécir le texte',
      (t) async {
    for (final largeur in [320.0, 360.0, 393.0, 560.0]) {
      await montre(t, largeur);
      for (final ligne in [dates, scores]) {
        final places = [for (final x in ligne) t.getRect(find.text(x))];
        expect(places.map((r) => r.center.dy).toSet(), hasLength(1));
        for (final (i, x) in ligne.indexed) {
          final naturelle = t.getSize(find.text(x)).width;
          expect(places[i].width, moreOrLessEquals(naturelle), reason: x);
          if (i > 0) expect(places[i].left, greaterThan(places[i - 1].right));
        }
      }
    }
  });

  testWidgets('texte très agrandi : toujours une ligne, rien ne déborde',
      (t) async {
    await montre(t, 320, 1.6);
    for (final ligne in [dates, scores]) {
      final places = [for (final x in ligne) t.getRect(find.text(x))];
      expect(places.map((r) => r.center.dy).toSet(), hasLength(1));
      for (var i = 1; i < 5; i++) {
        expect(places[i].left, greaterThan(places[i - 1].right));
      }
    }
  });

  testWidgets('le mot du résultat n’est plus écrit, mais reste annoncé',
      (t) async {
    final lecteur = t.ensureSemantics();
    await montre(t, 393);
    for (final mot in ['Victoire', 'Nul', 'Défaite']) {
      expect(find.textContaining(mot), findsNothing);
    }
    for (final phrase in [
      r'26\smars\s2026, 1 – 10, Victoire',
      r'19\sdécembre\s2024, 4 – 4, Nul',
      r'14\sdécembre\s2023, 6 – 3, Défaite',
    ]) {
      expect(find.bySemanticsLabel(RegExp('^$phrase\$')), findsOneWidget);
    }
    lecteur.dispose();
  });

  testWidgets('toucher un match l’ouvre', (t) async {
    await montre(t, 393);
    await t.tap(find.text('4 – 4'));
    await t.pumpAndSettle();
    expect(find.text('le match'), findsOneWidget);
  });
}
