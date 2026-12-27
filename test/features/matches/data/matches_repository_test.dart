import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

typedef _Request = ({
  String method,
  String path,
  Map<String, String> query,
  Object? body,
});

/// Matchs : création avec les bons paramètres, suppression / annulation /
/// archivage confirmés par le serveur (jamais présentés comme réussis sinon),
/// cotes suggérées absentes sans faire échouer le formulaire.
void main() {
  late HttpServer server;
  late List<_Request> requests;
  late Map<String, Object> responses;
  late supabase.SupabaseClient client;
  late MatchesRepository repository;

  Map<String, dynamic> lastParams() =>
      Map<String, dynamic>.from(requests.last.body! as Map);

  setUp(() async {
    requests = [];
    responses = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      final path = request.uri.path.replaceFirst('/rest/v1/', '');
      requests.add((
        method: request.method,
        path: path,
        query: request.uri.queryParameters,
        body: raw.isEmpty ? null : jsonDecode(raw),
      ));
      final body =
          responses.containsKey(path) ? jsonEncode(responses[path]) : 'null';
      request.response
        ..headers.contentType = ContentType.json
        ..write(body);
      await request.response.close();
    });
    client = supabase.SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
    );
    repository = MatchesRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('la liste demande aussi le score du direct', () async {
    responses['matches'] = [
      {
        'id': 'm1',
        'kickoff_at': '2026-12-20T14:00:00Z',
        'match_live_sessions': {
          'state': 'finished',
          'score_as_grinta': 2,
          'score_adverse': 1,
        },
      },
    ];

    final match = (await repository.fetchMatches()).single;

    expect(
      requests.single.query['select'],
      contains('match_live_sessions(state,score_as_grinta,score_adverse,'),
    );
    expect((match.liveOwnScore, match.liveOpponentScore), (2, 1));
    // Ce n'est pas le résultat : personne ne l'a encore validé.
    expect((match.ownScore, match.opponentScore), (null, null));
  });

  group('création', () {
    test('match à domicile : date, heure, lieu et cotes envoyés', () async {
      responses['rpc/admin_create_match_complete_v3'] = 'match-1';

      final id = await repository.createMatch(
        seasonId: 's1',
        opponentId: 'o1',
        kickoffAt: DateTime(2027, 3, 7, 9, 5),
        isHome: true,
        oddsWin: 1.8,
        oddsDraw: 3.2,
        oddsLoss: 4.5,
      );

      expect(id, 'match-1');
      final p = lastParams();
      expect(p['p_match_date'], '2027-03-07');
      expect(p['p_match_time'], '09:05:00');
      expect(p['p_location'], 'domicile');
      expect(p['p_win'], 1.8);
      expect(p['p_draw'], 3.2);
      expect(p['p_loss'], 4.5);
      expect(p['p_match_type'], 'championnat');
      expect(p['p_availability_schedule_mode'], 'automatic');
    });

    test('match à l’extérieur', () async {
      responses['rpc/admin_create_match_complete_v3'] = 'match-2';
      await repository.createMatch(
        seasonId: 's1',
        opponentId: 'o1',
        kickoffAt: DateTime(2027, 3, 7, 21, 0),
        isHome: false,
        oddsWin: 2,
        oddsDraw: 3,
        oddsLoss: 2,
      );
      expect(lastParams()['p_location'], 'exterieur');
    });

    test('le serveur ne renvoie pas d’identifiant : erreur', () async {
      await expectLater(
        repository.createMatch(
          seasonId: 's1',
          opponentId: 'o1',
          kickoffAt: DateTime(2027, 3, 7, 9),
          isHome: true,
          oddsWin: 2,
          oddsDraw: 3,
          oddsLoss: 2,
        ),
        throwsStateError,
      );
      await expectLater(
        repository.createInternalMatch(
          seasonId: 's1',
          kickoffAt: DateTime(2027, 3, 7, 9),
        ),
        throwsStateError,
      );
    });

    test('adversaire : nom nettoyé, identifiant exigé', () async {
      responses['rpc/get_or_create_opponent'] = 'opp-1';
      expect(await repository.createOpponent('  FC Test '), 'opp-1');
      expect(lastParams(), {'p_name': 'FC Test'});

      responses['rpc/get_or_create_opponent'] = '';
      await expectLater(repository.createOpponent('X'), throwsStateError);
    });
  });

  group('suppression, annulation, archivage', () {
    test('le serveur doit confirmer par « vrai »', () async {
      responses['rpc/delete_match'] = true;
      responses['rpc/cancel_match'] = true;
      responses['rpc/archive_match'] = true;
      await repository.deleteMatch('m1');
      await repository.cancelMatch('m1');
      await repository.updateMatchStatus(id: 'm1', status: 'archive');
      expect(
        requests.map((r) => r.path),
        ['rpc/delete_match', 'rpc/cancel_match', 'rpc/archive_match'],
      );
    });

    test('match déjà supprimé ou refus : erreur, jamais un faux succès',
        () async {
      responses['rpc/delete_match'] = false;
      responses['rpc/cancel_match'] = false;
      responses['rpc/archive_match'] = false;
      await expectLater(repository.deleteMatch('m1'), throwsStateError);
      await expectLater(repository.cancelMatch('m1'), throwsStateError);
      await expectLater(
        repository.updateMatchStatus(id: 'm1', status: 'archive'),
        throwsStateError,
      );
    });
  });

  group('cotes suggérées', () {
    test('trois cotes valides sont renvoyées', () async {
      responses['rpc/preview_match_odds'] = {
        'win': 1.5,
        'draw': 3.0,
        'loss': 5.0,
      };
      final odds = await repository.previewMatchOdds(
        opponentId: 'o1',
        isHome: false,
        referenceDate: DateTime(2027, 3, 7),
      );
      expect(odds, (win: 1.5, draw: 3.0, loss: 5.0));
      expect(lastParams()['p_location'], 'exterieur');
      expect(lastParams()['p_reference_date'], '2027-03-07');
    });

    test('cote manquante ou réponse inattendue : null, sans exception',
        () async {
      for (final answer in [
        {'win': 1.5, 'draw': 3.0},
        <String, dynamic>{},
        'pas une table',
      ]) {
        responses['rpc/preview_match_odds'] = answer;
        expect(
          await repository.previewMatchOdds(
            opponentId: 'o1',
            isHome: true,
            referenceDate: DateTime(2027, 3, 7),
          ),
          isNull,
          reason: '$answer',
        );
      }
    });
  });

  test('limite de convocation : 14 par défaut, réponse invalide refusée',
      () async {
    responses['rpc/admin_get_match_convocations'] = <String, dynamic>{};
    expect(await repository.fetchSportSquadLimit('m1'), 14);

    responses['rpc/admin_get_match_convocations'] = {'squad_size_limit': 12};
    expect(await repository.fetchSportSquadLimit('m1'), 12);

    responses['rpc/admin_get_match_convocations'] = const [];
    await expectLater(
      repository.fetchSportSquadLimit('m1'),
      throwsFormatException,
    );
  });

  test('adresse du terrain : vide = aucune', () async {
    responses['club_settings'] = {'home_address': '  '};
    expect(await repository.fetchClubHomeAddress(), isNull);
    responses['club_settings'] = {'home_address': ' 1 rue du Stade '};
    expect(await repository.fetchClubHomeAddress(), '1 rue du Stade');
  });
}
