import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/motm_vote_sheet.dart';

Map<String, dynamic> _candidate(
  String id,
  String name, {
  bool canChoose = true,
  bool isSelf = false,
  bool isGuest = false,
  int? votes,
  bool isWinner = false,
}) =>
    {
      'participant_id': id,
      'display_name': name,
      'is_guest': isGuest,
      'is_self': isSelf,
      'can_choose': canChoose,
      'votes_count': votes,
      'is_winner': isWinner,
    };

Map<String, dynamic> _vote({
  String state = 'open',
  bool hasVoted = false,
  bool eligible = true,
  List<Map<String, dynamic>>? candidates,
}) =>
    {
      'match_id': 'm1',
      'opponent_name': 'FC Adverse',
      'state': state,
      'has_voted': hasVoted,
      'is_eligible_voter': eligible,
      'can_vote': eligible && !hasVoted,
      'candidates': candidates ??
          [
            _candidate('p-moi', 'Moi', canChoose: false, isSelf: true),
            _candidate('p-ami', 'Ami'),
            _candidate('p-invite', 'Invité', isGuest: true),
          ],
    };

/// Feuille « Homme du match » : on touche un nom, une seule confirmation, un
/// vote définitif ; les résultats n'apparaissent qu'après la clôture.
void main() {
  late _FakeRepository repo;

  Future<void> pumpSheet(
    WidgetTester tester,
    Map<String, dynamic>? vote,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repo = _FakeRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sportMotmVoteProvider('m1').overrideWith(
            (ref) async => vote == null ? null : SportMotmVote.fromJson(vote),
          ),
          sportMotmVoteRepositoryProvider.overrideWithValue(repo),
          publishedMatchCompositionProvider('m1').overrideWith(
            (ref) async => null,
          ),
          matchDetailsProvider('m1').overrideWith(
            (ref) => Completer<MatchDetailsData>().future,
          ),
        ],
        child: const MaterialApp(home: _Opener()),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
  }

  Finder confirmButton() => find.widgetWithText(NuitBouton, 'Voter');

  testWidgets('avant l’ouverture : aucun vote possible', (tester) async {
    await pumpSheet(tester, null);
    expect(find.textContaining('s’ouvre'), findsOneWidget);
  });

  testWidgets('scrutin en préparation : pas de candidats', (tester) async {
    await pumpSheet(tester, _vote(state: 'draft'));
    expect(find.text('Ami'), findsNothing);
  });

  testWidgets('les candidats non choisissables n’apparaissent pas',
      (tester) async {
    await pumpSheet(tester, _vote());
    expect(find.text('Ami'), findsOneWidget);
    expect(find.text('Invité'), findsWidgets);
    expect(find.text('Moi'), findsNothing);
  });

  testWidgets('la liste suit l’ordre alphabétique', (tester) async {
    await pumpSheet(
      tester,
      _vote(candidates: [
        _candidate('a', 'Hugo Me.'),
        _candidate('b', 'Zoé'),
        _candidate('c', 'Hugo Ma.'),
        _candidate('d', 'Éloi'),
      ]),
    );
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Éloi'), lessThan(top('Hugo Ma.')));
    expect(top('Hugo Ma.'), lessThan(top('Hugo Me.')));
    expect(top('Hugo Me.'), lessThan(top('Zoé')));
  });

  testWidgets('annuler la confirmation n’envoie aucun vote', (tester) async {
    await pumpSheet(tester, _vote());
    await tester.tap(find.text('Ami'));
    await tester.pumpAndSettle();
    expect(find.text('Voter pour Ami\u00A0?'), findsOneWidget);

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(repo.casts, isEmpty);
  });

  testWidgets('une seule confirmation, un seul vote, la feuille se ferme',
      (tester) async {
    await pumpSheet(tester, _vote());
    await tester.tap(find.text('Ami'));
    await tester.pumpAndSettle();
    await tester.tap(confirmButton());
    await tester.pumpAndSettle();

    expect(repo.casts, [('m1', 'p-ami')]);
    expect(find.text('Vote enregistré.'), findsOneWidget);
    expect(find.byType(MotmVoteSheet), findsNothing);
  });

  testWidgets('pendant l’envoi, un second toucher ne vote pas deux fois',
      (tester) async {
    await pumpSheet(tester, _vote());
    repo.gate = Completer<void>();
    await tester.tap(find.text('Ami'));
    await tester.pumpAndSettle();
    await tester.tap(confirmButton());
    await tester.pump();
    await tester.tap(confirmButton(), warnIfMissed: false);
    await tester.pump();
    repo.gate!.complete();
    await tester.pumpAndSettle();
    expect(repo.casts, hasLength(1));
  });

  testWidgets('feuille fermée pendant l’envoi : la page dessous reste',
      (tester) async {
    await pumpSheet(tester, _vote());
    repo.gate = Completer<void>();
    await tester.tap(find.text('Ami'));
    await tester.pumpAndSettle();
    await tester.tap(confirmButton());
    await tester.pump();
    // Ferme la feuille (glisser vers le bas / toucher le fond).
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(MotmVoteSheet), findsNothing);
    repo.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('ouvrir'), findsOneWidget);
  });

  testWidgets('un vote déjà fait : message, plus de liste', (tester) async {
    await pumpSheet(tester, _vote(hasVoted: true));
    expect(find.textContaining('Vote enregistré'), findsOneWidget);
    expect(find.text('Ami'), findsNothing);
  });

  testWidgets('un joueur non éligible ne peut pas voter', (tester) async {
    await pumpSheet(tester, _vote(eligible: false));
    expect(find.textContaining('Seuls les présents'), findsOneWidget);
    expect(find.text('Ami'), findsNothing);
  });

  testWidgets('aucun candidat choisissable : message dédié', (tester) async {
    await pumpSheet(
      tester,
      _vote(candidates: [
        _candidate('p-moi', 'Moi', canChoose: false, isSelf: true),
      ]),
    );
    expect(find.textContaining('Personne'), findsOneWidget);
  });

  testWidgets('scrutin clos : résultats, égalité sans erreur', (tester) async {
    await pumpSheet(
      tester,
      _vote(state: 'closed', candidates: [
        _candidate('a', 'Alice', votes: 3, isWinner: true),
        _candidate('b', 'Bruno', votes: 3, isWinner: true),
        _candidate('c', 'Chloé', votes: 1),
      ]),
    );
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bruno'), findsOneWidget);
    expect(find.text('Chloé'), findsOneWidget);
    expect(find.text('3\u00A0voix'), findsNWidgets(2));
    // À égalité, ils sont tous les deux premiers.
    expect(find.text('1'), findsNWidgets(2));
    expect(find.text('3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrutin clos sans vote : c’est dit', (tester) async {
    await pumpSheet(
      tester,
      _vote(state: 'closed', candidates: [_candidate('a', 'Alice', votes: 0)]),
    );
    expect(find.text('Personne n’a voté.'), findsOneWidget);
  });

  testWidgets('scrutin annulé : message, aucun vote', (tester) async {
    await pumpSheet(tester, _vote(state: 'cancelled'));
    expect(find.text('Le vote a été annulé.'), findsOneWidget);
  });

  testWidgets('erreur à l’envoi mais vote bien pris : on relit et on confirme',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final failing = _FailingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sportMotmVoteProvider('m1').overrideWith(
            (ref) async => SportMotmVote.fromJson(
              _vote(hasVoted: failing.attempted),
            ),
          ),
          sportMotmVoteRepositoryProvider.overrideWithValue(failing),
          publishedMatchCompositionProvider('m1').overrideWith(
            (ref) async => null,
          ),
          matchDetailsProvider('m1').overrideWith(
            (ref) => Completer<MatchDetailsData>().future,
          ),
        ],
        child: const MaterialApp(home: _Opener()),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ami'));
    await tester.pumpAndSettle();
    await tester.tap(confirmButton());
    await tester.pumpAndSettle();

    expect(find.text('Vote enregistré.'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
  });
}

class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMotmVoteSheet(context, 'm1'),
            child: const Text('ouvrir'),
          ),
        ),
      );
}

class _FakeRepository implements SportMotmVoteRepository {
  final casts = <(String, String)>[];
  Completer<void>? gate;

  @override
  Future<void> castVote({
    required String matchId,
    required String candidateParticipantId,
  }) async {
    casts.add((matchId, candidateParticipantId));
    await gate?.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Le serveur enregistre le vote, puis la réponse se perd.
class _FailingRepository implements SportMotmVoteRepository {
  bool attempted = false;

  @override
  Future<void> castVote({
    required String matchId,
    required String candidateParticipantId,
  }) async {
    attempted = true;
    throw Exception('délai dépassé');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
