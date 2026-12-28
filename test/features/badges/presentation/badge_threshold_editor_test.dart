import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_threshold_editor.dart';

import '../../../core/nuit/gestes_nuit.dart';

/// Changer le seuil d'un badge : refusé tant que le nombre est vide, nul,
/// au-delà de 10 000 ou inchangé ; une valeur valide est envoyée une seule
/// fois ; un refus du serveur reste affiché sans fermer la fenêtre.
void main() {
  const badge = BadgeDef(
    code: 'buts_50',
    name: 'Canonnier',
    description: '',
    emoji: '⚽',
    imageUrl: null,
    color: null,
    family: 'buts',
    kind: 'tier',
    category: 'all_time',
    metric: 'goals',
    threshold: 50,
    sortOrder: 1,
  );

  late _FakeAdminRepository repository;

  Future<void> open(WidgetTester tester) async {
    repository = _FakeAdminRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [badgeAdminRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(body: BadgeThresholdEditorButton(badge: badge)),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('badge-threshold-edit')));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(
        find.byKey(const Key('badge-threshold-field')), text);
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('badge-threshold-save')));
    await tester.pumpAndSettle();
  }

  testWidgets('le bouton affiche le seuil actuel et la fenêtre le propose',
      (tester) async {
    await open(tester);
    expect(find.text('Nombre à atteindre'), findsWidgets);
    expect(ecrit(tester, 'Nombre à atteindre'), '50');
    // Valeur inchangée : rien à enregistrer.
    await save(tester);
    expect(repository.sent, isEmpty);
    expect(find.byKey(const Key('badge-threshold-field')), findsNothing);
  });

  testWidgets(
      'vide, zéro ou trop grand : rien n’est envoyé, et on dit pourquoi',
      (tester) async {
    await open(tester);
    // Les lettres sont filtrées à la saisie.
    for (final bad in ['', '0', '10001', 'abc']) {
      await type(tester, bad);
      await save(tester);
      expect(repository.sent, isEmpty, reason: '« $bad » doit être refusé');
      expect(find.text('Choisis un nombre à partir de 1.'), findsOneWidget);
    }
  });

  testWidgets('bornes acceptées : 1 et 10 000', (tester) async {
    for (final (ecrit, nombre) in [('1', 1), ('10000', 10000)]) {
      await open(tester);
      await type(tester, ecrit);
      await save(tester);
      expect(repository.sent, [('buts_50', nombre)]);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('le nombre reste entre les paliers voisins', (tester) async {
    repository = _FakeAdminRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [badgeAdminRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: BadgeThresholdEditorButton(badge: badge, min: 26, max: 99),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('badge-threshold-edit')));
    await tester.pumpAndSettle();
    for (final bad in ['25', '100']) {
      await type(tester, bad);
      await save(tester);
      expect(repository.sent, isEmpty);
      expect(find.text('Choisis un nombre entre 26 et 99.'), findsOneWidget);
    }
  });

  testWidgets('une valeur valide est envoyée une fois puis la fenêtre se ferme',
      (tester) async {
    await open(tester);
    await type(tester, '40');
    await tester.tap(find.byKey(const Key('badge-threshold-save')));
    await tester.pumpAndSettle();
    expect(repository.sent, [('buts_50', 40)]);
    expect(find.text('Nouveau nombre à atteindre : 40.'), findsOneWidget);
    expect(find.byKey(const Key('badge-threshold-field')), findsNothing);
  });

  testWidgets('refus du serveur : message affiché, fenêtre toujours ouverte',
      (tester) async {
    await open(tester);
    repository.failWith = Exception('badge threshold must stay between tiers');
    await type(tester, '40');
    await tester.tap(find.byKey(const Key('badge-threshold-save')));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsWidgets);
    expect(find.text('Nouveau nombre à atteindre : 40.'), findsNothing);
    expect(find.byKey(const Key('badge-threshold-field')), findsOneWidget);
    // Après l'échec, on peut réessayer.
    repository.failWith = null;
    await save(tester);
    expect(repository.sent, [('buts_50', 40)]);
  });

  // La liste des badges reste affichée dessous : sans relecture, elle gardait
  // l'ancien seuil.
  testWidgets('fenêtre fermée avant la réponse : la liste est relue quand même',
      (tester) async {
    var reads = 0;
    final answer = Completer<void>();
    repository = _FakeAdminRepository()..answer = answer.future;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          badgeAdminRepositoryProvider.overrideWithValue(repository),
          badgeCatalogProvider.overrideWith((ref) async {
            reads++;
            return const [badge];
          }),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(builder: (_, ref, __) {
              ref.watch(badgeCatalogProvider);
              return const BadgeThresholdEditorButton(badge: badge);
            }),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('badge-threshold-edit')));
    await tester.pumpAndSettle();
    await type(tester, '60');
    await tester.tap(find.byKey(const Key('badge-threshold-save')));
    await tester.pump();
    Navigator.of(
      tester.element(find.byKey(const Key('badge-threshold-field'))),
    ).pop();
    await tester.pumpAndSettle();
    expect(reads, 1);

    answer.complete();
    await tester.pumpAndSettle();
    expect(repository.sent, [('buts_50', 60)]);
    expect(reads, 2);
    expect(find.byKey(const Key('badge-threshold-edit')), findsOneWidget);
  });
}

class _FakeAdminRepository implements BadgeAdminRepository {
  final sent = <(String, int)>[];
  Object? failWith;
  Future<void>? answer;

  @override
  Future<int> updateBadgeThreshold({
    required String badgeCode,
    required int threshold,
  }) async {
    await answer;
    if (failWith != null) throw failWith!;
    sent.add((badgeCode, threshold));
    return threshold;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
