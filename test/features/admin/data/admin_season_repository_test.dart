import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Créer ou clôturer une saison : les noms invalides et les statuts inconnus
/// sont refusés avant tout appel au serveur, et une réponse inattendue du
/// serveur n'est jamais prise pour un succès.
void main() {
  seasonArchiveBlockerTests();
  late HttpServer server;
  late List<(String, Object?)> calls;
  late Object? rpcResult;
  late supabase.SupabaseClient client;
  late AdminRepository repository;

  setUp(() async {
    calls = [];
    rpcResult = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      calls.add((
        request.uri.path.replaceFirst('/rest/v1/', ''),
        raw.isEmpty ? null : jsonDecode(raw),
      ));
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(rpcResult));
      await request.response.close();
    });
    client = supabase.SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
    );
    repository = AdminRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  group('créer une saison', () {
    test('un nom valide est envoyé sans espaces et renvoie l’identifiant',
        () async {
      rpcResult = 'saison-42';
      final id = await repository.createSeason('  2026-2027 ');
      expect(id, 'saison-42');
      expect(calls.single.$1, 'rpc/open_or_create_season');
      expect((calls.single.$2 as Map)['p_name'], '2026-2027');
    });

    test('un nom au mauvais format est refusé sans appeler le serveur',
        () async {
      for (final bad in ['', '2026', '2026/2027', '26-27', 'abcd-efgh']) {
        await expectLater(
          repository.createSeason(bad),
          throwsArgumentError,
          reason: bad,
        );
      }
      expect(calls, isEmpty);
    });

    test('deux années non consécutives sont refusées', () async {
      for (final bad in ['2026-2026', '2026-2028', '2027-2026']) {
        await expectLater(
          repository.createSeason(bad),
          throwsArgumentError,
          reason: bad,
        );
      }
      expect(calls, isEmpty);
    });

    test('un serveur qui ne renvoie pas d’identifiant est une erreur',
        () async {
      rpcResult = '';
      await expectLater(repository.createSeason('2026-2027'), throwsStateError);
    });
  });

  group('changer le statut d’une saison', () {
    test('statut connu accepté quand le serveur confirme', () async {
      rpcResult = true;
      for (final status in ['open', 'terminee', 'archived']) {
        await repository.setSeasonStatus('s1', status);
      }
      expect(calls.map((c) => (c.$2 as Map)['p_status']), [
        'open',
        'terminee',
        'archived',
      ]);
    });

    test('statut inconnu refusé sans appeler le serveur', () async {
      await expectLater(
        repository.setSeasonStatus('s1', 'supprimee'),
        throwsArgumentError,
      );
      expect(calls, isEmpty);
    });

    test('le serveur ne confirme pas : erreur, pas de succès silencieux',
        () async {
      for (final answer in [false, null, 'ok']) {
        rpcResult = answer;
        await expectLater(
          repository.setSeasonStatus('s1', 'archived'),
          throwsStateError,
          reason: '$answer',
        );
      }
    });
  });
}

void seasonArchiveBlockerTests() {
  final now = DateTime.utc(2026, 12, 17, 12);
  test('bloque si un match n’est pas terminé', () {
    expect(
      seasonArchiveBlocker([
        {'status': 'a_venir', 'result_validated_at': null},
      ], now),
      contains('1 match'),
    );
  });
  test('bloque 24 h après une validation', () {
    expect(
      seasonArchiveBlocker([
        {
          'status': 'termine',
          'result_validated_at': '2026-12-17T02:00:00Z',
        },
      ], now),
      isNotNull,
    );
  });
  test('suit la durée de correction choisie par le club', () {
    final match = [
      {'status': 'termine', 'result_validated_at': '2026-12-15T02:00:00Z'},
    ];
    addTearDown(ClubRules.reset);
    ClubRules.set({ClubRules.correctionWindowHoursKey: 72});
    expect(seasonArchiveBlocker(match, now), contains('72 h'));
    ClubRules.set({ClubRules.correctionWindowHoursKey: 6});
    expect(
      seasonArchiveBlocker([
        {'status': 'termine', 'result_validated_at': '2026-12-17T02:00:00Z'},
      ], now),
      isNull,
    );
  });
  test('autorise sinon', () {
    expect(
      seasonArchiveBlocker([
        {
          'status': 'termine',
          'result_validated_at': '2026-12-15T02:00:00Z',
        },
      ], now),
      isNull,
    );
  });
}
