import 'package:petit_filet/features/matches/data/history_entry_repository.dart';
import 'package:petit_filet/features/matches/domain/history_import_batch.dart';
import 'package:petit_filet/features/matches/domain/history_match_draft.dart';
import 'package:petit_filet/features/matches/presentation/history_entry_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fait défiler la liste du formulaire jusqu'à [finder].
Future<void> reveal(
  WidgetTester tester,
  Finder finder, {
  bool up = false,
}) async {
  await tester.scrollUntilVisible(
    finder,
    up ? -200 : 200,
    scrollable: find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  late _FakeHistoryRepository repository;

  setUp(() => repository = _FakeHistoryRepository());

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    // Écran de téléphone.
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyEntryRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const HistoryEntryPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('petit téléphone, texte agrandi : le score reste dans son cadre',
      (tester) async {
    await pumpPage(tester, size: const Size(320, 568), textScale: 1.6);
    final score = find.byKey(const Key('history-score-for'));
    await reveal(tester, score);

    expect(tester.takeException(), isNull);
    final add = find.descendant(
      of: score,
      matching: find.byTooltip('Ajouter'),
    );
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: score, matching: find.text('1')),
      findsOneWidget,
    );
  });

  testWidgets('sans adversaire, rien n’est envoyé', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const Key('history-save')));
    await tester.pumpAndSettle();
    expect(repository.saved, isEmpty);
    expect(find.text('Indique le nom de l’adversaire.'), findsOneWidget);
  });

  testWidgets('quitter avec une saisie demande confirmation', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyEntryRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => const HistoryEntryPage()),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();

    // Rien saisi : le retour sort sans question.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Ouvrir'), findsOneWidget);

    // Une saisie : le retour demande confirmation, « Continuer » reste.
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('history-opponent')), 'FC Un');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans enregistrer\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Continuer la saisie'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-opponent')), findsOneWidget);
  });

  testWidgets('saisie rapide : deux matchs à la suite, même effectif',
      (tester) async {
    await pumpPage(tester);

    await tester.enterText(find.byKey(const Key('history-opponent')), 'FC Un');
    await tester.tap(find.byKey(const Key('history-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Valider'));
    await tester.pumpAndSettle();

    // Score 1-0 : le bouton doit être dégagé de la barre d'action
    // fixe en bas de l'écran sur un téléphone.
    final scorePlus = find.descendant(
      of: find.byKey(const Key('history-score-for')),
      matching: find.byIcon(Icons.add),
    );
    await reveal(tester, scorePlus);
    await tester.drag(find.byType(ListView).first, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(scorePlus);
    await tester.pumpAndSettle();

    await reveal(tester, find.byKey(const ValueKey('history-present-p-bruno')));
    await tester.tap(find.byKey(const ValueKey('history-present-p-bruno')));
    await tester.pumpAndSettle();

    await reveal(
      tester,
      find.byKey(const ValueKey('history-goals-plus-p-bruno')),
    );
    await tester.tap(find.byKey(const ValueKey('history-goals-plus-p-bruno')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('history-save-next')));
    await tester.pumpAndSettle();

    expect(repository.saved, hasLength(1));
    final first = repository.saved.single.toPayload();
    expect(first['opponent'], 'FC Un');
    expect(first['date'], '2026-06-30');
    expect(first['score_for'], 1);
    expect(first['scorers'], [
      {'name': 'Bruno Buteur', 'player_id': 'p-bruno', 'goals': 1},
    ]);

    // Le formulaire est prêt pour le suivant : adversaire vide, effectif gardé.
    await reveal(tester, find.byKey(const Key('history-saved-count')),
        up: true);
    final opponentField = tester.widget<TextField>(
      find.byKey(const Key('history-opponent')),
    );
    expect(opponentField.controller!.text, isEmpty);
    expect(find.byKey(const Key('history-saved-count')), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('history-opponent')), 'FC Deux');
    await tester.tap(find.byKey(const Key('history-save')));
    await tester.pumpAndSettle();

    expect(repository.saved, hasLength(2));
    final second = repository.saved.last.toPayload();
    expect(second['opponent'], 'FC Deux');
    // Une semaine après ne dépasse pas la date limite : même jour gardé.
    expect(second['date'], '2026-06-30');
    expect(second['present'], [
      {'name': 'Bruno Buteur', 'player_id': 'p-bruno'},
    ]);
    expect(second['scorers'], isEmpty);
  });
}

class _FakeHistoryRepository implements HistoryEntryRepository {
  final List<HistoryMatchDraft> saved = [];

  @override
  Future<HistoryEntryContext> fetchContext() async => HistoryEntryContext(
        lastAllowedDate: DateTime(2026, 6, 30),
        players: const [
          HistoryPlayer(
            playerId: 'p-alice',
            name: 'Alice Gardienne',
            displayName: 'Alice',
            isGoalkeeper: true,
          ),
          HistoryPlayer(
            playerId: 'p-bruno',
            name: 'Bruno Buteur',
            displayName: 'Bruno',
          ),
        ],
        opponents: const ['FC Un'],
      );

  @override
  Future<String> addMatch(HistoryMatchDraft draft) async {
    saved.add(draft);
    return 'match-${saved.length}';
  }

  @override
  Future<bool> deleteMatch(String matchId) async => true;

  @override
  Future<({int imported, int skipped})> importMatches(
    HistoryImportBatch batch,
    HistoryEntryContext context,
  ) async =>
      (imported: batch.count, skipped: 0);
}
