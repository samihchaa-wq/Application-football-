import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AvatarRepository {
  AvatarRepository(this._client);

  final SupabaseClient _client;

  Future<Avatar> lisLeMien() async =>
      Avatar.fromJson(await _client.rpc('get_my_avatar'));

  Future<void> garde(Avatar a) => _client.rpc(
        'set_my_avatar',
        params: {
          'p_peau': a.peau,
          'p_coupe': a.coupe,
          'p_cheveux': a.cheveux,
          'p_barbe': a.barbe,
          'p_taille': a.taille,
          'p_corpulence': a.corpulence,
          'p_epaules': a.epaules,
          'p_traits': a.traits.valeurs,
        },
      );

  /// Le niveau de jonglage : un par badge « Jongle niveau » gagné, avec les
  /// mêmes seuils que l'accueil.
  Future<int> niveau(String profileId) async {
    final rows = await _client
        .from('profile_badges')
        .select('badges!inner(metric)')
        .eq('profile_id', profileId)
        .eq('badges.metric', 'app_days');
    return rows.length.clamp(0, 4);
  }

  /// Les avatars des joueurs d'un match, rangés par participation.
  Future<Map<String, AvatarDuMatch>> duMatch(String matchId) async {
    final raw = await _client.rpc(
      'get_match_avatars',
      params: {'p_match_id': matchId},
    );
    if (raw is! List) return const {};
    return {
      for (final e in raw)
        if (e is Map && e['participant_id'] != null)
          '${e['participant_id']}': AvatarDuMatch(
            avatar: Avatar.fromJson(e['avatar']),
            niveau: ((e['niveau'] as num?)?.toInt() ?? 0).clamp(0, 4),
          ),
    };
  }
}

final avatarRepositoryProvider = Provider<AvatarRepository>(
  (ref) => AvatarRepository(ref.watch(supabaseClientProvider)),
);

final monAvatarProvider = FutureProvider.autoDispose<Avatar>((ref) async {
  final id = ref.watch(authControllerProvider.select((s) => s.profile?.id));
  if (id == null) return Avatar.base;
  return ref.watch(avatarRepositoryProvider).lisLeMien();
});

final monNiveauProvider = FutureProvider.autoDispose<int>((ref) async {
  final id = ref.watch(authControllerProvider.select((s) => s.profile?.id));
  if (id == null) return 0;
  return ref.watch(avatarRepositoryProvider).niveau(id);
});

/// Les joueurs du match, avec le dessin de base en l’absence de choix.
final avatarsDuMatchProvider = FutureProvider.autoDispose
    .family<Map<String, AvatarDuMatch>, String>((ref, matchId) {
  return ref.watch(avatarRepositoryProvider).duMatch(matchId);
});
