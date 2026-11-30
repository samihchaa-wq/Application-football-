import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/sports_management/data/guest_players_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

typedef _Request = ({String path, Object? body});

/// Invités d'un match : le dépôt appelle les bonnes fonctions du serveur avec
/// des paramètres nettoyés (espaces, raison vide) et lit les réponses sans
/// planter quand le serveur renvoie une liste absente ou vide.
void main() {
  late HttpServer server;
  late List<_Request> requests;
  late Object responseBody;
  late supabase.SupabaseClient client;
  late SupabaseGuestPlayersRepository repository;

  Map<String, dynamic> params() =>
      Map<String, dynamic>.from(requests.single.body! as Map);

  setUp(() async {
    requests = [];
    responseBody = <String, dynamic>{};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      requests.add((
        path: request.uri.path.replaceFirst('/rest/v1/', ''),
        body: raw.isEmpty ? null : jsonDecode(raw),
      ));
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(responseBody));
      await request.response.close();
    });
    client = supabase.SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
    );
    repository = SupabaseGuestPlayersRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  Map<String, dynamic> guestRow(String id, {bool reusable = true}) => {
        'guest_player_id': id,
        'first_name': 'Jo',
        'last_name': 'Test',
        'display_name': 'Jo T.',
        'is_goalkeeper': false,
        'is_reusable': reusable,
        'photo_url': '  ',
      };

  test('catalogue : actifs et archivés séparés, photo vide ignorée', () async {
    responseBody = {
      'guests': [guestRow('g1'), guestRow('g2', reusable: false)],
    };

    final catalog = await repository.fetchCatalog(includeArchived: false);

    expect(requests.single.path, 'rpc/admin_get_guest_players');
    expect(params(), {'p_include_archived': false});
    expect(catalog.active.map((g) => g.id), ['g1']);
    expect(catalog.archived.map((g) => g.id), ['g2']);
    expect(catalog.guests.first.photoUrl, isNull);
  });

  test('catalogue : réponse sans liste = catalogue vide, sans erreur',
      () async {
    responseBody = <String, dynamic>{};
    final catalog = await repository.fetchCatalog();
    expect(catalog.guests, isEmpty);
    expect(params(), {'p_include_archived': true});
  });

  test('créer un invité : prénom nettoyé, nom et raison vides = null',
      () async {
    responseBody = {
      'match_guests': {'match_id': 'm1', 'guests': []},
    };

    final result = await repository.createAndAddGuest(
      matchId: 'm1',
      firstName: '  Jo  ',
      lastName: '   ',
      reason: '',
    );

    expect(requests.single.path, 'rpc/admin_add_or_reuse_match_guest');
    expect(params(), {
      'p_match_id': 'm1',
      'p_guest_player_id': null,
      'p_first_name': 'Jo',
      'p_last_name': null,
      'p_is_goalkeeper': false,
      'p_reason': null,
    });
    expect(result.matchId, 'm1');
    expect(result.guests, isEmpty);
  });

  test('ajouter un invité existant : ne crée pas de nouvel invité', () async {
    responseBody = {
      'match_guests': {
        'match_id': 'm1',
        'guests': [
          {
            'participant_id': 'p1',
            'guest_player_id': 'g1',
            'display_name': 'Jo T.',
            'selection_status': 'selected',
          },
        ],
      },
    };

    final result = await repository.addExistingGuest(
      matchId: 'm1',
      guestPlayerId: 'g1',
      reason: ' dépannage ',
    );

    expect(params()['p_guest_player_id'], 'g1');
    expect(params()['p_first_name'], isNull);
    expect(params()['p_reason'], 'dépannage');
    expect(result.guests.single.participantId, 'p1');
    expect(result.guests.single.selectionStatus, 'selected');
  });

  test('retirer un invité : envoie l’identifiant du participant', () async {
    responseBody = {'match_id': 'm1', 'guests': []};

    final result = await repository.removeGuest(
      matchId: 'm1',
      participantId: 'p1',
    );

    expect(requests.single.path, 'rpc/admin_remove_match_guest');
    expect(params(), {
      'p_match_id': 'm1',
      'p_participant_id': 'p1',
      'p_reason': null,
    });
    expect(result.guests, isEmpty);
  });

  test('archiver / réactiver un invité', () async {
    responseBody = {
      'guests': [guestRow('g1', reusable: false)],
    };

    final catalog = await repository.setArchived(
      guestPlayerId: 'g1',
      archived: true,
    );

    expect(requests.single.path, 'rpc/admin_set_guest_archived');
    expect(params(), {
      'p_guest_player_id': 'g1',
      'p_archived': true,
      'p_reason': null,
    });
    expect(catalog.archived.single.id, 'g1');
  });

  test('une erreur du serveur est propagée à l’appelant', () async {
    await server.close(force: true);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response
        ..statusCode = 403
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'message': 'réservé aux administrateurs'}));
      await request.response.close();
    });
    final denied = SupabaseGuestPlayersRepository(
      supabase.SupabaseClient(
        'http://127.0.0.1:${server.port}',
        'test-key',
        authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
      ),
    );

    expect(
      denied.removeGuest(matchId: 'm1', participantId: 'p1'),
      throwsA(isA<supabase.PostgrestException>()),
    );
  });

  test('photo : un fichier qui n’est pas une image est refusé', () async {
    await expectLater(
      repository.uploadGuestPhoto(
        guestPlayerId: 'g1',
        bytes: Uint8List.fromList(utf8.encode('pas une image')),
        fileExt: 'png',
      ),
      throwsA(anything),
    );
    expect(requests, isEmpty);
  });
}
