import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Pronostics : sans session valide, rien n'est lu ni envoyé ; un match
/// introuvable n'est pas une erreur.
void main() {
  late HttpServer server;
  late List<String> paths;
  late Object body;
  late supabase.SupabaseClient client;
  late PredictionsRepository repository;

  setUp(() async {
    paths = [];
    body = 'null';
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      await utf8.decoder.bind(request).join();
      paths.add(request.uri.path.replaceFirst('/rest/v1/', ''));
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
    repository = PredictionsRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('match introuvable : aucun pronostic, pas d’erreur', () async {
    expect(await repository.fetchMatchPrediction('inconnu'), isNull);
    expect(paths, ['matches']);
  });

  test('session expirée : lire un pronostic demande de se reconnecter',
      () async {
    body = jsonEncode({'id': 'm1', 'status': 'a_venir'});
    await expectLater(
      repository.fetchMatchPrediction('m1'),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('Reconnecte-toi'),
        ),
      ),
    );
    // Le pronostic personnel n'est jamais demandé sans identité.
    expect(paths, ['matches']);
  });

  test('session expirée : enregistrer un pronostic n’envoie rien', () async {
    await expectLater(
      repository.savePrediction(matchId: 'm1', scoreOwn: 2, scoreOpponent: 1),
      throwsStateError,
    );
    expect(paths, isEmpty);
  });
}
