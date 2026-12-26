import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/historical_match_detail_repository.dart';
import 'package:petit_filet/features/matches/data/history_entry_repository.dart';
import 'package:petit_filet/features/matches/data/history_file_picker.dart';
import 'package:petit_filet/features/matches/domain/history_import_batch.dart';
import 'package:petit_filet/features/matches/domain/history_match_draft.dart';
import 'package:petit_filet/features/matches/presentation/historical_match_detail_page.dart';
import 'package:petit_filet/features/matches/presentation/history_entry_page.dart';
import 'package:petit_filet/features/matches/presentation/history_import_page.dart';

import 'photo_outils.dart';

const _noms = [
  'Adam',
  'Aurélien',
  'Baptiste',
  'Corentin',
  'Driss',
  'Gaël',
  'Hugo',
  'Karim',
  'Margaux',
  'Pierre-Emmanuel',
  'Rayan',
  'Samba',
  'Théo',
  'Thomas Pe.',
  'Thomas Ra.',
  'Yanis',
];

class _Depot implements HistoryEntryRepository {
  final envoye = <Map<String, dynamic>>[];
  int importes = 0;
  bool panne = false;

  @override
  Future<HistoryEntryContext> fetchContext() async {
    if (panne) throw StateError('réseau');
    return HistoryEntryContext(
      lastAllowedDate: DateTime(2026, 12, 23),
      players: [
        for (final n in _noms)
          HistoryPlayer(playerId: 'p-$n', name: n, displayName: n),
      ],
      opponents: const ['AS Montcornu', 'FC Pont-Merlan'],
    );
  }

  @override
  Future<String> addMatch(HistoryMatchDraft draft) async {
    envoye.add(draft.toPayload());
    return 'm${envoye.length}';
  }

  @override
  Future<bool> deleteMatch(String matchId) async {
    supprimes.add(matchId);
    return true;
  }

  final supprimes = <String>[];

  @override
  Future<({int imported, int skipped})> importMatches(
    HistoryImportBatch batch,
    HistoryEntryContext context,
  ) async {
    importes = batch.count;
    return (imported: batch.count, skipped: 0);
  }
}

String _fichier(int n) => jsonEncode({
      'format': 'petit-filet-historique',
      'version': 1,
      'matches': [
        for (var i = 0; i < n; i++)
          {
            'date': DateTime(2024, 9, 12 + 7 * i)
                .toIso8601String()
                .substring(0, 10),
            'opponent': i.isEven ? 'AS Montcornu' : 'FC Pont-Merlan',
            'score_for': i % 4,
            'score_against': 1,
          },
      ],
    });

void main() {
  late _Depot depot;

  Future<void> ouvre(
    WidgetTester t,
    Widget page, {
    double hauteur = 845,
    bool panne = false,
  }) async {
    telephone(t, hauteur);
    depot = _Depot()..panne = panne;
    await t.pumpWidget(
      appli(
        page,
        onglet: 1,
        reglages: [historyEntryRepositoryProvider.overrideWithValue(depot)],
      ),
    );
    await attends(t);
  }

  Future<void> touche(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(f);
    await attends(t);
  }

  photographie('un match passé, du début à la fin', (t) async {
    await ouvre(t, const HistoryEntryPage());
    await photo(t, 'passe');
    if (!nouveau) return;

    await t.tap(find.byKey(const Key('history-save')));
    await attends(t);
    expect(
      find.text('Indique le nom de l’adversaire.').hitTestable(),
      findsOneWidget,
    );
    await touche(t, find.text('Adversaire').first);
    await t.tap(find.text('AS Montcornu'));
    await attends(t);
    await t.tap(find.byKey(const Key('history-save')));
    await attends(t);
    expect(
      find.text('Indique la date du match.').hitTestable(),
      findsOneWidget,
    );
    await photo(t, 'passe-oubli');
    expect(depot.envoye, isEmpty);
    await touche(t, find.text('Date'));
    expect(find.text('Quand s’est joué ce match\u00A0?'), findsOneWidget);
    await t.tap(find.text('Choisir le 23 décembre'));
    await attends(t);

    // Les buteurs n'apparaissent qu'avec un but marqué.
    expect(find.textContaining('Buteurs'), findsNothing);
    final plus = find.bySemanticsLabel(RegExp('^Plus, Buts')).first;
    await touche(t, plus);
    await touche(t, plus);
    expect(find.text('Buteurs, 0 sur 2'), findsOneWidget);
    await touche(t, find.byKey(const ValueKey('history-present-p-Adam')));
    await touche(t, find.byKey(const ValueKey('history-present-p-Hugo')));
    expect(find.text('Joueurs présents, 2'), findsOneWidget);
    await photo(t, 'passe-presents');

    // Un ancien joueur : le doublon est refusé.
    await touche(t, find.text('Ancien joueur'));
    await t.tap(find.text('Ajouter'));
    await attends(t);
    expect(find.text('Écris son prénom et son nom.'), findsOneWidget);
    await t.enterText(
      find.byKey(const Key('history-former-player-name')),
      'Léo Ancien',
    );
    await photo(t, 'passe-ancien');
    await t.tap(find.text('Ajouter'));
    await attends(t);
    await touche(t, find.text('Ancien joueur'));
    await t.enterText(
      find.byKey(const Key('history-former-player-name')),
      'léo  ancien',
    );
    await t.tap(find.text('Ajouter'));
    await attends(t);
    expect(find.text('Ce joueur est déjà dans la liste.'), findsOneWidget);
    await t.tap(find.text('Annuler'));
    await attends(t);

    final but = find.byKey(const ValueKey('history-goals-plus-p-Hugo'));
    await touche(t, but);
    await touche(t, but);
    await touche(t, but);
    expect(find.text('Buteurs, 2 sur 2'), findsOneWidget);
    await photo(t, 'passe-buteurs');
    await touche(t, find.byKey(const ValueKey('history-motm-p-Adam')));

    await touche(t, find.text('Composition, facultatif'));
    await touche(t, find.text('Dispositif'));
    await photo(t, 'passe-dispositif');
    await t.tap(find.text('4-3-3 offensif').last);
    await attends(t);
    await touche(t, find.text('Gardien'));
    await t.tap(find.text('Adam').last);
    await attends(t);
    await photo(t, 'passe-compo');

    await t.tap(find.byKey(const Key('history-save-next')));
    await attends(t);
    final m = depot.envoye.single;
    expect(m['opponent'], 'AS Montcornu');
    expect(m['date'], '2026-12-23');
    expect(m['score_for'], 2);
    expect(m['formation'], '4-3-3 offensif');
    expect((m['starters'] as List).single['position_code'], 'GB');
    expect(m['bench'], hasLength(2));
    expect((m['scorers'] as List).single['goals'], 2);
    expect(m['motm'], [
      {'name': 'Adam', 'player_id': 'p-Adam'},
    ]);
    expect(find.textContaining('mêmes joueurs'), findsOneWidget);
    expect(find.text('Joueurs présents, 3'), findsOneWidget);
    await photo(t, 'passe-suivant');
  });

  photographie('match passé : tout l’écran, puis sans réseau', (t) async {
    await ouvre(t, const HistoryEntryPage(), hauteur: 1700);
    await photo(t, 'passe-long');
    await t.pumpWidget(const SizedBox());
    await ouvre(t, const HistoryEntryPage(), panne: true);
    if (nouveau) expect(find.text('Chargement impossible'), findsOneWidget);
    await photo(t, 'passe-panne');
  });

  photographie('importer l’historique', (t) async {
    var contenu = 'pas un fichier';
    await ouvre(
      t,
      HistoryImportPage(
        choisit: () async => HistorySelectedFile('matchs.json', contenu),
      ),
    );
    await photo(t, 'importer');
    if (!nouveau) return;
    await t.tap(find.text('Choisir le fichier'));
    await attends(t);
    expect(
      find.textContaining('Ce fichier n’a pas la bonne forme.'),
      findsOneWidget,
    );
    await photo(t, 'importer-faux');
    contenu = _fichier(42);
    await touche(t, find.text('Choisir le fichier'));
    await photo(t, 'importer-lu');
    expect(find.textContaining('Et 22 autres.'), findsOneWidget);
    await t.tap(find.text('Importer 42 matchs'));
    await attends(t);
    expect(depot.importes, 42);
    expect(find.text('42 matchs importés, 0 déjà présent.'), findsOneWidget);
    expect(find.text('3. Vérifier avant d’importer'), findsNothing);
  });

  photographie('un match archivé', (t) async {
    telephone(t);
    depot = _Depot();
    await t.pumpWidget(
      appli(
        const HistoricalMatchDetailPage(matchId: 'h1'),
        onglet: 1,
        reglages: [
          historyEntryRepositoryProvider.overrideWithValue(depot),
          isAdminViewProvider.overrideWithValue(true),
          allHistoricalMatchesProvider.overrideWith(
            (ref) => Stream.value([
              HistoricalMatchResult(
                id: 'h1',
                date: DateTime(2020, 5, 3),
                opponentName: 'AS Montcornu',
                ownScore: 2,
                opponentScore: 1,
                isHome: true,
                matchType: 'championnat',
              ),
            ]),
          ),
          historicalMatchDetailProvider('h1').overrideWith(
            (ref) async => const HistoricalMatchDetail(
              formation: null,
              fieldPlayers: [],
              benchPlayers: [],
              presentNames: ['Adam', 'Hugo'],
              scorers: [],
              motmNames: [],
            ),
          ),
        ],
      ),
    );
    await attends(t);
    await photo(t, 'archive');
    if (!nouveau) return;
    await touche(t, find.byKey(const Key('historical-match-delete')));
    expect(depot.supprimes, isEmpty);
    await t.tap(find.text('Supprimer le match').last);
    await attends(t);
    expect(depot.supprimes, ['h1']);
  });
}
