import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'dart:async';

import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_pre_kickoff_page.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_match_finalization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/nuit/gestes_nuit.dart';

void main() {
  testWidgets(
    'le spectateur distingue une composition non publiée d’une panne Live',
    (tester) async {
      final empty = MatchLiveStateBundle.fromRpc({
        'match_id': 'match-1',
        'session_exists': false,
        'state': 'not_started',
        'planned_duration_minutes': 90,
        'events': const [],
        'substitute_counts': const <String, int>{},
        'lineup': null,
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            publishedMatchCompositionProvider('match-1')
                .overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: MatchLivePreKickoffSpectatorView(bundle: empty),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Composition non publiée.'), findsOneWidget);
      expect(find.text('La composition n’est pas encore prête.'), findsNothing);
    },
  );

  group('Tableau Blanc : préparation du coup d’envoi', () {
    testWidgets(
      'le dispositif se change avant le coup d’envoi',
      (tester) async {
        await _pump(tester, bundle: _bundle(fieldPlayers: 1));

        expect(find.text('Système'), findsOneWidget);
        // Sans ce menu, un mauvais dispositif ne se corrige qu'une fois le
        // match lancé.
        await tester.tap(find.byType(CaseSystemeNuit));
        await tester.pumpAndSettle();
        expect(dit('4-4-2'), findsWidgets);
      },
    );

    testWidgets('durée, dispositif, ajouter et retirer sont ensemble',
        (tester) async {
      await _pump(tester, bundle: _bundle(fieldPlayers: 1));

      final reglages = find.byKey(const ValueKey('live-pre-kickoff-controls'));
      for (final mot in ['Durée (min)', 'Système', 'Ajouter', 'Retirer']) {
        expect(
          find.descendant(of: reglages, matching: find.text(mot)),
          findsOneWidget,
          reason: mot,
        );
      }
    });

    testWidgets(
      'sans titulaire, le départ est refusé avant le match (pas après)',
      (tester) async {
        await _pump(tester, bundle: _bundle(fieldPlayers: 0));

        final start = find.text('Démarrer le match');
        await tester.ensureVisible(start);
        await tester.tap(start);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('live-start-no-starter-warning')),
          findsOneWidget,
        );
        expect(find.text('Démarrer sans titulaire'), findsNothing);
        expect(find.text('Démarrer'), findsNothing);
      },
    );

    testWidgets(
      'un spectateur voit la composition publiée avant le coup d’envoi',
      (tester) async {
        final published = _bundle(fieldPlayers: 1);
        final awaiting = MatchLiveStateBundle(
          session: published.session,
          lineup: null,
          events: const [],
          substituteCounts: const {},
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              publishedMatchCompositionProvider('match-1')
                  .overrideWith((ref) async => published.lineup),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: MatchLivePreKickoffSpectatorView(bundle: awaiting),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(JeuNuit), findsOneWidget);
        expect(find.text('Composition non publiée.'), findsNothing);
      },
    );

    testWidgets(
      'un spectateur ne voit ni dispositif ni bouton de démarrage',
      (tester) async {
        await _pump(
          tester,
          bundle: _bundle(fieldPlayers: 1),
          canEdit: false,
        );

        expect(find.text('Système'), findsNothing);
        expect(find.text('Ajouter'), findsNothing);
        expect(find.text('Retirer'), findsNothing);
        expect(find.text('Démarrer le match'), findsNothing);
      },
    );
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required MatchLiveStateBundle bundle,
  bool canEdit = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        matchLiveRepositoryProvider.overrideWithValue(
          _StubMatchLiveRepository(bundle),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MatchLivePreKickoffPage(
              matchId: 'match-1',
              bundle: bundle,
              canEdit: canEdit,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

MatchLiveStateBundle _bundle({required int fieldPlayers}) {
  return MatchLiveStateBundle.fromRpc({
    'match_id': 'match-1',
    'session_exists': true,
    'state': 'not_started',
    'planned_duration_minutes': 90,
    'half': 1,
    'elapsed_seconds': 0,
    'score_as_grinta': 0,
    'score_adverse': 0,
    'exported': false,
    'lineup_revision': 3,
    'events': const [],
    'substitute_counts': const <String, int>{},
    'lineup': {
      'match_id': 'match-1',
      'formation_code': '4-2-1-3',
      'status': 'draft',
      'version': 0,
      'has_unpublished_changes': true,
      'squad_size_exception_approved': false,
      'entries': [
        for (var index = 0; index < fieldPlayers; index += 1)
          {
            'participant_id': 'field-$index',
            'season_player_id': 'sp-field-$index',
            'display_name': 'Titulaire $index',
            'is_goalkeeper': index == 0,
            'zone': 'field',
            'x': .5,
            'y': .85,
            'sort_order': index,
            'availability_status': 'available',
            'convocation_status': 'convoked',
            'selection_status': 'starter',
          },
        {
          'participant_id': 'bench-0',
          'season_player_id': 'sp-bench-0',
          'display_name': 'Remplaçant',
          'is_goalkeeper': false,
          'zone': 'bench',
          'sort_order': 0,
          'availability_status': 'available',
          'convocation_status': 'convoked',
          'selection_status': 'substitute',
        },
      ],
    },
  });
}

/// Les écrans testés ici ne déclenchent aucun appel réseau au premier rendu :
/// ce dépôt renvoie toujours le même état et sert uniquement à satisfaire le
/// contrôleur Riverpod.
class _StubMatchLiveRepository implements MatchLiveRepository {
  _StubMatchLiveRepository(this._bundle);

  final MatchLiveStateBundle _bundle;

  @override
  Future<MatchLiveStateBundle> fetchLiveState(String matchId) async => _bundle;

  @override
  Stream<void> watchChanges(String matchId) => const Stream<void>.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #fetchAddPlayerOptions) {
      return Future<MatchLiveAddPlayerOptions>.value(
        MatchLiveAddPlayerOptions.fromRpc(const <String, dynamic>{}),
      );
    }
    if (invocation.memberName == #publishRecap) {
      return Future<SportMatchFinalization>.error(
        UnimplementedError('publishRecap'),
      );
    }
    return Future<MatchLiveStateBundle>.value(_bundle);
  }
}
