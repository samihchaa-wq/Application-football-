import 'package:petit_filet/core/network/fetch_all_rows.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Désigne le joueur dont on ouvre la fiche.
///
/// Les statistiques relient un joueur d'une saison à l'autre par son nom
/// complet et son poste ; un compte, quand il existe, l'identifie plus sûrement
/// encore. Le classement des pronostics ne connaît que le compte : la clé
/// accepte donc l'un ou l'autre, ou les deux.
typedef PlayerCardKey = ({
  String? profileId,
  String fullName,
  bool isGoalkeeper,
});

/// Un match validé auquel le joueur a pris part.
class PlayerMatchLine {
  const PlayerMatchLine({
    required this.matchId,
    required this.date,
    required this.opponentName,
    required this.ownScore,
    required this.opponentScore,
    required this.isHome,
    required this.matchType,
    required this.goals,
    required this.assists,
    required this.isManOfTheMatch,
  });

  final String matchId;
  final DateTime date;
  final String opponentName;
  final int ownScore;
  final int opponentScore;
  final bool isHome;
  final String? matchType;
  final int goals;
  final int assists;
  final bool isManOfTheMatch;

  /// « V », « N » ou « D », vu de l'équipe du club.
  String get result => ownScore > opponentScore
      ? 'V'
      : ownScore == opponentScore
          ? 'N'
          : 'D';

  /// Score dans l'ordre domicile – extérieur, comme la fiche du match : une
  /// victoire 5-0 à l'extérieur s'écrit 0-5.
  String get scoreLabel =>
      isHome ? '$ownScore-$opponentScore' : '$opponentScore-$ownScore';
}

/// Ce que la fiche affiche en plus des statistiques par période : l'identité
/// du joueur dans l'effectif et ses derniers matchs suivis dans l'application.
class PlayerCardDetails {
  const PlayerCardDetails({
    required this.firstName,
    this.nickname,
    required this.photoUrl,
    required this.profileId,
    required this.recentMatches,
  });

  /// `null` quand aucune fiche d'effectif ne correspond (par exemple un
  /// pronostiqueur qui ne joue pas).
  final String? firstName;

  /// Surnom du compte relié, `null` s'il n'y en a pas ou s'il répète le
  /// prénom.
  final String? nickname;
  final String? photoUrl;
  final String? profileId;

  /// Matchs amicaux et de championnat, du plus récent au plus ancien.
  final List<PlayerMatchLine> recentMatches;
}

/// Les chiffres d'un joueur sur une saison, pour le graphique d'évolution de
/// sa fiche.
class PlayerSeasonStats {
  const PlayerSeasonStats({
    required this.seasonName,
    required this.isCurrent,
    required this.matchesPlayed,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.goals,
    required this.hdm,
  });

  /// Une saison sans match, entre deux saisons jouées.
  const PlayerSeasonStats.empty(this.seasonName)
      : isCurrent = false,
        matchesPlayed = 0,
        wins = 0,
        draws = 0,
        losses = 0,
        goals = 0,
        hdm = 0;

  factory PlayerSeasonStats.fromRow(Map<String, dynamic> row) {
    int count(String key) => (row[key] as num?)?.toInt() ?? 0;
    return PlayerSeasonStats(
      seasonName: (row['season_name'] ?? '').toString(),
      isCurrent: row['is_current'] == true,
      matchesPlayed: count('matches_played'),
      wins: count('wins'),
      draws: count('draws'),
      losses: count('losses'),
      goals: count('goals'),
      hdm: count('hdm'),
    );
  }

  /// « 2023-2024 ».
  final String seasonName;

  /// La saison ouverte, encore en cours.
  final bool isCurrent;
  final int matchesPlayed;
  final int wins;
  final int draws;
  final int losses;
  final int goals;
  final int hdm;
}

final _seasonName = RegExp(r'^(\d{4})-\d{4}$');

/// Les saisons de la première à la dernière jouée : une saison manquée entre
/// deux autres apparaît, vide, pour que l'absence se voie sur le graphique.
List<PlayerSeasonStats> withMissedSeasons(List<PlayerSeasonStats> seasons) {
  final byStartYear = <int, PlayerSeasonStats>{};
  for (final season in seasons) {
    final match = _seasonName.firstMatch(season.seasonName);
    // Un nom inattendu : rien à combler sans risque de se tromper.
    if (match == null) return seasons;
    byStartYear[int.parse(match[1]!)] = season;
  }
  if (byStartYear.isEmpty) return seasons;
  final years = byStartYear.keys.toList()..sort();
  return [
    for (var year = years.first; year <= years.last; year++)
      byStartYear[year] ?? PlayerSeasonStats.empty('$year-${year + 1}'),
  ];
}

class PlayerCardRepository {
  PlayerCardRepository(this._client);

  final SupabaseClient _client;

  /// Les derniers matchs officiels, d'une saison à l'autre si besoin.
  static const recentMatchLimit = 5;

  static const _playedStatuses = ['termine', 'archive'];

  /// Les matchs « entre nous » ne comptent pas dans la forme.
  static const _officialTypes = ['amical', 'championnat'];

  /// La clé de fiche d'un joueur de la saison, depuis son identifiant de
  /// joueur de saison (celui d'une composition). `null` si on ne le retrouve
  /// pas (invité, archive, coach).
  Future<PlayerCardKey?> keyForSeasonPlayer(String seasonPlayerId) async {
    final row = await _client
        .from('season_players')
        .select('first_name, last_name, is_goalkeeper, is_coach, profile_id')
        .eq('id', seasonPlayerId)
        .maybeSingle();
    if (row == null || row['is_coach'] == true) return null;
    final fullName =
        '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}'.trim();
    final profileId = row['profile_id']?.toString();
    if (fullName.isEmpty && profileId == null) return null;
    return (
      profileId: profileId,
      fullName: fullName,
      isGoalkeeper: row['is_goalkeeper'] == true,
    );
  }

  Future<PlayerCardDetails> fetch(PlayerCardKey key) async {
    final rows = await fetchAllRows(
      () => _client.from('season_players').select('''
      id,
      first_name,
      last_name,
      is_goalkeeper,
      is_coach,
      profile_id,
      photo_url,
      player_id,
      joined_at,
      profiles!season_players_profile_id_fkey(first_name, surnom, photo_url)
    ''').order('id'),
    );

    final wantedName = nameKey(key.fullName);
    final all = [
      for (final raw in rows) Map<String, dynamic>.from(raw),
    ];
    final found = all.where((row) {
      if (row['is_coach'] == true) return false;
      final profileId = row['profile_id']?.toString();
      if (key.profileId != null && profileId == key.profileId) return true;
      if (wantedName.isEmpty) return false;
      final fullName = nameKey(
        '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}',
      );
      return fullName == wantedName &&
          (row['is_goalkeeper'] == true) == key.isGoalkeeper;
    });
    // `player_id` suit la même personne d'une saison à l'autre : on récupère
    // ainsi ses saisons passées même s'il a changé de nom ou de compte.
    final playerIds = {
      for (final row in found)
        if (row['player_id'] != null) row['player_id'].toString(),
    };
    final foundIds = {for (final row in found) row['id'].toString()};
    final matching = all
        .where(
          (row) =>
              foundIds.contains(row['id'].toString()) ||
              playerIds.contains(row['player_id']?.toString()),
        )
        .toList()
      // La fiche la plus récente porte le nom et la photo d'aujourd'hui.
      ..sort(
        (a, b) => (b['joined_at'] ?? '')
            .toString()
            .compareTo((a['joined_at'] ?? '').toString()),
      );

    if (matching.isEmpty) {
      return PlayerCardDetails(
        firstName: null,
        photoUrl: null,
        profileId: key.profileId,
        recentMatches: const [],
      );
    }

    final latest = matching.first;
    final profile = latest['profiles'] is Map
        ? Map<String, dynamic>.from(latest['profiles'] as Map)
        : const <String, dynamic>{};

    final firstName = _firstName(latest, profile);
    final nickname = capitalizePersonName(profile['surnom']?.toString() ?? '');
    return PlayerCardDetails(
      firstName: firstName,
      nickname:
          nickname.isEmpty || nickname.toLowerCase() == firstName.toLowerCase()
              ? null
              : nickname,
      photoUrl: _firstNonEmpty(profile['photo_url'], latest['photo_url']),
      profileId: latest['profile_id']?.toString() ?? key.profileId,
      recentMatches: await _recentMatches([
        for (final row in matching) row['id'].toString(),
      ]),
    );
  }

  /// Ses chiffres saison par saison, archive comprise, dans l'ordre.
  Future<List<PlayerSeasonStats>> fetchSeasons(PlayerCardKey key) async {
    final rows = await _client.rpc(
      'get_player_season_statistics',
      params: {
        'p_full_name': key.fullName,
        'p_is_goalkeeper': key.isGoalkeeper,
        'p_profile_id': key.profileId,
      },
    );
    return withMissedSeasons([
      for (final raw in rows as List)
        PlayerSeasonStats.fromRow(Map<String, dynamic>.from(raw as Map)),
    ]);
  }

  Future<List<PlayerMatchLine>> _recentMatches(List<String> ids) async {
    // Même définition de « match joué » que les statistiques : présent,
    // auteur d'une ligne de stats ou élu Homme du match.
    //
    // Seuls les derniers de chaque liste sont demandés : un joueur de cinq
    // saisons a plus de matchs que l'adresse d'une demande ne peut en porter.
    Future<PostgrestList> latest(String table, String columns) => _client
        .from(table)
        .select('$columns, matches!inner(match_date)')
        .inFilter('season_player_id', ids)
        .inFilter('matches.status', _playedStatuses)
        .inFilter('matches.match_type', _officialTypes)
        .order('matches(match_date)')
        .order('match_id')
        .limit(recentMatchLimit);
    final results = await Future.wait([
      latest('match_player_stats', 'match_id, goals, assists'),
      latest('match_man_of_match', 'match_id'),
      latest('match_attendance', 'match_id'),
    ]);

    final goals = <String, int>{};
    final assists = <String, int>{};
    for (final raw in results[0]) {
      final row = Map<String, dynamic>.from(raw);
      final id = row['match_id'].toString();
      goals[id] = (goals[id] ?? 0) + ((row['goals'] as num?)?.toInt() ?? 0);
      assists[id] =
          (assists[id] ?? 0) + ((row['assists'] as num?)?.toInt() ?? 0);
    }
    final motm = {
      for (final raw in results[1]) raw['match_id'].toString(),
    };
    final matchIds = {
      ...goals.keys,
      ...motm,
      for (final raw in results[2]) raw['match_id'].toString(),
    };
    if (matchIds.isEmpty) return const [];

    final matches = await _client
        .from('matches')
        .select('''
          id, match_date, match_type, location, score_as_grinta, score_adverse,
          opponents(name)
        ''')
        .inFilter('id', matchIds.toList())
        .order('match_date', ascending: false)
        .order('id', ascending: false)
        .limit(recentMatchLimit);

    return [
      for (final raw in matches as List)
        _matchLine(
          Map<String, dynamic>.from(raw as Map),
          goals: goals,
          assists: assists,
          motm: motm,
        ),
    ];
  }

  PlayerMatchLine _matchLine(
    Map<String, dynamic> row, {
    required Map<String, int> goals,
    required Map<String, int> assists,
    required Set<String> motm,
  }) {
    final id = row['id'].toString();
    final opponent = row['opponents'] is Map
        ? (row['opponents'] as Map)['name']?.toString()
        : null;
    return PlayerMatchLine(
      matchId: id,
      date: DateTime.tryParse('${row['match_date']}') ?? DateTime(1970),
      opponentName: (opponent == null || opponent.trim().isEmpty)
          ? 'Adversaire'
          : opponent.trim(),
      ownScore: (row['score_as_grinta'] as num?)?.toInt() ?? 0,
      opponentScore: (row['score_adverse'] as num?)?.toInt() ?? 0,
      isHome: row['location']?.toString() != 'exterieur',
      matchType: row['match_type']?.toString(),
      goals: goals[id] ?? 0,
      assists: assists[id] ?? 0,
      isManOfTheMatch: motm.contains(id),
    );
  }

  // Le vrai prénom (le surnom s'affiche à part) : celui du compte, puis celui
  // saisi par l'admin.
  String _firstName(Map<String, dynamic> row, Map<String, dynamic> profile) {
    for (final candidate in [
      profile['first_name'],
      row['first_name'],
      row['last_name'],
    ]) {
      final name = capitalizePersonName(candidate?.toString() ?? '');
      if (name.isNotEmpty) return name;
    }
    return 'Joueur';
  }

  String? _firstNonEmpty(Object? a, Object? b) {
    for (final value in [a, b]) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
  }
}

final playerCardRepositoryProvider = Provider<PlayerCardRepository>((ref) {
  return PlayerCardRepository(ref.watch(supabaseClientProvider));
});

final playerCardDetailsProvider =
    FutureProvider.autoDispose.family<PlayerCardDetails, PlayerCardKey>(
  (ref, key) => ref.watch(playerCardRepositoryProvider).fetch(key),
);

/// Le détail par saison suit la ligne Carrière : il se recharge chaque fois
/// qu'elle se recharge (match validé, retour dans l'application, tirer pour
/// rafraîchir), pour que la somme des saisons retombe toujours dessus.
final playerSeasonStatsProvider =
    FutureProvider.autoDispose.family<List<PlayerSeasonStats>, PlayerCardKey>(
  (ref, key) async {
    await ref.watch(statisticsPeriodProvider(StatisticsPeriod.allTime).future);
    return ref.watch(playerCardRepositoryProvider).fetchSeasons(key);
  },
);

/// Badges gagnés par un autre membre, tels qu'on peut les montrer sur sa
/// fiche.
///
/// Tous les badges gagnés apparaissent, secrets compris : un secret ne l'est
/// que tant qu'il n'est pas gagné. Le chiffre personnel d'un badge (cumul
/// réel, record de saison) n'est lisible que par son titulaire : un palier
/// affiche donc son propre seuil, et un titre n'affiche pas de chiffre.
List<ArmoireBadge> publicEarnedBadges({
  required List<BadgeDef> catalog,
  required Map<String, DateTime> earnedAt,
}) {
  return [
    for (final def in catalog)
      if (earnedAt.containsKey(def.code))
        ArmoireBadge(
          def: def,
          state: BadgeState.validated,
          displayValue: def.kind == 'tier' ? def.threshold : null,
          awardedAt: earnedAt[def.code],
        ),
  ]..sort((a, b) => a.def.sortOrder.compareTo(b.def.sortOrder));
}

/// Les badges gagnés par le titulaire du compte [profileId].
///
/// Sur sa propre fiche, le joueur retrouve exactement ses badges validés de
/// l'armoire, secrets, chiffres et étoiles compris.
final playerCardBadgesProvider =
    FutureProvider.autoDispose.family<List<ArmoireBadge>, String>(
  (ref, profileId) async {
    final client = ref.watch(supabaseClientProvider);
    final badges = ref.watch(badgeRepositoryProvider);
    if (client.auth.currentUser?.id == profileId) {
      return (await badges.fetchArmoire(profileId)).validated;
    }
    final catalog = await badges.fetchCatalog();
    final rows = await client
        .from('profile_badges')
        .select('awarded_at, badges(code)')
        .eq('profile_id', profileId);
    final earnedAt = <String, DateTime>{};
    for (final raw in rows as List) {
      final row = Map<String, dynamic>.from(raw as Map);
      final badge = row['badges'];
      final code = badge is Map ? badge['code']?.toString() : null;
      if (code == null) continue;
      earnedAt[code] =
          DateTime.tryParse(row['awarded_at']?.toString() ?? '') ?? DateTime(0);
    }
    return publicEarnedBadges(catalog: catalog, earnedAt: earnedAt);
  },
);
