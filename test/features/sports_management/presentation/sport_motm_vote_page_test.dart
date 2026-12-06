import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/sport_motm_vote_page.dart';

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

/// Page « Homme du match » : un vote définitif, après confirmation, une seule
/// fois ; les résultats n'apparaissent qu'après la clôture.
void main() {
  late _FakeRepository repo;

  Future<void> pumpPage(WidgetTester tester, Map<String, dynamic>? vote) async {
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
          // Match non annulé : on n'attend pas la fiche détaillée.
          matchDetailsProvider('m1').overrideWith(
            (ref) => Completer<MatchDetailsData>().future,
          ),
        ],
        child: const MaterialApp(home: SportMotmVotePage(matchId: 'm1')),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder validateButton() =>
      find.widgetWithText(FilledButton, 'Valider définitivement mon vote');

  testWidgets('avant l’ouverture : aucun vote possible', (tester) async {
    await pumpPage(tester, null);
    expect(find.textContaining('doivent être validés'), findsOneWidget);
    expect(validateButton(), findsNothing);
  });

  testWidgets('scrutin en préparation : pas de candidats à choisir',
      (tester) async {
    await pumpPage(tester, _vote(state: 'draft'));
    expect(find.text('En préparation'), findsOneWidget);
    expect(validateButton(), findsNothing);
    expect(find.text('Ami'), findsNothing);
  });

  testWidgets('les candidats non choisissables n’apparaissent pas',
      (tester) async {
    await pumpPage(tester, _vote());
    expect(find.text('Ami'), findsOneWidget);
    expect(find.text('Invité'), findsOneWidget);
    expect(find.text('Invité · candidat uniquement'), findsOneWidget);
    expect(find.text('Moi'), findsNothing);
  });

  testWidgets('le bouton reste grisé tant qu’aucun joueur n’est coché',
      (tester) async {
    await pumpPage(tester, _vote());
    expect(
      tester.widget<FilledButton>(validateButton()).onPressed,
      isNull,
    );
    await tester.tap(find.text('Ami'));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(validateButton()).onPressed,
      isNotNull,
    );
  });

  testWidgets('annuler la confirmation n’envoie aucun vote', (tester) async {
    await pumpPage(tester, _vote());
    await tester.tap(find.text('Ami'));
    await tester.pump();
    await tester.tap(validateButton());
    await tester.pumpAndSettle();
    expect(find.text('Confirmer ton vote ?'), findsOneWidget);

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(repo.casts, isEmpty);
  });

  testWidgets('confirmer envoie un seul vote pour le candidat choisi',
      (tester) async {
    await pumpPage(tester, _vote());
    await tester.tap(find.text('Ami'));
    await tester.pump();
    await tester.tap(validateButton());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Voter'));
    await tester.pumpAndSettle();

    expect(repo.casts, [('m1', 'p-ami')]);
    expect(find.text('Vote enregistré définitivement.'), findsOneWidget);
  });

  testWidgets('pendant l’envoi, le bouton est grisé : pas de double vote',
      (tester) async {
    await pumpPage(tester, _vote());
    repo.gate = Completer<void>();
    await tester.tap(find.text('Ami'));
    await tester.pump();
    await tester.tap(validateButton());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Voter'));
    await tester.pump();

    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text('Valider définitivement mon vote'),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            ),
          )
          .onPressed,
      isNull,
    );
    repo.gate!.complete();
    await tester.pumpAndSettle();
    expect(repo.casts, hasLength(1));
  });

  testWidgets('un vote déjà fait : message, plus de liste de candidats',
      (tester) async {
    await pumpPage(tester, _vote(hasVoted: true));
    expect(find.text('Vote enregistré'), findsOneWidget);
    expect(validateButton(), findsNothing);
    expect(find.text('Ami'), findsNothing);
  });

  testWidgets('un joueur non éligible consulte sans pouvoir voter',
      (tester) async {
    await pumpPage(tester, _vote(eligible: false));
    expect(find.text('Consultation uniquement'), findsOneWidget);
    expect(validateButton(), findsNothing);
  });

  testWidgets('aucun candidat choisissable : message dédié', (tester) async {
    await pumpPage(
      tester,
      _vote(candidates: [
        _candidate('p-moi', 'Moi', canChoose: false, isSelf: true),
      ]),
    );
    expect(find.text('Aucun vote possible'), findsOneWidget);
    expect(validateButton(), findsNothing);
  });

  testWidgets('scrutin clos : résultats, égalité sans erreur', (tester) async {
    await pumpPage(
      tester,
      _vote(state: 'closed', candidates: [
        _candidate('a', 'Alice', votes: 3, isWinner: true),
        _candidate('b', 'Bruno', votes: 3, isWinner: true),
        _candidate('c', 'Chloé', votes: 1),
      ]),
    );
    expect(find.text('Résultats'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bruno'), findsOneWidget);
    expect(find.text('👑'), findsNWidgets(3)); // en-tête + deux co-vainqueurs
    expect(validateButton(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrutin clos sans vote : « Aucun vote exprimé »',
      (tester) async {
    await pumpPage(
      tester,
      _vote(state: 'closed', candidates: [_candidate('a', 'Alice', votes: 0)]),
    );
    expect(find.text('Aucun vote exprimé.'), findsOneWidget);
  });

  testWidgets('scrutin annulé : message, aucun vote', (tester) async {
    await pumpPage(tester, _vote(state: 'cancelled'));
    expect(find.text('Scrutin annulé'), findsWidgets);
    expect(validateButton(), findsNothing);
  });

  testWidgets(
      'erreur à l’envoi mais vote bien pris : on relit et on confirme (MV1b)',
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
          matchDetailsProvider('m1').overrideWith(
            (ref) => Completer<MatchDetailsData>().future,
          ),
        ],
        child: const MaterialApp(home: SportMotmVotePage(matchId: 'm1')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ami'));
    await tester.pump();
    await tester.tap(validateButton());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Voter'));
    await tester.pumpAndSettle();

    expect(find.text('Vote enregistré définitivement.'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
  });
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
