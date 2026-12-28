import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/features/matches/data/history_entry_repository.dart';
import 'package:petit_filet/features/matches/domain/history_import_batch.dart';
import 'package:petit_filet/features/matches/domain/history_match_draft.dart';
import 'package:petit_filet/features/matches/presentation/history_entry_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/nuit/gestes_nuit.dart';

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
    final score = compteur('Buts, ${ClubIdentity.name}');
    await tester.scrollUntilVisible(
      score,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.tap(plus(score));
    await tester.pumpAndSettle();
    expect(tester.widget<NuitCompteur>(score).valeur, 1);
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
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Ouvrir'), findsOneWidget);

    // Une saisie : le retour demande confirmation, « Rester » garde tout.
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await choisitAdversaire(tester, 'FC Un');
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans enregistrer\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Rester'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryEntryPage), findsOneWidget);
  });

  testWidgets('saisie rapide : deux matchs à la suite, même effectif',
      (tester) async {
    await pumpPage(tester);
    Future<void> touche(Finder quoi) async {
      await tester.ensureVisible(quoi);
      await tester.pumpAndSettle();
      await tester.tap(quoi);
      await tester.pumpAndSettle();
    }

    await choisitAdversaire(tester, 'FC Un');
    await tester.tap(choix('Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Choisir ').last);
    await tester.pumpAndSettle();

    // Score 1-0.
    await touche(plus(compteur('Buts, ${ClubIdentity.name}')));
    await touche(find.byKey(const ValueKey('history-present-p-bruno')));
    await touche(find.byKey(const ValueKey('history-goals-plus-p-bruno')));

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
    expect(find.textContaining('Match contre FC Un ajouté.'), findsOneWidget);
    expect(tester.widget<NuitChoix>(choix('Adversaire')).valeur, isEmpty);

    await choisitAdversaire(tester, 'FC Deux');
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
