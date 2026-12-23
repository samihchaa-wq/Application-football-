import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/homonyms.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.profileId,
    required this.name,
    required this.matchPoints,
    required this.matchBons,
    required this.matchExacts,
    this.matchPronos,
  });

  final String profileId;
  final String name;

  /// Points bruts du pronostic de match (pour l'affichage détaillé).
  final double matchPoints;

  /// Statistiques matchs : bons vainqueurs et scores exacts trouvés.
  final int matchBons;
  final int matchExacts;

  /// Pronostics remplis sur des matchs terminés : la base sur laquelle Bons,
  /// Exacts et Points sont comptés. Nul tant que la base de données ne publie
  /// pas encore ce total.
  final int? matchPronos;
}

class LeaderboardRepository {
  LeaderboardRepository(this._client);

  final SupabaseClient _client;

  Future<List<LeaderboardEntry>> fetchCurrentLeaderboard() async {
    // Toutes les colonnes plutôt qu'une liste fixe : le nombre de pronostics
    // (match_pronos) arrive avec une migration livrée à part de l'application.
    // Une colonne nommée mais encore absente ferait échouer tout le
    // classement ; lue ainsi, elle reste simplement vide en attendant.
    final response = await _client
        .from('v_classement_general')
        .select()
        .order('match_points', ascending: false)
        .order('first_name');

    return _entries(response);
  }

  Future<List<LeaderboardEntry>> fetchPeriodLeaderboard(
    StatisticsPeriod period,
  ) async {
    final response = await _client
        .from('v_statistics_predictions')
        .select()
        .eq('period_key', period.databaseKey)
        .order('match_points', ascending: false)
        .order('first_name');
    return _entries(response);
  }

  Future<List<LeaderboardEntry>> _entries(List<dynamic> response) async {
    final rows = response
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);

    // Les statistiques nomment tout le monde par son vrai prénom, et n'ajoutent
    // l'initiale du nom que pour départager deux homonymes. Le surnom reste
    // réservé au Calendrier.
    final lastNames = await _lastNamesByProfile(
      rows.map((row) => row['profile_id'].toString()).toSet(),
    );
    final names = shortNames([
      for (final row in rows)
        (
          name: (row['first_name'] ?? '').toString().trim(),
          lastName: lastNames[row['profile_id'].toString()],
        ),
    ]);

    return rows.indexed.map((row) {
      final (index, map) = row;
      return LeaderboardEntry(
        profileId: map['profile_id'].toString(),
        name: names[index].isEmpty ? 'Compte sans nom' : names[index],
        matchPoints: (map['match_points'] as num?)?.toDouble() ?? 0,
        matchBons: (map['match_bons'] as num?)?.toInt() ?? 0,
        matchExacts: (map['match_exacts'] as num?)?.toInt() ?? 0,
        matchPronos: (map['match_pronos'] as num?)?.toInt(),
      );
    }).toList();
  }

  /// Nom de famille des membres qui sont aussi joueurs, lu sur l'effectif : le
  /// profil ne le publie pas. Un pronostiqueur
  /// qui n'a jamais été inscrit à l'effectif n'en a pas, il reste alors
  /// affiché sous son seul prénom.
  Future<Map<String, String>> _lastNamesByProfile(
    Set<String> profileIds,
  ) async {
    if (profileIds.isEmpty) return const {};
    final response = await _client
        .from('season_players')
        .select('profile_id,last_name')
        .inFilter('profile_id', profileIds.toList(growable: false));

    final lastNames = <String, String>{};
    for (final row in response as List) {
      final map = Map<String, dynamic>.from(row as Map);
      final profileId = map['profile_id']?.toString();
      final lastName = (map['last_name'] ?? '').toString().trim();
      if (profileId == null || profileId.isEmpty || lastName.isEmpty) continue;
      lastNames.putIfAbsent(profileId, () => lastName);
    }
    return lastNames;
  }
}

final leaderboardRepositoryProvider = Provider<LeaderboardRepository>((ref) {
  return LeaderboardRepository(ref.watch(supabaseClientProvider));
});

final leaderboardProvider = FutureProvider<List<LeaderboardEntry>>((ref) {
  return ref.watch(leaderboardRepositoryProvider).fetchCurrentLeaderboard();
});

final periodLeaderboardProvider =
    FutureProvider.family<List<LeaderboardEntry>, StatisticsPeriod>(
        (ref, period) {
  return ref
      .watch(leaderboardRepositoryProvider)
      .fetchPeriodLeaderboard(period);
});
