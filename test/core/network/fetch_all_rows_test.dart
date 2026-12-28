import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/license/data/license_repository.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;

/// Le serveur ne renvoie jamais plus de 1 000 lignes à la fois et ne prévient
/// pas qu'il en manque. Un grand club doit quand même tout voir.
void main() {
  late HttpServer server;
  late SupabaseClient client;
  late Map<String, List<Map<String, Object?>>> tables;
  late List<Uri> requests;

  setUp(() async {
    tables = {};
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requests.add(request.uri);
      final query = request.uri.queryParameters;
      final rows = tables[request.uri.pathSegments.last] ?? const [];
      final from = min(int.parse(query['offset'] ?? '0'), rows.length);
      final asked = int.parse(query['limit'] ?? '${rows.length}');
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(rows.skip(from).take(min(asked, 1000)).toList()));
      await request.response.close();
    });
    client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('« Obtenu par » compte tous les joueurs au-delà de 1 000 badges',
      () async {
    tables['profile_badges'] = [
      for (var i = 0; i < 1300; i++)
        {
          'profile_id': 'p$i',
          'badges': {'code': 'buteur'},
          'profiles': {'first_name': 'Joueur $i'},
        },
    ];

    final holders = await BadgeRepository(client).fetchClubHolders();

    expect(holders['buteur'], hasLength(1300));
    expect(
      requests.map((uri) => uri.queryParameters['order']).toSet(),
      ['profile_id.desc.nullslast,badge_id.desc.nullslast'],
      reason: 'un tri fixe : deux pages ne se recouvrent pas',
    );
  });

  test('un compte pile de 1 000 lignes ne perd ni ne répète rien', () async {
    tables['profile_badges'] = [
      for (var i = 0; i < 1000; i++)
        {
          'profile_id': 'p$i',
          'badges': {'code': 'buteur'},
          'profiles': {'first_name': 'Joueur $i'},
        },
    ];

    final holders = await BadgeRepository(client).fetchClubHolders();

    expect(holders['buteur'], hasLength(1000));
  });

  test('les paiements d’un grand club sont tous relus', () async {
    tables['season_player_expense_payments'] = [
      for (var expense = 0; expense < 10; expense++)
        for (var player = 0; player < 120; player++)
          {'expense_id': 'e$expense', 'season_player_id': 'j$player'},
    ];

    final season = await LicenseRepository(client).fetchSeason('s1');

    expect(season.expensePaid, hasLength(10));
    for (final paid in season.expensePaid.values) {
      expect(paid, hasLength(120));
    }
  });

  test('les archives d’un vieux club arrivent en entier', () async {
    tables['get_all_historical_match_results'] = [
      for (var i = 0; i < 1100; i++)
        {
          'id': 'h$i',
          'match_date': '2019-05-12',
          'opponent_name': 'Ancien',
          'score_as_grinta': 2,
          'score_adverse': 1,
        },
    ];

    final history = await CalendarHistoryRepository(client).fetchAll();

    expect(history.map((match) => match.id).toSet(), hasLength(1100));
    expect(
      requests.map((uri) => uri.queryParameters['order']).toSet(),
      hasLength(1),
      reason: 'un tri fixe : deux pages ne se recouvrent pas',
    );
    expect(requests.first.queryParameters['order'], contains('id.desc'));
  });
}
