import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

typedef _Request = ({String method, String path, Object? body});

/// Administration des badges : les appels envoyés au serveur sont nettoyés, un
/// refus du serveur (joueur non admin, seuil invalide) remonte à l'écran, et un
/// badge dont la création échoue ne laisse pas d'image orpheline.
void main() {
  late HttpServer server;
  late List<_Request> requests;
  late Map<String, ({int status, Object body})> routes;
  late supabase.SupabaseClient client;
  late BadgeAdminRepository repository;

  Map<String, dynamic> lastRpcParams(String name) {
    final request = requests.lastWhere((r) => r.path == 'rpc/$name');
    return Map<String, dynamic>.from(request.body! as Map);
  }

  setUp(() async {
    requests = [];
    routes = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      final path = request.uri.path
          .replaceFirst('/rest/v1/', '')
          .replaceFirst('/storage/v1/', 'storage/');
      requests.add((
        method: request.method,
        path: path,
        body: raw.isEmpty ? null : _tryJson(raw),
      ));
      final isUpload = path.startsWith('storage/') && request.method == 'POST';
      final route = routes[path] ??
          (status: 200, body: isUpload ? const {'Key': 'ok'} : const []);
      request.response
        ..statusCode = route.status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(route.body));
      await request.response.close();
    });
    client = supabase.SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
    );
    repository = BadgeAdminRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  group('liste des personnes', () {
    test('seuls les comptes actifs, triés sans tenir compte de la casse',
        () async {
      routes['rpc/staff_list_profiles'] = (
        status: 200,
        body: [
          {'id': 'a', 'first_name': 'zoé', 'status': 'active'},
          {
            'id': 'b',
            'first_name': 'Bob',
            'surnom': 'alpha',
            'status': 'active'
          },
          {'id': 'c', 'first_name': 'Inactif', 'status': 'archived'},
          {'id': 'd', 'first_name': ' ', 'is_goalkeeper': true},
        ],
      );

      final people = await repository.fetchActiveProfiles();

      expect(people.map((p) => p.name), ['alpha', 'Compte sans nom', 'zoé']);
      expect(people.firstWhere((p) => p.id == 'd').isGoalkeeper, isTrue);
      expect(people.any((p) => p.id == 'c'), isFalse);
    });

    test('réponse vide : liste vide, sans erreur', () async {
      routes['rpc/staff_list_profiles'] = (status: 200, body: const []);
      expect(await repository.fetchActiveProfiles(), isEmpty);
    });
  });

  group('texte du badge', () {
    test('le nom et le descriptif sont envoyés sans espaces autour', () async {
      await repository.updateBadgeText(
        badgeCode: 'but_10',
        name: '  Buteur  ',
        description: ' 10 buts marqués ',
      );
      expect(lastRpcParams('staff_update_badge_text'), {
        'p_badge_code': 'but_10',
        'p_name': 'Buteur',
        'p_description': '10 buts marqués',
      });
    });

    test('un refus du serveur (non admin, texte vide) remonte', () async {
      routes['rpc/staff_update_badge_text'] = (
        status: 403,
        body: {'message': 'réservé aux administrateurs'},
      );
      await expectLater(
        repository.updateBadgeText(
          badgeCode: 'but_10',
          name: '',
          description: '',
        ),
        throwsA(isA<supabase.PostgrestException>()),
      );
    });
  });

  group('seuil du badge', () {
    test('renvoie le seuil enregistré par le serveur', () async {
      routes['rpc/staff_update_badge_threshold'] = (
        status: 200,
        body: {'threshold': 15},
      );
      final saved = await repository.updateBadgeThreshold(
        badgeCode: 'but_10',
        threshold: 15,
      );
      expect(saved, 15);
      expect(lastRpcParams('staff_update_badge_threshold'), {
        'p_badge_code': 'but_10',
        'p_threshold': 15,
      });
    });

    test('une réponse sans seuil est une erreur, pas un succès silencieux',
        () async {
      routes['rpc/staff_update_badge_threshold'] =
          (status: 200, body: {'ok': true});
      await expectLater(
        repository.updateBadgeThreshold(badgeCode: 'but_10', threshold: 15),
        throwsStateError,
      );
    });

    test('un seuil refusé par le serveur remonte', () async {
      routes['rpc/staff_update_badge_threshold'] = (
        status: 400,
        body: {'message': 'seuil invalide'},
      );
      await expectLater(
        repository.updateBadgeThreshold(badgeCode: 'but_10', threshold: 0),
        throwsA(isA<supabase.PostgrestException>()),
      );
    });
  });

  group('création d’un badge manuel', () {
    test('une image vide est refusée avant tout envoi', () async {
      await expectLater(
        repository.createCustomBadge(name: 'Test', imageBytes: Uint8List(0)),
        throwsArgumentError,
      );
      expect(requests, isEmpty);
    });

    test('code dérivé du nom, couleur orange des badges mystère', () async {
      await repository.createCustomBadge(
        name: 'Star  du Match!',
        imageBytes: Uint8List.fromList([1, 2, 3]),
        description: 'Bravo',
      );
      final params = lastRpcParams('staff_create_badge');
      expect(params['p_code'], startsWith('custom_star_du_match_'));
      expect(params['p_color'], kCustomBadgeColorHex);
      expect(params['p_description'], 'Bravo');
      expect(params['p_image_url'], contains('/badge-images/custom/'));
    });

    test('nom sans lettre ni chiffre : code de secours « badge »', () async {
      await repository.createCustomBadge(
        name: '???',
        imageBytes: Uint8List.fromList([1]),
      );
      expect(
        lastRpcParams('staff_create_badge')['p_code'],
        startsWith('custom_badge_'),
      );
    });

    test('si la création échoue, l’image envoyée est supprimée', () async {
      routes['rpc/staff_create_badge'] = (
        status: 403,
        body: {'message': 'réservé aux administrateurs'},
      );
      await expectLater(
        repository.createCustomBadge(
          name: 'Test',
          imageBytes: Uint8List.fromList([1, 2]),
        ),
        throwsA(isA<supabase.PostgrestException>()),
      );
      expect(
        requests.any(
          (r) => r.method == 'DELETE' && r.path.startsWith('storage/object/'),
        ),
        isTrue,
        reason: 'le fichier tout juste envoyé doit être retiré du stockage',
      );
    });
  });

  test('décerner un badge envoie le code et le profil', () async {
    await repository.awardBadge('but_10', 'profil-1');
    expect(lastRpcParams('staff_award_badge'), {
      'p_profile_id': 'profil-1',
      'p_badge_code': 'but_10',
    });
  });

  test('badge inconnu : personne ne le possède', () async {
    routes['badges'] = (status: 200, body: const []);
    expect(await repository.fetchAwardees('inconnu'), isEmpty);
  });

  test('une image qui n’est pas hébergée chez nous est refusée', () async {
    await expectLater(
      repository.downloadBadgeImage('https://exemple.test/autre.png'),
      throwsStateError,
    );
    expect(requests, isEmpty);
  });
}

Object? _tryJson(String raw) {
  try {
    return jsonDecode(raw);
  } catch (_) {
    return raw;
  }
}
