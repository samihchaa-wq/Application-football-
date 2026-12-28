import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_termine_nuit.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/presentation/match_details_page.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

const _matchId = 'match-1';

MatchDetailsData _details() => MatchDetailsData(
      matchId: _matchId,
      opponentId: 'opp',
      opponentName: 'FC Test',
      isInternal: false,
      kickoffAt: DateTime(2026, 9, 20, 15),
      status: 'archive',
      resultValidatedAt: DateTime(2026, 9, 20, 17),
      location: 'domicile',
      address: null,
      matchType: 'amical',
      championshipRound: null,
      scoreOwn: 2,
      scoreOpponent: 1,
      oddsWin: null,
      oddsDraw: null,
      oddsLoss: null,
      predictionParticipantCount: 0,
      headToHead: const [],
      predictions: const [],
    );

Map<String, dynamic> _candidate(
  String id,
  String name,
  int? votes, {
  bool? winner,
}) =>
    {
      'participant_id': id,
      'display_name': name,
      'votes_count': votes,
      'is_winner': winner,
    };

SportMotmVote _vote(String state, List<Map<String, dynamic>> candidates) =>
    SportMotmVote.fromJson({
      'match_id': _matchId,
      'state': state,
      'candidates': candidates,
    });

Future<void> _pump(
  WidgetTester tester,
  SportMotmVote vote, {
  MatchComposition? composition,
  void Function()? onCompositionFetch,
  MatchDetailsData? details,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clubModulesProvider.overrideWith(
          (ref) async => const ClubModules.allEnabled(),
        ),
        matchDetailsProvider(_matchId)
            .overrideWith((ref) async => details ?? _details()),
        sportMotmVoteProvider(_matchId).overrideWith((ref) async => vote),
        authControllerProvider.overrideWith(
          (ref) => AuthController(_FakeAuthRepository()),
        ),
        sportsManagementEnabledProvider.overrideWithValue(true),
        isAdminViewProvider.overrideWithValue(false),
        publishedMatchCompositionProvider(_matchId).overrideWith((ref) async {
          onCompositionFetch?.call();
          return composition;
        }),
        matchGoalActionsProvider(_matchId).overrideWith((ref) async => []),
      ],
      child: const MaterialApp(home: MatchDetailsPage(matchId: _matchId)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('personne sur le terrain : la liste sépare deux homonymes',
      (tester) async {
    Map<String, dynamic> present(String id, String name, String last, int n) =>
        {
          'participant_id': id,
          'display_name': name,
          'last_name': last,
          'zone': id == 'absent' ? 'not_selected' : 'bench',
          'goals': n,
        };
    await _pump(
      tester,
      _vote('open', []),
      composition: MatchComposition.tryFromRpc({
        'match_id': _matchId,
        'status': 'published',
        'entries': [
          present('p1', 'Hugo', 'Martin', 2),
          present('p2', 'Hugo', 'Mercier', 0),
          present('p3', 'Alex', 'Petit', 0),
          present('absent', 'Hugo', 'Durand', 0),
        ],
      }),
    );
    expect(find.text('Joueurs  3'), findsOneWidget);
    expect(find.text('Hugo Ma.'), findsOneWidget);
    expect(find.text('Hugo Me.'), findsOneWidget);
    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Hugo'), findsNothing);
  });

  testWidgets('post-match composition keeps the single canonical portrait', (
    tester,
  ) async {
    final composition = MatchComposition.tryFromRpc({
      'match_id': _matchId,
      'status': 'published',
      'entries': [
        {
          'participant_id': 'p1',
          'season_player_id': 'season-1',
          'display_name': 'Alex',
          'zone': 'field',
          'x': 0.35,
          'y': 0.45,
          'photo_url': 'https://example.invalid/france-alex.png',
        },
        {
          'participant_id': 'p2',
          'season_player_id': 'season-2',
          'display_name': 'Bruno',
          'zone': 'field',
          'x': 0.65,
          'y': 0.45,
          'photo_url': 'https://example.invalid/france-bruno.png',
        },
      ],
    });

    await _pump(tester, _vote('open', []), composition: composition);

    final pitch = tester.widget<CompoTermineeNuit>(
      find.byType(CompoTermineeNuit),
    );
    final photos = {
      for (final entry in pitch.onze) entry.seasonPlayerId: entry.photoUrl,
    };
    expect(photos['season-1'], 'https://example.invalid/france-alex.png');
    expect(photos['season-2'], 'https://example.invalid/france-bruno.png');
    // The published composition must not be rewritten by its display.
    expect(
      composition!.entries.first.photoUrl,
      'https://example.invalid/france-alex.png',
    );
  });

  testWidgets('Votes HDM lists ranked vote counts once the vote is closed', (
    tester,
  ) async {
    await _pump(
      tester,
      _vote('closed', [
        _candidate('a', 'Alice', 1),
        _candidate('b', 'Bruno', 4, winner: true),
        _candidate('c', 'Chloé', 0),
        _candidate('d', 'David', 2),
      ]),
      composition: MatchComposition.tryFromRpc({
        'match_id': _matchId,
        'status': 'published',
        'entries': [
          {'participant_id': 'b', 'display_name': 'Brunito', 'zone': 'bench'},
        ],
      }),
    );

    expect(find.text('Votes de l’Homme du match'), findsOneWidget);
    // Fermé à l'ouverture de la fiche : le classement s'affiche au toucher.
    expect(find.text('4\u00A0voix').hitTestable(), findsNothing);
    await tester.tap(find.text('Votes de l’Homme du match'));
    await tester.pumpAndSettle();
    final card = find.ancestor(
      of: find.text('Votes de l’Homme du match'),
      matching: find.byType(NuitBullePliable),
    );
    Finder inCard(Finder finder) => find.descendant(of: card, matching: finder);
    // Le surnom de la composition remplace le nom du scrutin, avec sa pastille.
    expect(inCard(find.text('Brunito')), findsOneWidget);
    expect(inCard(find.byType(PlayerAvatar)), findsNWidgets(3));
    expect(find.text('4\u00A0voix'), findsOneWidget);
    expect(find.text('2\u00A0voix'), findsOneWidget);
    expect(find.text('1\u00A0voix'), findsOneWidget);
    expect(find.text('Chloé'), findsNothing);
    final bruno = tester.getTopLeft(inCard(find.text('Brunito'))).dy;
    final david = tester.getTopLeft(find.text('David')).dy;
    final alice = tester.getTopLeft(find.text('Alice')).dy;
    expect(bruno < david && david < alice, isTrue);
  });

  testWidgets(
      'scrolling down then back up keeps the composition loaded, '
      'so the page does not jump', (tester) async {
    var fetches = 0;
    final base = _details();
    await _pump(
      tester,
      _vote('closed', [_candidate('a', 'Alice', 3, winner: true)]),
      onCompositionFetch: () => fetches++,
      // Assez de pronos pour pousser la composition loin hors de l'écran.
      details: MatchDetailsData(
        matchId: base.matchId,
        opponentId: base.opponentId,
        opponentName: base.opponentName,
        isInternal: base.isInternal,
        kickoffAt: base.kickoffAt,
        status: base.status,
        resultValidatedAt: base.resultValidatedAt,
        location: base.location,
        address: base.address,
        matchType: base.matchType,
        championshipRound: base.championshipRound,
        scoreOwn: base.scoreOwn,
        scoreOpponent: base.scoreOpponent,
        oddsWin: null,
        oddsDraw: null,
        oddsLoss: null,
        predictionParticipantCount: 60,
        headToHead: const [],
        predictions: [
          for (var i = 0; i < 60; i++)
            MatchPredictionResult(
              profileId: 'p$i',
              name: 'Joueur $i',
              scoreOwn: 2,
              scoreOpponent: 1,
              points: 3,
            ),
        ],
      ),
      composition: MatchComposition.tryFromRpc({
        'match_id': _matchId,
        'status': 'published',
        'entries': [
          {'participant_id': 'a', 'display_name': 'Alice', 'zone': 'bench'},
        ],
      }),
    );
    expect(fetches, 1);

    // Prono ouvert : la page devient assez longue pour sortir la
    // composition de l'écran.
    await tester.tap(find.text('Prono'));
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    await tester.drag(list, const Offset(0, -20000));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, 20000));
    await tester.pumpAndSettle();

    expect(fetches, 1);
    // Prono reste ouvert après l'aller-retour.
    expect(find.text('Joueur 0'), findsOneWidget);
  });

  testWidgets('Prono frames each row with the colour of its multiplier', (
    tester,
  ) async {
    // Score réel : Grinta 2 – 1 Adversaire.
    MatchPredictionResult prono(String name, int g, int o, double points) =>
        MatchPredictionResult(
          profileId: name,
          name: name,
          scoreOwn: g,
          scoreOpponent: o,
          points: points,
        );
    final base = _details();
    await _pump(
      tester,
      _vote('closed', [_candidate('a', 'Alice', 3, winner: true)]),
      details: MatchDetailsData(
        matchId: base.matchId,
        opponentId: base.opponentId,
        opponentName: base.opponentName,
        isInternal: base.isInternal,
        kickoffAt: base.kickoffAt,
        status: base.status,
        resultValidatedAt: base.resultValidatedAt,
        location: base.location,
        address: base.address,
        matchType: base.matchType,
        championshipRound: base.championshipRound,
        scoreOwn: base.scoreOwn,
        scoreOpponent: base.scoreOpponent,
        oddsWin: null,
        oddsDraw: null,
        oddsLoss: null,
        predictionParticipantCount: 6,
        headToHead: const [],
        predictions: [
          prono('Exact', 2, 1, 200),
          prono('Ecart', 3, 2, 150),
          prono('UneEquipe', 2, 0, 150),
          prono('Vainqueur', 4, 0, 100),
          prono('Rate', 0, 1, 0),
        ],
      ),
    );
    await tester.tap(find.text('Prono'));
    await tester.pumpAndSettle();

    Color? frame(String name) {
      final row = tester.widget<Container>(
        find
            .ancestor(of: find.text(name), matching: find.byType(Container))
            .first,
      );
      final border =
          (row.foregroundDecoration as BoxDecoration?)?.border as Border?;
      return border?.top.color;
    }

    expect(frame('Exact'), RangProno.exact.couleur);
    expect(frame('Ecart'), RangProno.proche.couleur);
    expect(frame('UneEquipe'), RangProno.proche.couleur);
    expect(frame('Vainqueur'), RangProno.vainqueur.couleur);
    expect(frame('Rate'), isNull);
  });

  testWidgets('Votes HDM stays hidden while the vote is open', (tester) async {
    await _pump(tester, _vote('open', [_candidate('a', 'Alice', null)]));

    expect(find.text('Votes de l’Homme du match'), findsNothing);
  });
}

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();

  @override
  bool get hasSession => false;

  @override
  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) async =>
      null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
