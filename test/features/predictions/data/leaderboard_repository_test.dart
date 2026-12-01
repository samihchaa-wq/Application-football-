import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/predictions/data/leaderboard_repository.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

typedef _Request = ({String path, Map<String, String> query});

/// Classement des pronostics : le dépôt demande les meilleurs d'abord, distingue les
/// homonymes par l'initiale du nom, et accepte un classement sans données.
void main() {
  late HttpServer server;
  late List<_Request> requests;
  late Map<String, Object> tables;
  late supabase.SupabaseClient client;
  late LeaderboardRepository repository;

  setUp(() async {
    requests = [];
    tables = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.path.replaceFirst('/rest/v1/', '');
      requests.add((path: path, query: request.uri.queryParameters));
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(tables[path] ?? const []));
      await request.response.close();
    });
    client = supabase.SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
    );
    repository = LeaderboardRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('classement général : les meilleurs points d’abord', () async {
    await repository.fetchCurrentLeaderboard();
    final request =
        requests.firstWhere((r) => r.path == 'v_classement_general');
    expect(request.query['order'], startsWith('match_points.desc'));
  });

  test('classement d’une période : filtré sur la clé de la période', () async {
    for (final period in StatisticsPeriod.values) {
      requests.clear();
      await repository.fetchPeriodLeaderboard(period);
      final request =
          requests.firstWhere((r) => r.path == 'v_statistics_predictions');
      expect(request.query['period_key'], 'eq.${period.databaseKey}');
      expect(request.query['order'], startsWith('match_points.desc'));
    }
  });

  test('classement vide : liste vide, et aucune lecture de l’effectif',
      () async {
    tables['v_classement_general'] = const [];
    final entries = await repository.fetchCurrentLeaderboard();
    expect(entries, isEmpty);
    expect(requests.map((r) => r.path), ['v_classement_general']);
  });

  test('les homonymes reçoivent l’initiale de leur nom, les autres non',
      () async {
    tables['v_classement_general'] = [
      {'profile_id': 'p1', 'first_name': 'Léa', 'match_points': 12.5},
      {'profile_id': 'p2', 'first_name': 'léa', 'match_points': 12.5},
      {'profile_id': 'p3', 'first_name': 'Sam', 'match_points': 3},
    ];
    tables['season_players'] = [
      {'profile_id': 'p1', 'last_name': 'martin'},
      {'profile_id': 'p2', 'last_name': 'Durand'},
      {'profile_id': 'p3', 'last_name': 'Petit'},
    ];

    final entries = await repository.fetchCurrentLeaderboard();

    expect(entries.map((e) => e.name), ['Léa M.', 'léa D.', 'Sam']);
  });

  test('homonyme sans fiche d’effectif : prénom seul, sans plantage', () async {
    tables['v_classement_general'] = [
      {'profile_id': 'p1', 'first_name': 'Alex', 'match_points': 1},
      {'profile_id': 'p2', 'first_name': 'Alex', 'match_points': 1},
    ];
    tables['season_players'] = [
      {'profile_id': 'p1', 'last_name': 'Roux'},
    ];

    final entries = await repository.fetchCurrentLeaderboard();

    expect(entries.map((e) => e.name), ['Alex R.', 'Alex']);
  });

  test('ex æquo : les deux lignes sont conservées dans l’ordre reçu', () async {
    tables['v_classement_general'] = [
      {'profile_id': 'a', 'first_name': 'Ana', 'match_points': 10},
      {'profile_id': 'b', 'first_name': 'Bob', 'match_points': 10},
    ];
    final entries = await repository.fetchCurrentLeaderboard();
    expect(entries.map((e) => e.profileId), ['a', 'b']);
    expect(entries.map((e) => e.matchPoints), [10.0, 10.0]);
  });

  test('chiffres absents : zéros, et total de pronostics inconnu = null',
      () async {
    tables['v_classement_general'] = [
      {'profile_id': 'p1', 'first_name': '  ', 'match_points': null},
      {
        'profile_id': 'p2',
        'first_name': 'Zoé',
        'match_points': 4.5,
        'match_bons': 3,
        'match_exacts': 1,
        'match_pronos': 5,
      },
    ];

    final entries = await repository.fetchCurrentLeaderboard();

    expect(entries[0].name, 'Compte sans nom');
    expect(entries[0].matchPoints, 0);
    expect(entries[0].matchBons, 0);
    expect(entries[0].matchExacts, 0);
    expect(entries[0].matchPronos, isNull);
    expect(entries[1].matchPronos, 5);
    expect(entries[1].matchBons, 3);
    expect(entries[1].matchExacts, 1);
  });
}
