import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/badges/data/badge_inbox_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('« vu » est noté à l’heure du serveur, pas à celle du téléphone',
      () async {
    Map<String, dynamic>? saved;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      saved = jsonDecode(await utf8.decoder.bind(request).join())
          as Map<String, dynamic>;
      request.response.statusCode = 201;
      await request.response.close();
    });
    final client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    await client.auth.recoverSession(jsonEncode(_session()));
    // Le téléphone avance de deux heures.
    final phone = DateTime.now();
    ServerClock.calibrate(
      serverNow: phone.subtract(const Duration(hours: 2)),
      sentAt: phone,
      receivedAt: phone,
    );
    addTearDown(() async {
      ServerClock.reset();
      await client.dispose();
      await server.close(force: true);
    });

    await BadgeInboxRepository(client).markSeen();

    final seenThrough = DateTime.parse(saved!['seen_through'] as String);
    expect(
      phone.difference(seenThrough).inMinutes,
      closeTo(120, 1),
      reason: 'sinon un badge gagné dans les deux heures n’est pas signalé',
    );
  });
}

Map<String, dynamic> _session() {
  String part(Map<String, dynamic> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
  return {
    'access_token':
        '${part({'alg': 'HS256'})}.${part({'sub': 'joueur', 'exp': exp})}.x',
    'refresh_token': 'renouvellement',
    'token_type': 'bearer',
    'expires_in': 3600,
    'expires_at': exp,
    'user': {
      'id': 'joueur',
      'aud': 'authenticated',
      'created_at': '2026-01-01T00:00:00Z',
      'app_metadata': <String, dynamic>{},
      'user_metadata': <String, dynamic>{},
    },
  };
}
