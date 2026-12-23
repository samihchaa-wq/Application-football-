import 'dart:typed_data';

import 'package:petit_filet/core/utils/homonyms.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/storage/image_mime.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RosterPlayer {
  const RosterPlayer({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.isGoalkeeper,
    required this.isCoach,
    required this.isActive,
    required this.linkedProfileId,
    required this.linkedProfileName,
    required this.linkedProfileUsername,
    this.linkedProfileSurnom,
    this.photoUrl,
  });

  final String id;
  final String firstName;
  final String lastName;
  final bool isGoalkeeper;
  final bool isCoach;
  final bool isActive;
  final String? linkedProfileId;
  final String? linkedProfileName;
  final String? linkedProfileUsername;
  final String? linkedProfileSurnom;
  final String? photoUrl;

  /// Le nom saisi dans l'effectif, indépendamment du compte rattaché.
  String get rosterName {
    final first = capitalizePersonName(firstName);
    if (first.isNotEmpty) return first;
    final last = capitalizePersonName(lastName);
    return last.isEmpty ? 'Joueur' : last;
  }

  /// Même priorité que côté serveur : le joueur rattaché à un compte s'appelle
  /// comme il l'a décidé sur ce compte, pas comme l'admin l'a saisi dans
  /// l'effectif.
  String get displayName {
    final surnom = capitalizePersonName(linkedProfileSurnom ?? '');
    if (surnom.isNotEmpty) return surnom;
    final accountFirstName = capitalizePersonName(linkedProfileName ?? '');
    if (accountFirstName.isNotEmpty) return accountFirstName;
    return rosterName;
  }

  String get fullName => '$firstName $lastName'.trim();

  /// Fiche d'un compte supprimé : elle reste en base pour les matchs joués,
  /// mais il n'y a plus rien à en faire dans l'effectif.
  bool get isDeletedAccount =>
      !isActive &&
      linkedProfileId == null &&
      RegExp(r'^ancien joueur( \d+)?$', caseSensitive: false)
          .hasMatch(fullName);

  String? get linkedProfileLabel {
    final name = linkedProfileName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final username = linkedProfileUsername?.trim() ?? '';
    return username.isEmpty ? null : username;
  }
}

class LinkableProfile {
  const LinkableProfile({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.surnom,
    required this.username,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String surnom;
  final String username;

  String get displayName {
    final nickname = capitalizePersonName(surnom);
    if (nickname.isNotEmpty) return nickname;
    final first = capitalizePersonName(firstName);
    if (first.isNotEmpty) return first;
    final full = capitalizePersonName('$firstName $lastName');
    if (full.isNotEmpty) return full;
    final login = username.trim();
    return login.isEmpty ? 'Compte sans nom' : login;
  }
}

/// Noms affichés à l'admin : le nom complet pour deux homonymes, sans quoi il
/// relie un compte ou supprime une fiche au hasard.
Map<String, String> rosterNames(Iterable<RosterPlayer> players) =>
    distinctNamesById(
      players,
      id: (player) => player.id,
      name: (player) => player.displayName,
      whenShared: (player) => capitalizePersonName(player.fullName),
    );

/// Même règle pour les comptes proposés dans une liste de choix.
Map<String, String> linkableNames(Iterable<LinkableProfile> profiles) =>
    distinctNamesById(
      profiles,
      id: (profile) => profile.id,
      name: (profile) => profile.displayName,
      whenShared: (profile) => capitalizePersonName(
        '${profile.displayName} ${profile.lastName}',
      ),
    );

class RosterRepository {
  RosterRepository(this._client);

  final SupabaseClient _client;

  Future<String?> openSeasonId() async {
    final row = await _client
        .from('seasons')
        .select('id')
        .eq('status', 'open')
        .maybeSingle();
    return row?['id']?.toString();
  }

  Future<List<RosterPlayer>> fetchRoster(String seasonId) async {
    final rows = await _client.from('season_players').select('''
      id,
      first_name,
      last_name,
      is_goalkeeper,
      is_coach,
      is_active,
      profile_id,
      photo_url,
      profiles!season_players_profile_id_fkey(
        id,
        first_name,
        surnom,
        status,
        photo_url
      )
    ''').eq('season_id', seasonId);
    final players = (rows as List)
        .map((row) {
          final map = Map<String, dynamic>.from(row);
          final profileRaw = map['profiles'];
          final profile =
              profileRaw is Map ? Map<String, dynamic>.from(profileRaw) : null;
          final profilePhoto = profile?['photo_url']?.toString();
          final seasonPhoto = map['photo_url']?.toString();
          final photo = (profilePhoto != null && profilePhoto.trim().isNotEmpty)
              ? profilePhoto
              : (seasonPhoto != null && seasonPhoto.trim().isNotEmpty)
                  ? seasonPhoto
                  : null;
          return RosterPlayer(
            id: map['id'].toString(),
            firstName: (map['first_name'] ?? '').toString(),
            lastName: (map['last_name'] ?? '').toString(),
            isGoalkeeper: map['is_goalkeeper'] == true,
            isCoach: map['is_coach'] == true,
            isActive: map['is_active'] != false,
            linkedProfileId: map['profile_id']?.toString(),
            linkedProfileName: profile?['first_name']?.toString(),
            linkedProfileUsername: null,
            linkedProfileSurnom: profile?['surnom']?.toString(),
            photoUrl: photo,
          );
        })
        .where((player) => !player.isDeletedAccount)
        .toList();
    players.sort(
      (a, b) => compareNames(a.displayName, b.displayName),
    );
    return players;
  }

  Future<List<LinkableProfile>> fetchLinkableProfiles() async {
    final rows = await _client
        .from('profiles')
        // Le nom de famille du compte n'est pas lisible ici ; celui de sa
        // fiche d'effectif, oui.
        .select(
          'id,first_name,surnom,status,'
          'season_players!season_players_profile_id_fkey(last_name)',
        )
        .eq('status', 'active')
        .neq('id', '00000000-0000-0000-0000-000000000001')
        .order('first_name');
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row))
        .map(
          (row) => LinkableProfile(
            id: row['id'].toString(),
            firstName: (row['first_name'] ?? '').toString(),
            lastName: rosterLastName(row['season_players']),
            surnom: (row['surnom'] ?? '').toString(),
            username: '',
          ),
        )
        .toList();
  }

  /// Personnes choisies par le club pour piloter le Live (réglage « Coach et
  /// personnes choisies »).
  Future<Set<String>> fetchLivePilotMembers() async {
    final result = await _client.rpc('admin_get_live_pilot_members');
    return {
      if (result is List)
        for (final id in result) id.toString(),
    };
  }

  Future<void> setLivePilotMembers(Set<String> profileIds) async {
    await _client.rpc(
      'admin_set_live_pilot_members',
      params: {'p_profile_ids': profileIds.toList()},
    );
  }

  Future<void> setProfileLink({
    required String seasonPlayerId,
    String? profileId,
  }) async {
    final result = await _client.rpc(
      'staff_set_season_player_profile',
      params: {'p_season_player_id': seasonPlayerId, 'p_profile_id': profileId},
    );
    if (result != true) {
      throw StateError('La liaison n’a pas pu être enregistrée.');
    }
  }

  Future<void> addPlayer({
    required String seasonId,
    required String firstName,
    required bool isGoalkeeper,
    bool isCoach = false,
  }) async {
    final f = capitalizePersonName(firstName);
    if (f.isEmpty) {
      throw ArgumentError('Le prénom est obligatoire.');
    }
    final maxRows = await _client
        .from('season_players')
        .select('position')
        .eq('season_id', seasonId)
        .order('position', ascending: false)
        .limit(1);
    final maxPos = (maxRows as List).isEmpty
        ? 0
        : ((maxRows.first['position'] as num?)?.toInt() ?? 0);
    await _client.from('season_players').insert({
      'season_id': seasonId,
      'first_name': f,
      'last_name': '',
      'is_goalkeeper': isGoalkeeper,
      'is_coach': isCoach,
      'is_active': true,
      'position': maxPos + 1,
    });
  }

  /// Reprend l'action « Effectif » de l'administration d'origine, tout en
  /// utilisant les opérations du club commercial courant.
  Future<void> addProfileToRoster({
    required String seasonId,
    required String profileId,
    required String firstName,
    String? existingSeasonPlayerId,
  }) async {
    if (existingSeasonPlayerId != null) {
      await setActive(id: existingSeasonPlayerId, active: true);
      return;
    }

    // Dans Petit Filet, la validation crée normalement la fiche toute seule.
    // Réutiliser une fiche existante évite les doublons.
    final existing = await _client
        .from('season_players')
        .select('id')
        .eq('season_id', seasonId)
        .eq('profile_id', profileId)
        .limit(1);
    if ((existing as List).isNotEmpty) {
      await setActive(id: existing.first['id'].toString(), active: true);
      return;
    }

    final name = firstName.trim();
    if (name.isEmpty) throw ArgumentError('Le prénom est obligatoire.');
    final maxRows = await _client
        .from('season_players')
        .select('position')
        .eq('season_id', seasonId)
        .order('position', ascending: false)
        .limit(1);
    final maxPosition = (maxRows as List).isEmpty
        ? 0
        : ((maxRows.first['position'] as num?)?.toInt() ?? 0);

    final inserted = await _client
        .from('season_players')
        .insert({
          'season_id': seasonId,
          'first_name': name,
          'last_name': '',
          'is_goalkeeper': false,
          'is_coach': false,
          'is_active': true,
          'position': maxPosition + 1,
        })
        .select('id')
        .single();
    final newId = inserted['id'].toString();
    try {
      // La RPC garde le contrôle de liaison au club courant.
      await setProfileLink(seasonPlayerId: newId, profileId: profileId);
    } catch (_) {
      await deletePlayer(newId);
      rethrow;
    }
  }

  Future<void> updatePlayer({
    required String id,
    required String firstName,
    required bool isGoalkeeper,
    bool isCoach = false,
  }) async {
    final f = capitalizePersonName(firstName);
    if (f.isEmpty) {
      throw ArgumentError('Le prénom est obligatoire.');
    }
    final updated = await _client
        .from('season_players')
        .update({
          'first_name': f,
          'is_goalkeeper': isGoalkeeper,
          'is_coach': isCoach,
        })
        .eq('id', id)
        .select('id')
        .maybeSingle();
    if (updated == null) {
      throw StateError('Le joueur n’a pas pu être modifié.');
    }
  }

  /// Téléverse la photo d'un joueur de l'effectif.
  ///
  /// La photo du compte passe partout avant celle de l'effectif : pour un
  /// joueur rattaché à un compte, on remplace donc la photo du compte, sinon
  /// la nouvelle photo resterait invisible.
  Future<void> uploadPlayerPhoto({
    required String seasonPlayerId,
    String? linkedProfileId,
    required Uint8List bytes,
    required String fileExt,
    PlayerPhotoMode mode = PlayerPhotoMode.player,
  }) async {
    final image = validateImageUpload(bytes, fileExt: fileExt);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final bucket = _client.storage.from('profile-photos');
    final profileId = linkedProfileId?.trim() ?? '';
    if (profileId.isNotEmpty) {
      final path = '$profileId/${mode.filename(stamp, image.extension)}';
      await bucket.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          contentType: image.mimeType,
          // Chaque envoi prend un nouveau nom : le navigateur peut garder la
          // photo un an sans jamais afficher l'ancienne.
          cacheControl: '31536000',
          upsert: false,
        ),
      );
      try {
        // L'ancienne photo du compte est supprimée côté serveur (trigger sur
        // profiles.photo_url).
        final updated = await _client
            .from('profiles')
            .update({'photo_url': path})
            .eq('id', profileId)
            .select('id')
            .maybeSingle();
        if (updated == null) {
          throw StateError('La photo du joueur n’a pas pu être enregistrée.');
        }
      } catch (_) {
        await bucket.remove([path]);
        rethrow;
      }
      return;
    }
    final path =
        'season/$seasonPlayerId/${mode.filename(stamp, image.extension)}';
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(
        contentType: image.mimeType,
        cacheControl: '31536000',
        upsert: false,
      ),
    );
    try {
      // L'ancienne photo est supprimée du stockage côté serveur (trigger sur
      // season_players.photo_url). Le bucket étant privé, on enregistre le
      // chemin relatif : PlayerAvatar le resigne à l'affichage.
      final updated = await _client
          .from('season_players')
          .update({'photo_url': path})
          .eq('id', seasonPlayerId)
          .select('id')
          .maybeSingle();
      if (updated == null) {
        throw StateError('La photo du joueur n’a pas pu être enregistrée.');
      }
    } catch (_) {
      await bucket.remove([path]);
      rethrow;
    }
  }

  Future<void> setActive({required String id, required bool active}) async {
    final updated = await _client
        .from('season_players')
        .update({'is_active': active})
        .eq('id', id)
        .select('id')
        .maybeSingle();
    if (updated == null) {
      throw StateError('Le statut du joueur n’a pas pu être modifié.');
    }
  }

  Future<void> deletePlayer(String id) async {
    final deleted = await _client
        .from('season_players')
        .delete()
        .eq('id', id)
        .select('id')
        .maybeSingle();
    if (deleted == null) {
      throw StateError('Le joueur n’a pas pu être supprimé.');
    }
  }
}

final rosterRepositoryProvider = Provider<RosterRepository>((ref) {
  return RosterRepository(ref.watch(supabaseClientProvider));
});

final openSeasonIdProvider = FutureProvider<String?>((ref) {
  return ref.watch(rosterRepositoryProvider).openSeasonId();
});

final rosterProvider = FutureProvider.family<List<RosterPlayer>, String>((
  ref,
  seasonId,
) {
  return ref.watch(rosterRepositoryProvider).fetchRoster(seasonId);
});
