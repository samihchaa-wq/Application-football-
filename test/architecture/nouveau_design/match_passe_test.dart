import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/club_time.dart';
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

import 'accueil_outils.dart' show onEst;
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
      opponents: const [
        'AS Montcornu',
        'FC Pont-Merlan',
        'Olympique de Saint-Aubin-les-Tilleuls',
        'Racing Corvenoire',
        'US Brèvecombe',
      ],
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

const _lus = [
  ('AS Montcornu', 2, 1),
  ('FC Pont-Merlan', 0, 0),
  ('Olympique de Saint-Aubin-les-Tilleuls', 1, 3),
  ('Racing Corvenoire', 4, 2),
];

String _fichier(int n) => jsonEncode({
      'format': 'petit-filet-historique',
      'version': 1,
      'matches': [
        for (var i = 0; i < n; i++)
          {
            'date': DateTime(2024, 9, 12 + 7 * i)
                .toIso8601String()
                .substring(0, 10),
            'opponent': _lus[i % 4].$1,
            'score_for': _lus[i % 4].$2,
            'score_against': _lus[i % 4].$3,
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
    onEst(ClubTime.fromWallClock(DateTime(2026, 12, 24, 10)));
    telephone(t, hauteur);
    depot = _Depot()..panne = panne;
    await t.pumpWidget(
      appli(
        page,
        onglet: 0,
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
    // Aucun jour choisi d'avance.
    expect(find.text('Choisis un jour'), findsOneWidget);
    await t.tap(find.text('Choisis un jour'));
    await attends(t);
    expect(find.text('Quand s’est joué ce match\u00A0?'), findsOneWidget);
    await t.tap(find.text('23'));
    await attends(t);
    await t.tap(find.text('Choisir le 23 décembre'));
    await attends(t);
    expect(find.text('Mercredi 23\u00A0décembre'), findsOneWidget);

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

  photographie('présents, buteurs, homme du match, composition', (t) async {
    await ouvre(t, const HistoryEntryPage(), hauteur: 2400);
    await touche(t, find.text('Adversaire').first);
    await t.tap(find.text('AS Montcornu'));
    await attends(t);
    await touche(t, find.text('Date'));
    await photo(t, 'passe-jour');
    for (var i = 0; i < 19; i++) {
      await t.tap(find.bySemanticsLabel('Mois d’avant'));
      await attends(t);
    }
    await t.tap(find.text('18').last);
    await attends(t);
    await t.tap(find.textContaining('Choisir le 18'));
    await attends(t);
    expect(find.text('Dimanche 18\u00A0mai\u00A02025'), findsOneWidget);
    await touche(t, find.text('Extérieur'));
    for (final (i, n) in [(0, 3), (1, 1)]) {
      for (var k = 0; k < n; k++) {
        await touche(t, find.bySemanticsLabel(RegExp('^Plus, Buts')).at(i));
      }
    }
    for (final n in _noms) {
      if (['Driss', 'Samba', 'Théo'].contains(n)) continue;
      await touche(t, find.byKey(ValueKey('history-present-p-$n')));
    }
    for (final n in ['Karim', 'Karim', 'Rayan']) {
      await touche(t, find.byKey(ValueKey('history-goals-plus-p-$n')));
    }
    expect(find.text('Buteurs, 3 sur 3'), findsOneWidget);
    await touche(t, find.byKey(const ValueKey('history-motm-p-Karim')));
    await photo(t, 'passe-rempli');
    await touche(t, find.text('Composition, facultatif'));
    await touche(t, find.text('Dispositif'));
    await t.tap(find.text('4-3-3 défensif').last);
    await attends(t);
    for (final (poste, n) in [('Gardien', 'Yanis'), ('Buteur', 'Karim')]) {
      await touche(t, find.text(poste));
      if (n == 'Yanis') await photo(t, 'passe-poste');
      await t.tap(find.text(n).last);
      await attends(t);
    }
    await photo(t, 'passe-compo-remplie');
  });

  photographie('match passé : tout l’écran, puis sans réseau', (t) async {
    await ouvre(t, const HistoryEntryPage(), hauteur: 1700);
    await photo(t, 'passe-long');
    await t.pumpWidget(const SizedBox());
    await ouvre(t, const HistoryEntryPage(), panne: true);
    expect(find.text('Chargement impossible'), findsOneWidget);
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

    await touche(t, find.text('Choisir le fichier'));
    await attends(t);
    expect(
      find.textContaining('Le fichier JSON est illisible.'),
      findsOneWidget,
    );
    await photo(t, 'importer-faux');
    contenu = _fichier(42);
    await touche(t, find.text('Choisir le fichier'));
    await photo(t, 'importer-lu');
    expect(find.text('Page 1 sur 3'), findsOneWidget);
    await touche(t, find.byTooltip('Matchs suivants'));
    await touche(t, find.byTooltip('Matchs suivants'));
    expect(find.text('Page 3 sur 3'), findsOneWidget);
    expect(depot.importes, 0);
    await touche(t, find.byTooltip('Matchs précédents'));
    expect(find.text('Page 2 sur 3'), findsOneWidget);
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

    await touche(t, find.byKey(const Key('historical-match-delete')));
    expect(depot.supprimes, isEmpty);
    await t.tap(find.text('Supprimer le match').last);
    await attends(t);
    expect(depot.supprimes, ['h1']);
  });
}
