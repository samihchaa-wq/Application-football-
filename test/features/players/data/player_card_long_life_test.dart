import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;

/// Cinq saisons complètes : le serveur refuse une adresse trop longue. La
/// fiche doit s'ouvrir quand même, avec les cinq derniers matchs.
void main() {
  test('la fiche d’un joueur de 250 matchs s’ouvre', () async {
    String id(int i) =>
        '00000000-0000-4000-8000-${i.toString().padLeft(12, '0')}';
    String day(int i) => DateTime.utc(2026, 6, 1)
        .subtract(Duration(days: i))
        .toIso8601String()
        .substring(0, 10);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final uri = request.uri;
      final query = uri.queryParameters;
      final response = request.response..headers.contentType = ContentType.json;
      if (uri.toString().length > 8000) {
        response.statusCode = 414;
        response.write('{"message":"URI too long"}');
      } else {
        final table = uri.pathSegments.last;
        // Du plus récent au plus ancien, comme demandé au serveur.
        Object rows = switch (table) {
          'season_players' => [
              {
                'id': 'sp1',
                'first_name': 'Karim',
                'last_name': 'Benali',
                'is_goalkeeper': false,
                'is_active': true,
                'profile_id': 'p1',
                'season_id': 's1',
                'seasons': {'name': '2025-2026', 'status': 'open'},
                'profiles': {'first_name': 'Karim', 'last_name': 'Benali'},
              },
            ],
          'match_attendance' => [
              for (var i = 0; i < 250; i++) {'match_id': id(i)},
            ],
          'match_player_stats' => [
              for (var i = 0; i < 250; i += 2)
                {'match_id': id(i), 'goals': 1, 'assists': 0},
            ],
          'match_man_of_match' => [
              {'match_id': id(3)},
            ],
          'matches' => [
              for (var i = 0; i < 250; i++)
                if (query['id']!.contains(id(i)))
                  {
                    'id': id(i),
                    'match_date': day(i),
                    'match_type': 'championnat',
                    'location': 'domicile',
                    'score_as_grinta': 2,
                    'score_adverse': 1,
                    'opponents': {'name': 'FC Voisin'},
                  },
            ],
          _ => const <Object>[],
        };
        final limit = int.tryParse(query['limit'] ?? '');
        if (rows is List && limit != null) {
          rows = rows.take(min(limit, rows.length)).toList();
        }
        response.write(jsonEncode(rows));
      }
      await response.close();
    });
    addTearDown(() => server.close(force: true));
    final client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);

    final details = await PlayerCardRepository(client).fetch(
      (
        fullName: 'Karim Benali',
        isGoalkeeper: false,
        profileId: 'p1',
      ),
    );

    expect(
      details.recentMatches.map((match) => match.matchId),
      [for (var i = 0; i < 5; i++) id(i)],
    );
    expect(details.recentMatches.map((match) => match.goals), [1, 0, 1, 0, 1]);
    expect(details.recentMatches[3].isManOfTheMatch, isTrue);
  });
}
