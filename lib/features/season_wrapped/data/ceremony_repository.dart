import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un joueur proposé dans une catégorie de la cérémonie.
class CeremonyCandidate {
  const CeremonyCandidate({
    required this.id,
    required this.name,
    this.photo,
    this.stats = const [],
  });

  factory CeremonyCandidate.fromJson(Map<String, dynamic> json) =>
      CeremonyCandidate(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        photo: json['photo']?.toString(),
        stats: [
          for (final item in (json['stats'] as List? ?? const []))
            if (item is Map)
              CeremonyStat(
                label: item['l']?.toString() ?? '',
                value: item['v']?.toString() ?? '',
              ),
        ],
      );

  final String id;
  final String name;
  final String? photo;

  /// Les statistiques principales du nominé, choisies selon la catégorie.
  final List<CeremonyStat> stats;
}

class CeremonyStat {
  const CeremonyStat({required this.label, required this.value});
  final String label;
  final String value;
}

class CeremonyCategory {
  const CeremonyCategory({
    required this.key,
    required this.label,
    required this.hint,
    required this.candidates,
    this.myVote,
  });

  factory CeremonyCategory.fromJson(Map<String, dynamic> json) =>
      CeremonyCategory(
        key: json['key']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        hint: json['hint']?.toString() ?? '',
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
  final String? myVote;
  final List<CeremonyCandidate> candidates;

  bool get isGoalkeeperAward => key == 'yashin';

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
      closesAt:
          DateTime.tryParse(json['closes_at']?.toString() ?? '')?.toLocal(),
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

class CeremonyResult {
  const CeremonyResult({
    required this.key,
    required this.label,
    required this.podium,
  });

  final String key;
  final String label;
  final List<CeremonyPodiumEntry> podium;

  List<CeremonyPodiumEntry> get winners => [
        for (final entry in podium)
          if (entry.rank == 1) entry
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

/// Un joueur dans la liste « +40 ans » de l'administrateur.
class CeremonyOver40Entry {
  const CeremonyOver40Entry({
    required this.id,
    required this.name,
    required this.over40,
  });

  final String id;
  final String name;
  final bool over40;
}

/// Les joueurs éligibles d'une catégorie ; `over40` y signifie « nominé ».
class CeremonyNominees {
  const CeremonyNominees({required this.custom, required this.players});
  final bool custom;
  final List<CeremonyOver40Entry> players;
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

  Future<List<CeremonyOver40Entry>> adminOver40() async {
    final response = await _client.rpc('admin_get_year_ceremony_over40');
    return [
      for (final item in (response as List? ?? const []))
        if (item is Map)
          CeremonyOver40Entry(
            id: item['id']?.toString() ?? '',
            name: item['name']?.toString() ?? '',
            over40: item['over40'] == true,
          ),
    ];
  }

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
            CeremonyOver40Entry(
              id: item['id']?.toString() ?? '',
              name: item['name']?.toString() ?? '',
              over40: item['nominated'] == true,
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

  Future<void> adminSetOver40(List<String> ids) async {
    await _client.rpc(
      'admin_set_year_ceremony_over40',
      params: {'p_profile_ids': ids},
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
