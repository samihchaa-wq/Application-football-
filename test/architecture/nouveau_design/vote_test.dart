// Le vote de l'Homme du match, dans le nouveau design.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/motm_vote_sheet.dart';

import 'photo_outils.dart';

class _Urne implements SportMotmVoteRepository {
  final voix = <String>[];
  @override
  Future<void> castVote({
    required String matchId,
    required String candidateParticipantId,
  }) async =>
      voix.add(candidateParticipantId);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Map<String, dynamic> _c(String nom,
        {int b = 0,
        int p = 0,
        bool gb = false,
        bool inv = false,
        int? voix,
        bool gagne = false}) =>
    {
      'participant_id': nom,
      'display_name': nom,
      'is_guest': inv,
      'is_goalkeeper': gb,
      'is_self': false,
      'can_choose': true,
      'goals': b,
      'assists': p,
      'votes_count': voix,
      'is_winner': gagne,
    };

SportMotmVote _vote(String etat, {bool fait = false}) =>
    SportMotmVote.fromJson({
      'match_id': 'm',
      'opponent_name': 'FC Pont-Merlan',
      'state': etat,
      'closes_at': '2027-01-04T09:45:00Z',
      'has_voted': fait,
      'is_eligible_voter': true,
      'can_vote': !fait,
      'candidates': etat == 'closed'
          ? [
              _c('Corentin', voix: 6, gagne: true),
              _c('Gaël', voix: 4),
              _c('Tiago', voix: 2),
              _c('Yanis', voix: 2, gb: true),
              _c('Rayan', voix: 1),
            ]
          : [
              _c('Corentin', b: 1, p: 1),
              _c('Gaël', b: 1),
              _c('Tiago', p: 1),
              _c('Yanis', gb: true),
              _c('Rayan', b: 1),
              _c('Hugo'),
              _c('Aurélien'),
              _c('Nassim'),
              _c('Margaux'),
              _c('Samba'),
              _c('Pierre-Emmanuel'),
              _c('Thomas Ra.'),
              _c('Thomas Pe.', inv: true),
            ],
    });

Future<void> _ouvre(
  WidgetTester t,
  Future<SportMotmVote?> Function() vote,
  _Urne urne,
) async {
  await t.pumpWidget(
    appli(
      Builder(
        builder: (c) => Center(
          child: TextButton(
            onPressed: () => showMotmVoteSheet(c, 'm'),
            child: const Text('ouvrir'),
          ),
        ),
      ),
      onglet: 1,
      reglages: [
        sportMotmVoteRepositoryProvider.overrideWithValue(urne),
        sportMotmVoteProvider('m').overrideWith((ref) => vote()),
        matchDetailsProvider('m').overrideWith((ref) async => throw 'rien'),
        publishedMatchCompositionProvider('m')
            .overrideWith((ref) async => null),
      ],
    ),
  );
  await attends(t);
  await t.tap(find.text('ouvrir'));
  await attends(t);
}

void main() {
  photographie('le vote', (t) async {
    telephone(t);
    for (final (nom, vote) in [
      ('vote-fait', () async => _vote('open', fait: true)),
      ('vote-fin', () async => _vote('closed')),
      ('vote-panne', () async => throw 'panne'),
    ]) {
      await _ouvre(t, vote, _Urne());
      await photo(t, nom);
      await t.ensureVisible(find.text('Fermer'));
      await t.tap(find.text('Fermer'));
      await attends(t);
    }
  });

  photographie('voter', (t) async {
    telephone(t);
    final urne = _Urne();
    await _ouvre(t, () async => _vote('open'), urne);
    await photo(t, 'vote');
    await t.ensureVisible(find.text('Yanis'));
    await t.tap(find.text('Yanis'));
    await attends(t);
    await photo(t, 'vote-question');
    expect(urne.voix, isEmpty);
    await t.tap(find.text('Annuler'));
    await attends(t);
    await t.ensureVisible(find.text('Corentin'));
    await t.tap(find.text('Corentin'));
    await attends(t);
    await t.tap(find.text('Voter'));
    await attends(t);
    expect(urne.voix, ['Corentin']);
    expect(find.text('Homme du match'), findsNothing);
    expect(find.text('Vote enregistré.'), findsOneWidget);
  });
}
