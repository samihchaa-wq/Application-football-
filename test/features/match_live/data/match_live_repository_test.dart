import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Match en direct : chaque action de l'entraîneur appelle la bonne fonction du
/// serveur avec des paramètres propres. L'identifiant d'opération du score est
/// transmis tel quel (c'est lui qui évite qu'un double tap compte deux buts), et
/// un refus du serveur n'est jamais avalé.
void main() {
  late HttpServer server;
  late List<(String, Map<String, dynamic>)> calls;
  late int status;
  late supabase.SupabaseClient client;
  late SupabaseMatchLiveRepository repository;

  setUp(() async {
    calls = [];
    status = 200;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      calls.add((
        request.uri.path.replaceFirst('/rest/v1/', ''),
        raw.isEmpty
            ? <String, dynamic>{}
            : Map<String, dynamic>.from(jsonDecode(raw) as Map),
      ));
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(
          status == 200 ? <String, dynamic>{} : {'message': 'refusé'},
        ));
      await request.response.close();
    });
    client = supabase.SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
    );
    repository = SupabaseMatchLiveRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('score : équipe, variation et identifiant d’opération sont envoyés',
      () async {
    await repository.adjustScore(
      matchId: 'm1',
      team: 'own',
      delta: 1,
      operationId: 'op-123',
      scorerParticipantId: 'p9',
    );

    expect(calls.single.$1, 'rpc/coach_adjust_match_live_score');
    expect(calls.single.$2, {
      'p_match_id': 'm1',
      'p_team': 'own',
      'p_delta': 1,
      'p_scorer_participant_id': 'p9',
      'p_operation_id': 'op-123',
    });
  });

  test('le même identifiant d’opération est renvoyé à l’identique', () async {
    for (var i = 0; i < 2; i++) {
      await repository.adjustScore(
        matchId: 'm1',
        team: 'adverse',
        delta: -1,
        operationId: 'op-same',
      );
    }
    expect(calls.map((c) => c.$2['p_operation_id']), ['op-same', 'op-same']);
    expect(calls.first.$2['p_scorer_participant_id'], isNull);
  });

  test('les raisons vides ou faites d’espaces ne sont pas envoyées', () async {
    await repository.endMatch(matchId: 'm1', reason: '   ');
    await repository.reopen(matchId: 'm1', reason: ' erreur de score ');
    await repository.confirmStart(matchId: 'm1');

    expect(calls[0].$1, 'rpc/coach_end_match_live');
    expect(calls[0].$2['p_reason'], isNull);
    expect(calls[1].$1, 'rpc/coach_reopen_match_live');
    expect(calls[1].$2['p_reason'], 'erreur de score');
    expect(calls[2].$1, 'rpc/confirm_start_match_live');
    expect(calls[2].$2['p_reason'], isNull);
  });

  test('chronomètre : l’action demandée est transmise', () async {
    await repository.setClockState(matchId: 'm1', action: 'pause');
    expect(calls.single.$1, 'rpc/coach_set_match_live_clock_state');
    expect(calls.single.$2['p_action'], 'pause');
  });

  test('composition : sans remplacement, la liste est null', () async {
    await repository.saveLiveLineup(
      matchId: 'm1',
      entries: const [
        {'participant_id': 'p1', 'slot': 1},
      ],
      expectedLineupRevision: 4,
    );
    expect(calls.single.$1, 'rpc/coach_save_match_live_lineup');
    expect(calls.single.$2['p_expected_lineup_revision'], 4);
    expect(calls.single.$2['p_substitution'], isNull);
  });

  test('composition : un remplacement envoie entrant et sortant', () async {
    await repository.saveLiveLineup(
      matchId: 'm1',
      entries: const [],
      expectedLineupRevision: 5,
      substitutions: const [(playerIn: 'p2', playerOut: 'p1')],
    );
    expect(calls.single.$2['p_substitution'], [
      {'player_in': 'p2', 'player_out': 'p1'},
    ]);
  });

  test('retirer un but et corriger son buteur appellent les bonnes fonctions',
      () async {
    await repository.deleteEvent(matchId: 'm1', eventId: 'e1');
    await repository.setEventScorer(
      matchId: 'm1',
      eventId: 'e2',
      isOpponentOwnGoal: true,
    );

    expect(calls[0].$1, 'rpc/coach_delete_match_live_event');
    expect(calls[0].$2, {'p_match_id': 'm1', 'p_event_id': 'e1'});
    expect(calls[1].$1, 'rpc/coach_set_match_live_event_scorer');
    expect(calls[1].$2['p_is_opponent_own_goal'], isTrue);
    expect(calls[1].$2['p_scorer_participant_id'], isNull);
  });

  test('pilote : prendre, garder en vie et rendre la main', () async {
    await repository.takeOverPilot(matchId: 'm1');
    await repository.heartbeatPilot(matchId: 'm1');
    await repository.releasePilot(matchId: 'm1');

    expect(calls, hasLength(3));
    expect(calls.map((c) => c.$2['p_match_id']), ['m1', 'm1', 'm1']);
    expect(calls.map((c) => c.$1).toSet(), hasLength(3));
  });

  test('un refus du serveur (pas le pilote, match terminé) remonte', () async {
    status = 403;
    await expectLater(
      repository.adjustScore(
        matchId: 'm1',
        team: 'own',
        delta: 1,
        operationId: 'op-1',
      ),
      throwsA(isA<supabase.PostgrestException>()),
    );
    await expectLater(
      repository.endMatch(matchId: 'm1'),
      throwsA(isA<supabase.PostgrestException>()),
    );
  });
}
