import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/season_wrapped/domain/wrapped_stat_selection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Disponibilité du bilan de saison.
///
/// Le bouton reste visible jusqu'à 30 jours après l'ouverture de la saison
/// suivante : passé ce délai, la base cesse de servir le bilan et `available`
/// repasse à faux.
class SeasonWrappedState {
  const SeasonWrappedState({required this.available, this.seasonName});

  const SeasonWrappedState.unavailable()
      : available = false,
        seasonName = null;

  factory SeasonWrappedState.fromJson(Map<String, dynamic> json) {
    return SeasonWrappedState(
      available: json['available'] == true,
      seasonName: json['season_name']?.toString(),
    );
  }

  final bool available;
  final String? seasonName;
}

/// Un critère du bilan.
///
/// `rank` est nul quand le critère n'est pas classé : soit parce qu'il ne se
/// classe pas par nature (poste, détail victoires/nuls/défaites), soit parce
/// que le joueur n'atteint pas le nombre de matchs exigé pour une moyenne.
class SeasonWrappedStat {
  const SeasonWrappedStat({
    required this.label,
    required this.value,
    this.rank,
    this.note,
    this.option,
    String? shortLabel,
  }) : _shortLabel = shortLabel;

  final String label;
  final String value;
  final int? rank;
  final String? note;
  final WrappedStatOption? option;
  final String? _shortLabel;

  /// Intitulé court, pour la récapitulation où les neuf lignes doivent tenir
  /// côte à côte sans se faire couper.
  String get shortLabel => _shortLabel ?? label;

  bool get isRanked => rank != null;
}

/// La part de titularisations à un poste.
/// Un badge décroché pendant la saison.
class SeasonWrappedBadge {
  const SeasonWrappedBadge({
    required this.code,
    required this.name,
    required this.emoji,
  });

  factory SeasonWrappedBadge.fromJson(Map<String, dynamic> json) {
    return SeasonWrappedBadge(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      emoji: json['emoji']?.toString() ?? '',
    );
  }

  final String code;
  final String name;
  final String emoji;
}

class SeasonWrappedPosition {
  const SeasonWrappedPosition({required this.position, required this.share});

  factory SeasonWrappedPosition.fromJson(Map<String, dynamic> json) {
    return SeasonWrappedPosition(
      position: json['position']?.toString() ?? '',
      share: (json['share'] as num?)?.toInt() ?? 0,
    );
  }

  final String position;

  /// Pourcentage entier des titularisations du joueur à ce poste.
  final int share;
}

/// Une feuille du bilan : plusieurs critères qui se partagent en une image.
class SeasonWrappedSheet {
  const SeasonWrappedSheet({required this.title, required this.stats});

  final String title;
  final List<SeasonWrappedStat> stats;
}

/// Un joueur du onze type : son taux de victoire à ce poste.
class WrappedXiPlayer {
  const WrappedXiPlayer({
    required this.family,
    required this.name,
    required this.matches,
    required this.wins,
    required this.winPct,
    required this.isMe,
    this.photo,
  });

  final String family;
  final String name;
  final int matches;
  final int wins;
  final double winPct;
  final bool isMe;
  final String? photo;
}

/// Le onze type de l'année (TOTY) : à chaque poste du schéma le plus joué, le
/// joueur au meilleur taux de victoire à ce poste.
class WrappedXi {
  const WrappedXi({required this.formation, required this.players});

  final String formation;
  final List<WrappedXiPlayer> players;

  static WrappedXi? tryParse(Object? json) {
    if (json is! Map) return null;
    final raw = json['players'];
    if (raw is! List || raw.isEmpty) return null;
    final players = <WrappedXiPlayer>[
      for (final item in raw)
        if (item is Map)
          WrappedXiPlayer(
            family: item['family']?.toString() ?? '',
            name: item['name']?.toString() ?? '',
            matches: (item['matches'] as num?)?.toInt() ?? 0,
            wins: (item['wins'] as num?)?.toInt() ?? 0,
            winPct: (item['win_pct'] as num?)?.toDouble() ?? 0,
            isMe: item['is_me'] == true,
            photo: item['photo']?.toString(),
          ),
    ];
    if (players.isEmpty) return null;
    return WrappedXi(
      formation: json['formation']?.toString() ?? '',
      players: players,
    );
  }
}

class SeasonWrapped {
  const SeasonWrapped({
    required this.seasonName,
    required this.rosterSize,
    required this.matchesPlayed,
    required this.matchesPlayedRank,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.winPct,
    required this.winPctRank,
    required this.winPctPool,
    required this.avgResponseHours,
    required this.avgResponseRank,
    required this.avgResponsePool,
    required this.goals,
    required this.goalsRank,
    required this.motm,
    required this.motmRank,
    required this.cleanMatches,
    required this.cleanMatchesRank,
    required this.versatility,
    required this.versatilityRank,
    required this.topPosition,
    required this.positionShares,
    required this.badges,
    required this.badgeCount,
    this.assists = 0,
    this.assistsRank,
    this.predPlayed = 0,
    this.predGood = 0,
    this.predExact = 0,
    this.longestStreak = 0,
    this.streakRank,
    this.clubMatches = 0,
    this.goalsBefore = 0,
    this.duoName,
    this.duoPhoto,
    this.duoMatches,
    this.duoWins,
    this.votedName,
    this.votedPhoto,
    this.votedCount,
    this.fanName,
    this.fanPhoto,
    this.fanCount,
    this.voteMatches,
    this.xi,
  });

  factory SeasonWrapped.fromJson(Map<String, dynamic> json) {
    int asInt(String key) => (json[key] as num?)?.toInt() ?? 0;
    int? asNullableInt(String key) => (json[key] as num?)?.toInt();
    double? asNullableDouble(String key) => (json[key] as num?)?.toDouble();

    return SeasonWrapped(
      seasonName: json['season_name']?.toString() ?? '',
      rosterSize: asInt('roster_size'),
      matchesPlayed: asInt('matches_played'),
      matchesPlayedRank: asNullableInt('matches_played_rank'),
      wins: asInt('wins'),
      draws: asInt('draws'),
      losses: asInt('losses'),
      winPct: asNullableDouble('win_pct'),
      winPctRank: asNullableInt('win_pct_rank'),
      winPctPool: asNullableInt('win_pct_pool'),
      avgResponseHours: asNullableDouble('avg_response_hours'),
      avgResponseRank: asNullableInt('avg_response_rank'),
      avgResponsePool: asNullableInt('avg_response_pool'),
      goals: asInt('goals'),
      goalsRank: asNullableInt('goals_rank'),
      motm: asInt('motm'),
      motmRank: asNullableInt('motm_rank'),
      cleanMatches: asInt('clean_matches'),
      cleanMatchesRank: asNullableInt('clean_matches_rank'),
      versatility: asInt('versatility'),
      versatilityRank: asNullableInt('versatility_rank'),
      topPosition: json['top_position']?.toString(),
      positionShares: [
        for (final entry in (json['position_shares'] as List? ?? const []))
          SeasonWrappedPosition.fromJson(
            Map<String, dynamic>.from(entry as Map),
          ),
      ],
      badges: [
        for (final entry in (json['badges'] as List? ?? const []))
          SeasonWrappedBadge.fromJson(Map<String, dynamic>.from(entry as Map)),
      ],
      badgeCount: asInt('badge_count'),
      assists: asInt('assists'),
      assistsRank: asNullableInt('assists_rank'),
      predPlayed: asInt('pred_played'),
      predGood: asInt('pred_good'),
      predExact: asInt('pred_exact'),
      longestStreak: asInt('longest_streak'),
      streakRank: asNullableInt('streak_rank'),
      clubMatches: asInt('club_matches'),
      goalsBefore: asInt('goals_before'),
      duoName: json['duo_name']?.toString(),
      duoPhoto: json['duo_photo']?.toString(),
      duoMatches: asNullableInt('duo_matches'),
      duoWins: asNullableInt('duo_wins'),
      votedName: json['voted_name']?.toString(),
      votedPhoto: json['voted_photo']?.toString(),
      votedCount: asNullableInt('voted_count'),
      fanName: json['fan_name']?.toString(),
      fanPhoto: json['fan_photo']?.toString(),
      fanCount: asNullableInt('fan_count'),
      voteMatches: asNullableInt('vote_matches'),
      xi: WrappedXi.tryParse(json['xi']),
    );
  }

  final String seasonName;
  final int rosterSize;
  final int matchesPlayed;
  final int? matchesPlayedRank;
  final int wins;
  final int draws;
  final int losses;
  final double? winPct;
  final int? winPctRank;
  final int? winPctPool;
  final double? avgResponseHours;
  final int? avgResponseRank;
  final int? avgResponsePool;
  final int goals;
  final int? goalsRank;
  final int motm;
  final int? motmRank;
  final int cleanMatches;
  final int? cleanMatchesRank;
  final int versatility;
  final int? versatilityRank;
  final String? topPosition;

  /// Vrai quand le poste le plus joué est gardien : sa photo porte alors le
  /// maillot gardien du club.
  bool get playsInGoal => (topPosition ?? '').toLowerCase().contains('gardien');

  /// Les postes occupés, du plus joué au moins joué.
  final List<SeasonWrappedPosition> positionShares;

  /// Les badges décrochés pendant la saison, du plus ancien au plus récent.
  final List<SeasonWrappedBadge> badges;
  final int badgeCount;

  /// Passes décisives de l'année et rang dans le groupe.
  final int assists;
  final int? assistsRank;

  /// Pronostics : joués, bons résultats, scores exacts.
  final int predPlayed;
  final int predGood;
  final int predExact;

  /// Plus longue série de matchs consécutifs du club joués.
  final int longestStreak;
  final int? streakRank;

  /// Matchs du club joués dans l'année (base du pourcentage de présence).
  final int clubMatches;

  /// Buts marqués avant l'année.
  final int goalsBefore;

  /// Part des matchs du club où le joueur était présent, en pourcentage.
  int? get presencePct => clubMatches <= 0
      ? null
      : (matchesPlayed * 100 / clubMatches).round().clamp(0, 100);

  /// Le coéquipier avec qui les victoires sont les plus nombreuses.
  final String? duoName;
  final String? duoPhoto;
  final int? duoMatches;
  final int? duoWins;

  /// Le coéquipier pour qui ce joueur a le plus voté (Homme du match).
  /// Connu de ce joueur seul.
  final String? votedName;
  final String? votedPhoto;
  final int? votedCount;

  /// Le coéquipier qui a le plus voté pour ce joueur. Connu de lui seul.
  final String? fanName;
  final String? fanPhoto;
  final int? fanCount;

  /// Matchs de l'année qui ont eu des votes Homme du match (les votes ne
  /// couvrent que les matchs joués dans l'application). Calculé par club.
  final int? voteMatches;

  /// Le onze type de l'année du club (identique pour tous), s'il existe.
  final WrappedXi? xi;

  /// Les neuf critères, répartis en trois feuilles partageables.
  ///
  /// Une feuille par thème plutôt qu'une image par chiffre : trois images se
  /// regardent, neuf se subissent. Trois critères chacune, pour que les trois
  /// images aient la même allure.
  List<SeasonWrappedSheet> get sheets {
    return [
      SeasonWrappedSheet(
        title: 'Ma présence',
        stats: [
          SeasonWrappedStat(
            label: 'Matchs joués',
            option: WrappedStatOption.matches,
            value: '$matchesPlayed',
            rank: matchesPlayedRank,
          ),
          SeasonWrappedStat(
            label: 'Réactivité aux disponibilités',
            option: WrappedStatOption.responsiveness,
            shortLabel: 'Réactivité',
            value: avgResponseHours == null
                ? 'Aucune réponse'
                : _formatDelay(avgResponseHours!),
            rank: avgResponseRank,
            note: avgResponseHours != null && avgResponseRank == null
                ? 'Non classé : moins de huit réponses.'
                : null,
          ),
          SeasonWrappedStat(
            label: 'Poste le plus joué',
            option: WrappedStatOption.position,
            shortLabel: 'Poste',
            value: topPosition ?? 'Jamais aligné au coup d’envoi',
          ),
        ],
      ),
      SeasonWrappedSheet(
        title: 'Mon apport',
        stats: [
          SeasonWrappedStat(
            label: 'Buts',
            option: WrappedStatOption.goals,
            value: '$goals',
            rank: goalsRank,
          ),
          SeasonWrappedStat(
            label: 'Homme du match',
            option: WrappedStatOption.motm,
            value: '$motm',
            rank: motmRank,
          ),
          SeasonWrappedStat(
            label: 'Polyvalence',
            option: WrappedStatOption.position,
            value:
                versatility <= 1 ? '$versatility poste' : '$versatility postes',
            rank: versatilityRank,
          ),
        ],
      ),
      SeasonWrappedSheet(
        title: 'Mes résultats',
        stats: [
          SeasonWrappedStat(
            label: 'Victoires, nuls, défaites',
            option: WrappedStatOption.results,
            shortLabel: 'Bilan',
            value: '$wins V · $draws N · $losses D',
          ),
          SeasonWrappedStat(
            label: 'Pourcentage de victoire',
            option: WrappedStatOption.winRate,
            shortLabel: '% de victoire',
            // Un pourcentage de victoire se lit en entier : la décimale
            // n'apprend rien sur une vingtaine de matchs.
            value: winPct == null ? '—' : '${winPct!.round()} %',
            rank: winPctRank,
            note: winPctRank == null && matchesPlayed > 0
                ? 'Non classé : moins de huit matchs joués.'
                : null,
          ),
          SeasonWrappedStat(
            label: 'Matchs sans encaisser',
            option: WrappedStatOption.cleanSheets,
            shortLabel: 'Sans encaisser',
            value: '$cleanMatches',
            rank: cleanMatchesRank,
          ),
        ],
      ),
    ];
  }

  /// Tous les critères, feuilles confondues.
  /// Le récapitulatif reprend les neuf critères, puis les badges. Ceux-ci ne
  /// sont pas classés : un joueur qui débute en décroche mécaniquement plus
  /// qu'un ancien, le comparatif n'aurait pas de sens.
  List<SeasonWrappedStat> get stats => [
        for (final sheet in sheets) ...sheet.stats,
        SeasonWrappedStat(
          label: 'Badges décrochés',
          option: WrappedStatOption.badges,
          shortLabel: 'Badges',
          value: '$badgeCount',
        ),
      ];

  /// Ne change ni les chiffres calculés, ni le bilan historique : seule la
  /// présentation est filtrée par les préférences du club.
  List<SeasonWrappedSheet> sheetsForMask(int mask) => [
        for (final sheet in sheets)
          if (sheet.stats.any((s) => s.option?.enabledIn(mask) ?? true))
            SeasonWrappedSheet(
              title: sheet.title,
              stats: [
                for (final stat in sheet.stats)
                  if (stat.option?.enabledIn(mask) ?? true) stat,
              ],
            ),
      ];

  List<SeasonWrappedStat> statsForMask(int mask) => [
        for (final stat in stats)
          if (stat.option?.enabledIn(mask) ?? true) stat,
      ];

  /// La fiche finale reprend TOUTES les statistiques des écrans : celles du
  /// bilan, puis la série, le duo, les votes et la place dans le onze type.
  List<SeasonWrappedStat> ficheStatsForMask(int mask) {
    final me = xi?.players.where((p) => p.isMe).firstOrNull;
    return [
      ...statsForMask(mask),
      if (longestStreak > 0 && WrappedStatOption.streak.enabledIn(mask))
        SeasonWrappedStat(
          label: 'Plus longue série',
          shortLabel: 'Plus longue série',
          value: longestStreak <= 1
              ? '$longestStreak match'
              : '$longestStreak matchs',
          rank: streakRank,
        ),
      if (duoName != null && WrappedStatOption.duo.enabledIn(mask))
        SeasonWrappedStat(
          label: 'Duo gagnant',
          shortLabel: 'Duo gagnant',
          value: duoName!,
        ),
      if (votedName != null && WrappedStatOption.votedFor.enabledIn(mask))
        SeasonWrappedStat(
          label: 'Ton Homme du match',
          shortLabel: 'Ton Homme du match',
          value: votedName!,
        ),
      if (fanName != null && WrappedStatOption.fan.enabledIn(mask))
        SeasonWrappedStat(
          label: 'Ton premier supporter',
          shortLabel: 'Ton 1er supporter',
          value: fanName!,
        ),
      if (me != null && WrappedStatOption.xi.enabledIn(mask))
        SeasonWrappedStat(
          label: 'Onze type',
          shortLabel: 'Onze type',
          value: me.family,
        ),
    ];
  }

  static String _formatDelay(double hours) =>
      WrappedDelay.fromHours(hours).text;
}

/// Un délai de réponse s'écrit en heures et minutes : « 6 h 30 », « 42 min ».
///
/// Le nombre et son unité restent séparés : l'écran du bilan fait défiler le
/// nombre seul, et n'affiche l'unité qu'une fois le défilement terminé.
class WrappedDelay {
  const WrappedDelay({
    required this.figure,
    required this.suffix,
    this.minutes,
  });

  factory WrappedDelay.fromHours(double hours) {
    final total = (hours * 60).round();
    if (total < 60) return WrappedDelay(figure: total, suffix: ' min');

    final reste = total % 60;
    return WrappedDelay(
      figure: total ~/ 60,
      // Les minutes s'écrivent sur deux chiffres : « 6 h 05 », jamais « 6 h 5 ».
      suffix: reste == 0 ? ' h' : ' h ${reste.toString().padLeft(2, '0')}',
      minutes: reste == 0 ? null : reste,
    );
  }

  /// Le nombre mis en avant : les heures, ou les minutes sous l'heure.
  final int figure;

  /// L'unité, minutes comprises quand il y en a : « h 30 ».
  final String suffix;

  /// Les minutes, quand le délai en compte. L'écran du bilan les fait défiler
  /// séparément, une fois les heures arrivées.
  final int? minutes;

  String get text => '$figure$suffix';
}

class SeasonWrappedRepository {
  SeasonWrappedRepository(this._client);

  final SupabaseClient _client;

  Future<SeasonWrappedState> fetchState() async {
    final response = await _client.rpc('get_season_wrapped_state');
    if (response is! Map) return const SeasonWrappedState.unavailable();
    return SeasonWrappedState.fromJson(Map<String, dynamic>.from(response));
  }

  Future<SeasonWrapped?> fetchMine() async {
    final response = await _client.rpc('get_my_season_wrapped');
    if (response is! Map) return null;
    final json = Map<String, dynamic>.from(response);
    try {
      json['xi'] = await _client.rpc('get_year_wrapped_xi');
    } catch (_) {
      // Le onze type est un bonus : son absence n'empêche pas le récap.
    }
    try {
      await _client.rpc('record_year_wrapped_open');
    } catch (_) {
      // Le suivi des ouvertures ne doit jamais bloquer le récap.
    }
    return SeasonWrapped.fromJson(json);
  }

  Future<List<WrappedOpenEntry>> fetchOpens() async {
    final response = await _client.rpc('admin_get_year_wrapped_opens');
    if (response is! Map) return const [];
    final players = response['players'];
    if (players is! List) return const [];
    return [
      for (final item in players)
        if (item is Map)
          WrappedOpenEntry.fromJson(Map<String, dynamic>.from(item)),
    ];
  }
}

/// Un joueur et le moment où il a ouvert son récap (nul s'il ne l'a pas fait).
class WrappedOpenEntry {
  const WrappedOpenEntry({required this.name, this.firstOpenedAt});

  factory WrappedOpenEntry.fromJson(Map<String, dynamic> json) {
    return WrappedOpenEntry(
      name: json['name']?.toString() ?? '',
      firstOpenedAt: DateTime.tryParse(
        json['first_opened_at']?.toString() ?? '',
      )?.toLocal(),
    );
  }

  final String name;
  final DateTime? firstOpenedAt;
}

final wrappedOpensProvider = FutureProvider.autoDispose<List<WrappedOpenEntry>>(
  (ref) {
    return ref.watch(seasonWrappedRepositoryProvider).fetchOpens();
  },
);

final seasonWrappedRepositoryProvider = Provider<SeasonWrappedRepository>((
  ref,
) {
  return SeasonWrappedRepository(ref.watch(supabaseClientProvider));
});

final seasonWrappedStateProvider = FutureProvider<SeasonWrappedState>((
  ref,
) async {
  return ref.watch(seasonWrappedRepositoryProvider).fetchState();
});

final mySeasonWrappedProvider = FutureProvider<SeasonWrapped?>((ref) async {
  return ref.watch(seasonWrappedRepositoryProvider).fetchMine();
});

/// Bilan de démonstration, réservé à l'aperçu administrateur.
///
/// Aucune donnée réelle n'existe tant qu'une saison n'a pas été jouée dans
/// l'application. Ces chiffres n'ont donc qu'un rôle : montrer le rendu.
SeasonWrapped demoSeasonWrapped(
  String seasonName, {
  Map<String, dynamic> overrides = const {},
}) {
  return SeasonWrapped.fromJson({
    'season_name': seasonName,
    'roster_size': 19,
    'matches_played': 21,
    'matches_played_rank': 3,
    'wins': 12,
    'draws': 4,
    'losses': 5,
    'win_pct': 57.14,
    'win_pct_rank': 5,
    'avg_response_hours': 6.5,
    'avg_response_rank': 2,
    'goals': 9,
    'goals_rank': 4,
    'motm': 2,
    'motm_rank': 3,
    'clean_matches': 8,
    'clean_matches_rank': 1,
    'versatility': 3,
    'versatility_rank': 2,
    'top_position': 'Milieu défensif',
    'position_shares': [
      {'position': 'Milieu défensif', 'share': 52},
      {'position': 'Défenseur central', 'share': 33},
      {'position': 'Milieu', 'share': 15},
    ],
    'assists': 6,
    'assists_rank': 2,
    'pred_played': 18,
    'pred_good': 12,
    'pred_exact': 3,
    'longest_streak': 9,
    'streak_rank': 2,
    'duo_name': 'Karim B.',
    'duo_matches': 15,
    'duo_wins': 10,
    'voted_name': 'Yanis M.',
    'voted_count': 5,
    'fan_name': 'Lucas D.',
    'fan_count': 4,
    'xi': {
      'formation': '4-3-3',
      'players': [
        {
          'family': 'Gardien',
          'name': 'Hugo P.',
          'matches': 18,
          'wins': 11,
          'win_pct': 61.11,
        },
        {
          'family': 'Arrière latéral',
          'name': 'Sami T.',
          'matches': 9,
          'wins': 6,
          'win_pct': 66.67,
        },
        {
          'family': 'Défenseur central',
          'name': 'Karim B.',
          'matches': 15,
          'wins': 10,
          'win_pct': 66.67,
        },
        {
          'family': 'Défenseur central',
          'name': 'Samih C.',
          'matches': 12,
          'wins': 8,
          'win_pct': 66.67,
          'is_me': true,
        },
        {
          'family': 'Arrière latéral',
          'name': 'Noah R.',
          'matches': 8,
          'wins': 5,
          'win_pct': 62.5,
        },
        {
          'family': 'Milieu défensif',
          'name': 'Yanis M.',
          'matches': 14,
          'wins': 10,
          'win_pct': 71.43,
        },
        {
          'family': 'Milieu',
          'name': 'Lucas D.',
          'matches': 10,
          'wins': 7,
          'win_pct': 70.0,
        },
        {
          'family': 'Milieu',
          'name': 'Tom G.',
          'matches': 7,
          'wins': 5,
          'win_pct': 71.43,
        },
        {
          'family': 'Ailier',
          'name': 'Adam K.',
          'matches': 8,
          'wins': 6,
          'win_pct': 75.0,
        },
        {
          'family': 'Attaquant',
          'name': 'Léo V.',
          'matches': 13,
          'wins': 10,
          'win_pct': 76.92,
        },
        {
          'family': 'Ailier',
          'name': 'Enzo F.',
          'matches': 7,
          'wins': 5,
          'win_pct': 71.43,
        },
      ],
    },
    'badge_count': 4,
    'badges': [
      {'code': 'matches_played__50', 'name': 'Fidèle', 'emoji': '👟'},
      {'code': 'clean_sheets__10', 'name': 'Mur', 'emoji': '🧱'},
      {'code': 'motm__first', 'name': 'Homme du match', 'emoji': '⭐'},
      {'code': 'season_top_scorer', 'name': 'Meilleur buteur', 'emoji': '🥇'},
    ],
    ...overrides,
  });
}

/// Le nom qui signe le bilan et les images partagées.
///
/// Isolé dans son propre fournisseur pour que l'écran ne dépende pas
/// directement de l'authentification : c'est la seule chose dont il a besoin.
final wrappedPlayerNameProvider = Provider<String?>((ref) {
  return ref.watch(authControllerProvider).profile?.displayName;
});

/// Ta photo, quand tu en as une. Sans photo, rien ne s'affiche (pas
/// d'initiales).
final wrappedPlayerPhotoProvider = Provider<String?>((ref) {
  return ref.watch(authControllerProvider).profile?.photoUrl;
});

/// En cas d'égalité, le récap garde tous les ex æquo : noms joints par
/// « , » et « et » (« Flo C., Hakim B. et Luka M. »).
List<String> splitTiedNames(String? joined) => (joined ?? '')
    .split(RegExp(r', | et '))
    .map((n) => n.trim())
    .where((n) => n.isNotEmpty)
    .toList();

/// Photos des ex æquo : séparées par « | », une par nom (vide si aucune).
List<String?> splitTiedPhotos(String? joined) => (joined ?? '')
    .split('|')
    .map((p) => p.trim().isEmpty ? null : p.trim())
    .toList();
