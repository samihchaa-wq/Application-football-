import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Réglages du club côté appli : ce qui est envoyé au serveur, et comment les
/// réponses douteuses sont refusées. Un petit serveur local joue la base.
void main() {
  late HttpServer server;
  late supabase.SupabaseClient client;
  late ClubRepository repository;
  late List<({String path, Object? body})> requests;
  late Map<String, (int, Object?)> routes;

  setUp(() async {
    requests = [];
    routes = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      final path = request.uri.path
          .replaceFirst('/rest/v1/', '')
          .replaceFirst('/functions/v1/', 'fn/');
      requests.add((path: path, body: raw.isEmpty ? null : jsonDecode(raw)));
      final route = routes[path] ?? (200, null);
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
    repository = ClubRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  const club = {
    'id': 'c1',
    'name': 'FC Test',
    'short_name': 'FCT',
    'invite_code': 'ABCD2345',
    'primary_color': '#112233',
    'secondary_color': '#445566',
    'timezone': 'Europe/Paris',
  };

  Map<String, Object?> rule(String key, int value) => {
        'key': key,
        'label': key,
        'description': '',
        'unit': '',
        'group': 'g',
        'default': 5,
        'min': 0,
        'max': 10,
        'value': value,
      };

  group('identité et couleurs', () {
    test('le nom est envoyé sans espaces autour', () async {
      routes['rpc/admin_update_club_identity'] = (200, club);
      final result = await repository.updateIdentity(
        name: '  FC Test ',
        shortName: ' FCT ',
      );
      expect(result.name, 'FC Test');
      expect(
          requests.single.body, {'p_name': 'FC Test', 'p_short_name': 'FCT'});
    });

    test('un fichier qui n’est pas une image n’est jamais envoyé comme logo',
        () async {
      await expectLater(
        repository.uploadLogo(utf8.encode('pas une image'), 'png', 'c1'),
        throwsFormatException,
      );
      expect(requests, isEmpty);
    });

    test('une réponse qui n’est pas un club est refusée', () async {
      routes['rpc/admin_update_club_identity'] = (200, 'ok');
      await expectLater(
        repository.updateIdentity(name: 'a', shortName: 'b'),
        throwsStateError,
      );
      routes['rpc/admin_update_club_colors'] = (200, null);
      await expectLater(
        repository.updateColors(primary: '#000000', secondary: '#ffffff'),
        throwsStateError,
      );
    });

    test('le code d’invitation vide est refusé', () async {
      routes['rpc/admin_regenerate_club_invite_code'] = (200, '');
      await expectLater(repository.regenerateInviteCode(), throwsStateError);
      routes['rpc/admin_regenerate_club_invite_code'] = (200, 'WXYZ6789');
      expect(await repository.regenerateInviteCode(), 'WXYZ6789');
    });
  });

  group('effectif habituel', () {
    test('hors de 1 à 30, rien n’est envoyé', () async {
      await expectLater(
        repository.updateUsualSquadSize(0),
        throwsA(isA<RangeError>()),
      );
      await expectLater(
        repository.updateUsualSquadSize(31),
        throwsA(isA<RangeError>()),
      );
      expect(requests, isEmpty);
    });

    test('le serveur doit confirmer exactement la valeur demandée', () async {
      routes['rpc/admin_set_club_usual_squad_size'] = (200, 12);
      expect(await repository.updateUsualSquadSize(12), 12);
      routes['rpc/admin_set_club_usual_squad_size'] = (200, 14);
      await expectLater(repository.updateUsualSquadSize(12), throwsStateError);
    });
  });

  group('coordonnées', () {
    test('aucune ligne : coordonnées vides, pas d’erreur', () async {
      routes['club_settings'] = (200, null);
      final contact = await repository.fetchContact();
      expect(contact.email, isNull);
    });

    test('réponse inattendue à l’enregistrement : erreur claire', () async {
      routes['rpc/admin_set_club_contact'] = (200, 'ok');
      await expectLater(
        repository.updateContact(const ClubContact()),
        throwsStateError,
      );
    });
  });

  group('règles du club', () {
    test('liste vide ou mal formée : règles indisponibles', () async {
      routes['rpc/get_club_rules'] = (200, <Object?>[]);
      await expectLater(
        repository.fetchRules(),
        throwsA(isA<FormatException>()),
      );
      routes['rpc/get_club_rules'] = (200, ['pas une règle']);
      await expectLater(
        repository.fetchRules(),
        throwsA(isA<FormatException>()),
      );
    });

    test('changer une règle renvoie la liste à jour du serveur', () async {
      routes['rpc/admin_set_club_rule'] = (200, [rule('k', 7)]);
      final rules = await repository.setRule('k', 7);
      expect(rules.single.value, 7);
      expect(requests.single.body, {'p_key': 'k', 'p_value': 7});
      expect(requests.length, 1);
    });

    test('réponse sans liste : les règles sont relues', () async {
      routes['rpc/admin_set_club_rule'] = (200, null);
      routes['rpc/get_club_rules'] = (200, [rule('k', 5)]);
      final rules = await repository.setRule('k', null);
      expect(rules.single.value, 5);
      expect(requests.map((r) => r.path),
          ['rpc/admin_set_club_rule', 'rpc/get_club_rules']);
    });

    test('la date de dernière lecture n’existe qu’après les trois lectures',
        () async {
      expect(repository.configurationReadSince, isNull);
      routes['rpc/get_club_rules'] = (200, [rule('k', 5)]);
      await repository.fetchRules();
      expect(repository.configurationReadSince, isNull);
    });
  });

  group('rattachement d’un compte à un club', () {
    test('le message français du serveur est montré tel quel', () async {
      routes['fn/claim-club'] = (
        404,
        {'error': 'Code d’invitation inconnu. Vérifie-le avec ton club.'},
      );
      await expectLater(
        repository.claimClub(
          create: false,
          inviteCode: ' abcd-2345 ',
          firstName: ' Léa ',
          lastName: 'Martin',
          acceptedTermsVersion: '2026-12-01',
          ageConfirmation: AgeConfirmation.fifteenOrMore,
        ),
        throwsA(
          predicate((e) => '$e'.contains('Code d’invitation inconnu')),
        ),
      );
      expect(requests.single.body, containsPair('inviteCode', 'ABCD2345'));
      expect(requests.single.body, containsPair('firstName', 'Léa'));
      expect(requests.single.body, containsPair('mode', 'join'));
    });

    test('message serveur non français : texte de repli', () async {
      routes['fn/claim-club'] = (500, {'error': 'internal server error'});
      await expectLater(
        repository.claimClub(
          create: true,
          clubName: 'Mon Club',
          firstName: 'Léa',
          lastName: 'Martin',
          acceptedTermsVersion: '2026-12-01',
          acceptedClubContractVersion: '2026-12-13',
          ageConfirmation: AgeConfirmation.parentalConsent,
        ),
        throwsA(
          predicate((e) => '$e'.contains('Le rattachement au club a échoué')),
        ),
      );
      expect(requests.single.body, containsPair('mode', 'create'));
      expect(requests.single.body,
          containsPair('ageConfirmation', 'parental_consent'));
    });
  });
}
