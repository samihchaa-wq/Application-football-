import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Fiche d'un match : lecture, tri des pronostics, match introuvable.
/// Un petit serveur local joue le rôle de la base ; aucun réseau réel.
void main() {
  late HttpServer server;
  late supabase.SupabaseClient client;
  late MatchDetailsRepository repository;
  late List<String> paths;
  late Map<String, (int, Object?)> routes;

  setUp(() async {
    paths = [];
    routes = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      await utf8.decoder.bind(request).join();
      final path = request.uri.path.replaceFirst('/rest/v1/', '');
      paths.add(path);
      final route = routes[path] ?? (200, <Object?>[]);
      request.response
        ..statusCode = route.$1
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(route.$2));
      await request.response.close();
    });
    client = supabase.SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
    );
    repository = MatchDetailsRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  Map<String, Object?> match({
    String status = 'termine',
    String type = 'championnat',
    String location = 'exterieur',
  }) =>
      {
        'id': 'm1',
        'opponent_id': type == 'entre_nous' ? null : 'o1',
        'kickoff_at': '2026-11-20T19:00:00Z',
        'status': status,
        'location': location,
        'address': null,
        'match_type': type,
        'championship_round': 5,
        'score_as_grinta': 3,
        'score_adverse': 1,
        'result_validated_at': '2026-11-20T21:00:00Z',
        'opponents': {'name': 'FC Sud', 'address': '2 rue du Stade'},
        'match_odds': [
          {
            'odds_victoire_as_grinta': 1.5,
            'odds_nul': 3.2,
            'odds_victoire_adverse': 4.0,
          },
        ],
      };

  test(
      'match terminé : pronostics triés par points, noms, stats et composition',
      () async {
    routes = {
      'matches': (200, match()),
      'rpc/match_prediction_participant_count': (200, 3),
      'rpc/get_last_opponent_encounters': (
        200,
        [
          {
            'encounter_date': '2026-03-01',
            'grinta_score': 2,
            'opponent_score': 2,
            'encounter_id': 'e1',
            'is_historical': true,
          },
        ],
      ),
      'match_player_stats': (
        200,
        [
          {
            'season_player_id': 'sp1',
            'goals': 1,
            'assists': 0,
            'clean_sheet': false,
            'season_players': {
              'first_name': 'Alex',
              'last_name': 'Durand',
              'profiles': {'surnom': 'Lex'},
            },
          },
          {
            'season_player_id': 'sp2',
            'goals': 2,
            'assists': 1,
            'clean_sheet': false,
            'season_players': {
              'first_name': 'Sam',
              'last_name': 'Petit',
              'profiles': null,
            },
          },
        ],
      ),
      'match_composition_publications': (
        200,
        {
          'snapshot': {
            'entries': [
              {
                'season_player_id': 'sp1',
                'zone': 'bench',
                'display_name': 'Lex',
                'sort_order': 0,
              },
              {
                'season_player_id': 'sp2',
                'zone': 'field',
                'display_name': 'Sam',
                'sort_order': 1,
                'x': 0.5,
                'y': 0.4,
              },
              {'season_player_id': 'sp3', 'zone': 'absent'},
            ],
          },
        },
      ),
      'match_man_of_match': (
        200,
        [
          {'season_player_id': 'sp2'},
        ],
      ),
      'v_match_prediction_points': (
        200,
        [
          {'profile_id': 'p1', 'points': 0.5},
          {'profile_id': 'p2', 'points': 1.5},
        ],
      ),
      'match_predictions': (
        200,
        [
          {
            'profile_id': 'p1',
            'predicted_score_as_grinta': 1,
            'predicted_score_adverse': 0,
            'profiles': {'first_name': 'Léa', 'surnom': ''},
          },
          {
            'profile_id': 'p2',
            'predicted_score_as_grinta': 3,
            'predicted_score_adverse': 1,
            'profiles': {'first_name': 'Max', 'surnom': 'Maxou'},
          },
        ],
      ),
    };

    final data = await repository.fetch('m1');

    expect(data.isValidated, isTrue);
    expect(data.opponentName, 'FC Sud');
    // Extérieur sans adresse propre : on prend celle de l'adversaire.
    expect(data.address, '2 rue du Stade');
    expect(data.matchTypeLabel, 'Championnat · J5');
    expect(data.oddsWin, 1.5);
    expect(data.predictionParticipantCount, 3);
    expect(data.headToHead.single.isHistorical, isTrue);

    expect(data.predictions.map((p) => p.name), ['Maxou', 'Léa']);
    // Points gardés tels quels (décimales), jamais multipliés par 100.
    expect(data.predictions.map((p) => p.points), [1.5, 0.5]);

    expect(data.playerStats.map((s) => s.name), ['Sam', 'Lex']);
    expect(data.startingLineup.map((p) => p.name), ['Sam', 'Lex']);
    expect(data.startingLineup.first.isStarter, isTrue);
    expect(data.startingLineup.first.isManOfTheMatch, isTrue);
    expect(data.startingLineup.first.goals, 2);
    expect(data.startingLineup.last.x, isNull);
  });

  test('match à venir : aucune lecture de stats ni de pronostics', () async {
    routes = {
      'matches': (200, match(status: 'a_venir')),
      'rpc/match_prediction_participant_count': (200, 0),
    };
    final data = await repository.fetch('m1');
    expect(data.isValidated, isFalse);
    expect(data.predictions, isEmpty);
    expect(paths, isNot(contains('match_predictions')));
    expect(paths, isNot(contains('match_player_stats')));
  });

  test('match entre nous : pas de face-à-face, nom générique', () async {
    routes = {
      'matches': (200, match(type: 'entre_nous', status: 'a_venir')),
      'rpc/match_prediction_participant_count': (200, 0),
    };
    final data = await repository.fetch('m1');
    expect(data.isInternal, isTrue);
    expect(data.opponentName, 'Match entre nous');
    expect(data.matchTypeLabel, 'Match entre nous');
    expect(paths, isNot(contains('rpc/get_last_opponent_encounters')));
  });

  test('match inexistant : MatchNotFoundException, pas une panne', () async {
    routes = {
      'matches': (200, null),
      'rpc/match_prediction_participant_count': (200, 0),
    };
    await expectLater(
      repository.fetch('inconnu'),
      throwsA(isA<MatchNotFoundException>()),
    );
  });

  test('erreur PT404 du serveur : introuvable, pas une erreur technique',
      () async {
    final notFound = {'code': 'PT404', 'message': 'introuvable'};
    routes = {
      'matches': (200, match()),
      'rpc/match_prediction_participant_count': (404, notFound),
    };
    await expectLater(
      repository.fetch('m1'),
      throwsA(isA<MatchNotFoundException>()),
    );
  });

  test('panne serveur : l’erreur technique remonte (bouton Réessayer)',
      () async {
    routes = {
      'matches': (500, {'code': 'XX000', 'message': 'panne'}),
      'rpc/match_prediction_participant_count': (200, 0),
    };
    await expectLater(
      repository.fetch('m1'),
      throwsA(isA<supabase.PostgrestException>()),
    );
  });
}
