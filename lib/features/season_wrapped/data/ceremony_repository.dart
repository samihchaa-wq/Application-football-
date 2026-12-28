import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un joueur proposé dans une catégorie de la cérémonie.
class CeremonyCandidate {
  const CeremonyCandidate({
    required this.id,
    required this.name,
    this.photo,
    this.isMe = false,
  });

  factory CeremonyCandidate.fromJson(Map<String, dynamic> json) =>
      CeremonyCandidate(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        photo: json['photo']?.toString(),
        isMe: json['me'] == true,
      );

  final String id;
  final String name;
  final String? photo;

  /// C'est le joueur connecté : visible, mais on ne vote pas pour soi.
  final bool isMe;
}

class CeremonyCategory {
  const CeremonyCategory({
    required this.key,
    required this.label,
    required this.hint,
    required this.candidates,
    this.kind = 'general',
    this.myVote,
  });

  factory CeremonyCategory.fromJson(Map<String, dynamic> json) =>
      CeremonyCategory(
        key: json['key']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        hint: json['hint']?.toString() ?? '',
        kind: json['kind']?.toString() ?? 'general',
        myVote: json['my_vote']?.toString(),
        candidates: [
          for (final item in (json['candidates'] as List? ?? const []))
            if (item is Map)
              CeremonyCandidate.fromJson(Map<String, dynamic>.from(item)),
        ],
      );

  final String key;
  final String label;
  final String hint;
  final String kind;
  final String? myVote;
  final List<CeremonyCandidate> candidates;

  bool get isGoalkeeperAward => kind == 'gardien';

  CeremonyCandidate? candidate(String? id) {
    for (final candidate in candidates) {
      if (candidate.id == id) return candidate;
    }
    return null;
  }
}

/// Où en est la cérémonie : fermée pour ce club, vote ouvert ou résultats.
class CeremonyState {
  const CeremonyState({
    required this.enabled,
    this.year = 0,
    this.phase = 'none',
    this.closesAt,
    this.canVote = false,
    this.voters = 0,
    this.electorate = 0,
    this.categories = const [],
  });

  const CeremonyState.off() : this(enabled: false);

  factory CeremonyState.fromJson(Object? json) {
    if (json is! Map || json['enabled'] != true) {
      return const CeremonyState.off();
    }
    return CeremonyState(
      enabled: true,
      year: (json['year'] as num?)?.toInt() ?? 0,
      phase: json['phase']?.toString() ?? 'none',
      closesAt: ClubTime.tryParse(json['closes_at']),
      canVote: json['can_vote'] == true,
      voters: (json['voters'] as num?)?.toInt() ?? 0,
      electorate: (json['electorate'] as num?)?.toInt() ?? 0,
      categories: [
        for (final item in (json['categories'] as List? ?? const []))
          if (item is Map)
            CeremonyCategory.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  final bool enabled;
  final int year;
  final String phase;
  final DateTime? closesAt;
  final bool canVote;
  final int voters;
  final int electorate;
  final List<CeremonyCategory> categories;

  bool get isVoting => enabled && phase == 'voting';
  bool get isClosed => enabled && phase == 'closed';
}

class CeremonyPodiumEntry {
  const CeremonyPodiumEntry({
    required this.candidate,
    required this.votes,
    required this.rank,
  });

  final CeremonyCandidate candidate;
  final int votes;
  final int rank;
}

/// Le badge d'une catégorie : nom (= nom de la catégorie), image, description.
class CeremonyBadge {
  const CeremonyBadge({
    required this.name,
    this.imageUrl,
    this.color,
    this.code = '',
    this.description = '',
  });

  factory CeremonyBadge.fromJson(Map<String, dynamic> json) => CeremonyBadge(
        name: json['name']?.toString() ?? '',
        imageUrl: json['image_url']?.toString(),
        color: json['color']?.toString(),
        code: json['code']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
      );

  final String name;
  final String? imageUrl;
  final String? color;
  final String code;
  final String description;
}

class CeremonyResult {
  const CeremonyResult({
    required this.key,
    required this.label,
    required this.podium,
    this.kind = 'general',
    this.badge,
  });

  final String key;
  final String label;
  final String kind;
  final List<CeremonyPodiumEntry> podium;

  /// Badge offert au vainqueur de la catégorie, s'il y en a un.
  final CeremonyBadge? badge;

  bool get iWon => winners.any((w) => w.candidate.isMe);

  List<CeremonyPodiumEntry> get winners => [
        for (final entry in podium)
          if (entry.rank == 1) entry,
      ];
}

class CeremonyResults {
  const CeremonyResults({
    required this.available,
    this.year = 0,
    this.voters = 0,
    this.results = const [],
  });

  factory CeremonyResults.fromJson(Object? json) {
    if (json is! Map || json['available'] != true) {
      return const CeremonyResults(available: false);
    }
    return CeremonyResults(
      available: true,
      year: (json['year'] as num?)?.toInt() ?? 0,
      voters: (json['voters'] as num?)?.toInt() ?? 0,
      results: [
        for (final item in (json['results'] as List? ?? const []))
          if (item is Map)
            CeremonyResult(
              key: item['key']?.toString() ?? '',
              label: item['label']?.toString() ?? '',
              kind: item['kind']?.toString() ?? 'general',
              badge: item['badge'] is Map
                  ? CeremonyBadge.fromJson(
                      Map<String, dynamic>.from(item['badge'] as Map),
                    )
                  : null,
              podium: [
                for (final p in (item['podium'] as List? ?? const []))
                  if (p is Map)
                    CeremonyPodiumEntry(
                      candidate: CeremonyCandidate.fromJson(
                        Map<String, dynamic>.from(p),
                      ),
                      votes: (p['votes'] as num?)?.toInt() ?? 0,
                      rank: (p['rank'] as num?)?.toInt() ?? 1,
                    ),
              ],
            ),
      ],
    );
  }

  final bool available;
  final int year;
  final int voters;
  final List<CeremonyResult> results;
}

/// Une ligne de la liste des joueurs éligibles ; `nominated` = nominé.
class CeremonyPlayerChoice {
  const CeremonyPlayerChoice({
    required this.id,
    required this.name,
    required this.nominated,
  });
  final String id;
  final String name;
  final bool nominated;
}

/// Une catégorie telle que l'administrateur la configure.
class CeremonyCategorySetup {
  const CeremonyCategorySetup({
    required this.key,
    required this.label,
    required this.hint,
    required this.kind,
    required this.auto,
    this.year,
  });

  factory CeremonyCategorySetup.fromJson(Map<String, dynamic> json) =>
      CeremonyCategorySetup(
        key: json['key']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        hint: json['hint']?.toString() ?? '',
        kind: json['kind']?.toString() ?? 'general',
        auto: json['auto'] != false,
        year: (json['year'] as num?)?.toInt(),
      );

  final String key;
  final String label;
  final String hint;
  final String kind;
  final bool auto;

  /// Année de la cérémonie que l'administrateur prépare.
  final int? year;

  static const kindLabels = {
    'attaque': 'Joueurs de champ : buts, passes décisives',
    'presence': 'Présence et esprit de groupe',
    'gardien': 'Gardiens : clean sheets',
    'general': 'Général',
  };
}

/// Les joueurs éligibles d'une catégorie, avec ceux qui sont nominés.
class CeremonyNominees {
  const CeremonyNominees({required this.custom, required this.players});
  final bool custom;
  final List<CeremonyPlayerChoice> players;
}

class CeremonyRepository {
  CeremonyRepository(this._client);

  final SupabaseClient _client;

  Future<CeremonyState> fetchState() async =>
      CeremonyState.fromJson(await _client.rpc('get_year_ceremony_state'));

  Future<CeremonyResults> fetchResults() async =>
      CeremonyResults.fromJson(await _client.rpc('get_year_ceremony_results'));

  Future<void> vote(String category, String candidateId) async {
    await _client.rpc(
      'cast_year_ceremony_vote',
      params: {'p_category': category, 'p_candidate': candidateId},
    );
  }

  Future<bool> adminClose() async =>
      await _client.rpc('admin_close_year_ceremony') == true;

  Future<List<CeremonyCategorySetup>> adminSetup() async {
    final response = await _client.rpc('admin_get_year_ceremony_setup');
    return [
      for (final item in (response as List? ?? const []))
        if (item is Map)
          CeremonyCategorySetup.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<void> adminSaveCategory({
    String? key,
    required String label,
    required String hint,
    required String kind,
    required bool auto,
  }) async {
    await _client.rpc(
      'admin_save_year_ceremony_category',
      params: {
        'p_key': key,
        'p_label': label,
        'p_hint': hint,
        'p_kind': kind,
        'p_auto': auto,
      },
    );
  }

  /// delta -1 : monte la catégorie ; +1 : la descend.
  Future<void> adminMoveCategory(String key, int delta) async {
    await _client.rpc(
      'admin_move_year_ceremony_category',
      params: {'p_key': key, 'p_delta': delta},
    );
  }

  /// Nombre de votes déjà donnés dans la catégorie (le détail reste secret).
  Future<int> adminCategoryVoteCount(String key) async {
    final response = await _client.rpc(
      'admin_count_year_ceremony_category_votes',
      params: {'p_key': key},
    );
    return (response as num?)?.toInt() ?? 0;
  }

  Future<void> adminDeleteCategory(String key) async {
    await _client.rpc(
      'admin_delete_year_ceremony_category',
      params: {'p_key': key},
    );
  }

  /// Badge de chaque catégorie, par clé de catégorie.
  Future<Map<String, CeremonyBadge>> adminBadges() async {
    final response = await _client.rpc('admin_get_year_ceremony_badges');
    return {
      for (final item in (response as List? ?? const []))
        if (item is Map)
          item['key'].toString(): CeremonyBadge.fromJson(
            Map<String, dynamic>.from(item),
          ),
    };
  }

  Future<void> adminSetBadge(String key, String? code) async {
    await _client.rpc(
      'admin_set_year_ceremony_category_badge',
      params: {'p_key': key, 'p_code': code},
    );
  }

  /// Le gagnant a vu sa récompense : le serveur lui remet le badge.
  Future<bool> claimBadge(String category) async =>
      await _client.rpc(
        'claim_year_ceremony_badge',
        params: {'p_category': category},
      ) ==
      true;

  Future<CeremonyNominees> adminNominees(String category) async {
    final response = await _client.rpc(
      'admin_get_year_ceremony_nominees',
      params: {'p_category': category},
    );
    final map = response is Map ? response : const {};
    return CeremonyNominees(
      custom: map['custom'] == true,
      players: [
        for (final item in (map['players'] as List? ?? const []))
          if (item is Map)
            CeremonyPlayerChoice(
              id: item['id']?.toString() ?? '',
              name: item['name']?.toString() ?? '',
              nominated: item['nominated'] == true,
            ),
      ],
    );
  }

  /// Liste vide : retour à la sélection automatique.
  Future<void> adminSetNominees(String category, List<String> ids) async {
    await _client.rpc(
      'admin_set_year_ceremony_nominees',
      params: {'p_category': category, 'p_profile_ids': ids},
    );
  }
}

final ceremonyRepositoryProvider = Provider<CeremonyRepository>((ref) {
  return CeremonyRepository(ref.watch(supabaseClientProvider));
});

/// Le chapitre cérémonie de ce club : absent (club sans cérémonie), vote ouvert
/// ou résultats. Une erreur se lit comme « pas de cérémonie » : le récap ne
/// doit jamais être bloqué par ce bonus.
final ceremonyStateProvider = FutureProvider.autoDispose<CeremonyState>((
  ref,
) async {
  try {
    return await ref.watch(ceremonyRepositoryProvider).fetchState();
  } catch (_) {
    return const CeremonyState.off();
  }
});

final ceremonyResultsProvider = FutureProvider.autoDispose<CeremonyResults>((
  ref,
) async {
  return ref.watch(ceremonyRepositoryProvider).fetchResults();
});
