import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/storage/image_mime.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Les photos par maillot, en plus de la photo habituelle du joueur.
class KitPhotosRepository {
  KitPhotosRepository(this._client);

  final SupabaseClient _client;

  /// Le réglage du club et ses photos, au format de [KitPhotos.setFromJson].
  Future<Object?> fetch() => _client.rpc<Object?>('get_kit_photos');

  /// Réservé aux administrateurs.
  Future<void> setMode(ClubPhotoMode mode) => _client.rpc<void>(
        'admin_set_player_photo_mode',
        params: {'p_mode': mode.id},
      );

  /// Met la photo d'un maillot. [photoUrl] est la photo habituelle du joueur :
  /// elle dit dans quel dossier ranger la nouvelle.
  Future<void> upload({
    required String photoUrl,
    required JerseyOption slot,
    required Uint8List bytes,
    required PlayerPhotoMode mode,
  }) async {
    final folder = KitPhotos.folderOf(photoUrl);
    if (folder == null) throw StateError('Dossier du joueur introuvable.');
    final image = validateImageUpload(bytes, fileExt: 'png');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = '$folder/${mode.filename(stamp, image.extension)}';
    final bucket = _client.storage.from('profile-photos');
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
      await _set(folder, slot, path);
    } on PostgrestException {
      // Refusée par le serveur : le fichier ne sert à rien. Sur une coupure du
      // réseau, au contraire, elle a pu être enregistrée : on n'y touche pas.
      await bucket.remove([path]);
      rethrow;
    }
  }

  /// Retire la photo propre à ce maillot : la photo habituelle la remplace.
  Future<void> remove({
    required String photoUrl,
    required JerseyOption slot,
  }) async {
    final folder = KitPhotos.folderOf(photoUrl);
    if (folder != null) await _set(folder, slot, null);
  }

  Future<void> _set(String folder, JerseyOption slot, String? path) {
    const season = 'season/';
    final onSeason = folder.startsWith(season);
    return _client.rpc<void>(
      'set_player_kit_photo',
      params: {
        'p_profile_id': onSeason ? null : folder,
        'p_season_player_id': onSeason ? folder.substring(season.length) : null,
        'p_slot': slot.id,
        'p_path': path,
      },
    );
  }
}

final kitPhotosRepositoryProvider = Provider<KitPhotosRepository>(
  (ref) => KitPhotosRepository(ref.watch(supabaseClientProvider)),
);
