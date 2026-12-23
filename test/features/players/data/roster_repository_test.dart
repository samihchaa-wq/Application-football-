import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

// Réponse « aucune ligne » à une requête qui attend une seule ligne.
const _none = {
  'code': 'PGRST116',
  'message': 'JSON object requested, multiple (or no) rows returned',
  'details': 'The result contains 0 rows',
};

typedef _Request = ({
  String method,
  String path,
  Map<String, String> query,
  Object? body,
});

/// Effectif : les fiches se rangent et s'affichent selon les mêmes priorités
/// que le serveur ; une fiche sans prénom est refusée avant tout envoi ; une
/// modification que le serveur n'a pas appliquée n'est jamais présentée comme
/// réussie ; une liaison qui échoue ne laisse pas de fiche en double.
void main() {
  late HttpServer server;
  late List<_Request> requests;
  late Map<String, Object> responses;
  late supabase.SupabaseClient client;
  late RosterRepository repository;

  Iterable<_Request> where(String method, String path) =>
      requests.where((r) => r.method == method && r.path == path);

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
      final key = '${request.method} $path';
      final body = responses[key] ?? responses[path] ?? const [];
      // Comme PostgREST : « aucune ligne » pour une réponse à objet unique.
      request.response
        ..headers.contentType = ContentType.json
        ..write(identical(body, _none) ? 'null' : jsonEncode(body));
      await request.response.close();
    });
    client = supabase.SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const supabase.AuthClientOptions(autoRefreshToken: false),
    );
    repository = RosterRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  group('lecture de l’effectif', () {
    test('rangé par nom affiché ; surnom > prénom du compte > fiche', () async {
      responses['season_players'] = [
        {
          'id': 'a',
          'first_name': 'zacharie',
          'last_name': '',
          'profile_id': 'pa',
          'profiles': {'first_name': 'Zach', 'surnom': 'Aigle'},
        },
        {
          'id': 'b',
          'first_name': 'bruno',
          'last_name': '',
          'profile_id': 'pb',
          'profiles': {'first_name': 'Bob', 'surnom': ''},
        },
        {'id': 'c', 'first_name': 'chloé', 'last_name': '', 'profiles': null},
      ];

      final roster = await repository.fetchRoster('s1');

      expect(roster.map((p) => p.displayName), ['Aigle', 'Bob', 'Chloé']);
      expect(roster.map((p) => p.id), ['a', 'b', 'c']);
      expect(where('GET', 'season_players').single.query['season_id'], 'eq.s1');
    });

    test('photo du compte avant celle de l’effectif, vides ignorées', () async {
      responses['season_players'] = [
        {
          'id': 'a',
          'first_name': 'A',
          'photo_url': 'effectif.jpg',
          'profiles': {'photo_url': 'compte.jpg'},
        },
        {
          'id': 'b',
          'first_name': 'B',
          'photo_url': 'effectif.jpg',
          'profiles': {'photo_url': '  '},
        },
        {'id': 'c', 'first_name': 'C', 'photo_url': ' '},
      ];

      final photos = {
        for (final p in await repository.fetchRoster('s1')) p.id: p.photoUrl,
      };

      expect(photos, {'a': 'compte.jpg', 'b': 'effectif.jpg', 'c': null});
    });

    test('actif par défaut quand l’information manque', () async {
      responses['season_players'] = [
        {'id': 'a', 'first_name': 'A'},
        {'id': 'b', 'first_name': 'B', 'is_active': false},
      ];
      final roster = await repository.fetchRoster('s1');
      expect(roster.map((p) => p.isActive), [true, false]);
    });

    test('fiche d’un compte supprimé : plus dans les listes', () async {
      responses['season_players'] = [
        {
          'id': 'supprime',
          'first_name': 'Ancien',
          'last_name': 'joueur 3',
          'is_active': false,
        },
        {'id': 'retire', 'first_name': 'Nino', 'is_active': false},
        {
          'id': 'encore-actif',
          'first_name': 'Ancien',
          'last_name': 'joueur',
          'is_active': true,
        },
      ];
      final roster = await repository.fetchRoster('s1');
      expect(roster.map((p) => p.id), ['encore-actif', 'retire']);
    });

    test('comptes à lier : actifs seulement, sans le compte système', () async {
      responses['profiles'] = [
        {'id': 'p1', 'first_name': 'Léa', 'surnom': null},
      ];
      final profiles = await repository.fetchLinkableProfiles();
      final query = where('GET', 'profiles').single.query;
      expect(query['status'], 'eq.active');
      expect(query['id'], startsWith('neq.00000000'));
      expect(profiles.single.firstName, 'Léa');
      expect(profiles.single.surnom, '');
    });

    test('aucune saison ouverte : null', () async {
      responses['seasons'] = const [];
      expect(await repository.openSeasonId(), isNull);
    });
  });

  group('ajouter ou modifier une fiche', () {
    test('un prénom vide est refusé sans rien envoyer', () async {
      await expectLater(
        repository.addPlayer(
          seasonId: 's1',
          firstName: '   ',
          isGoalkeeper: false,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.updatePlayer(
          id: 'a',
          firstName: '',
          isGoalkeeper: false,
        ),
        throwsArgumentError,
      );
      expect(requests, isEmpty);
    });

    test('la nouvelle fiche prend la place suivante, prénom nettoyé', () async {
      responses['GET season_players'] = [
        {'position': 7},
      ];
      await repository.addPlayer(
        seasonId: 's1',
        firstName: '  Nina ',
        isGoalkeeper: true,
      );
      final insert = where('POST', 'season_players').single.body! as Map;
      expect(insert['first_name'], 'Nina');
      expect(insert['position'], 8);
      expect(insert['is_goalkeeper'], isTrue);
      expect(insert['is_active'], isTrue);
      expect(insert['season_id'], 's1');
    });

    test('effectif vide : première position = 1', () async {
      responses['GET season_players'] = const [];
      await repository.addPlayer(
        seasonId: 's1',
        firstName: 'Nina',
        isGoalkeeper: false,
      );
      expect(
          (where('POST', 'season_players').single.body! as Map)['position'], 1);
    });

    test('modifier une fiche que le serveur n’a pas touchée = erreur',
        () async {
      responses['PATCH season_players'] = _none;
      await expectLater(
        repository.updatePlayer(
            id: 'a', firstName: 'Nina', isGoalkeeper: false),
        throwsStateError,
      );
    });
  });

  group('actions sur une fiche', () {
    test('activer, désactiver, supprimer : succès seulement si appliqué',
        () async {
      responses['PATCH season_players'] = {'id': 'a'};
      responses['DELETE season_players'] = {'id': 'a'};
      await repository.setActive(id: 'a', active: false);
      await repository.deletePlayer('a');
      expect(
        (where('PATCH', 'season_players').single.body! as Map)['is_active'],
        isFalse,
      );
      expect(where('DELETE', 'season_players').single.query['id'], 'eq.a');
    });

    test('rien n’a été modifié ou supprimé : erreur claire', () async {
      responses['PATCH season_players'] = _none;
      responses['DELETE season_players'] = _none;
      await expectLater(
        repository.setActive(id: 'a', active: true),
        throwsStateError,
      );
      await expectLater(repository.deletePlayer('a'), throwsStateError);
    });
  });

  group('liaison avec un compte', () {
    test('le serveur doit confirmer par « vrai »', () async {
      responses['rpc/staff_set_season_player_profile'] = true;
      await repository.setProfileLink(seasonPlayerId: 'a', profileId: 'p1');
      expect(
        where('POST', 'rpc/staff_set_season_player_profile').single.body,
        {'p_season_player_id': 'a', 'p_profile_id': 'p1'},
      );

      responses['rpc/staff_set_season_player_profile'] = false;
      await expectLater(
        repository.setProfileLink(seasonPlayerId: 'a'),
        throwsStateError,
      );
    });

    test('compte déjà dans l’effectif : la fiche existante est réactivée',
        () async {
      responses['GET season_players'] = [
        {'id': 'existante'},
      ];
      responses['PATCH season_players'] = {'id': 'existante'};
      await repository.addProfileToRoster(
        seasonId: 's1',
        profileId: 'p1',
        firstName: 'Léa',
      );
      expect(where('POST', 'season_players'), isEmpty);
      expect(
          where('PATCH', 'season_players').single.query['id'], 'eq.existante');
    });

    test('liaison refusée : la fiche tout juste créée est supprimée', () async {
      responses['GET season_players'] = const [];
      responses['POST season_players'] = {'id': 'neuve'};
      responses['rpc/staff_set_season_player_profile'] = false;
      responses['DELETE season_players'] = {'id': 'neuve'};

      await expectLater(
        repository.addProfileToRoster(
          seasonId: 's1',
          profileId: 'p1',
          firstName: 'Léa',
        ),
        throwsStateError,
      );
      expect(where('DELETE', 'season_players').single.query['id'], 'eq.neuve');
    });
  });
}
