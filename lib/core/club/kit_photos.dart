import 'package:flutter/foundation.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/storage/profile_photo_urls.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';

/// Ce que l'administrateur a choisi pour les photos des joueurs.
enum ClubPhotoMode {
  single('single', 'Une seule photo', 'Affichée telle quelle partout.'),
  perKit(
    'per_kit',
    'Une photo par maillot',
    'Dans un match, on voit celle du maillot porté. Partout ailleurs, celle '
        'du maillot par défaut.',
  ),
  drawnKit(
    'drawn_kit',
    'Le maillot dessiné sur la photo',
    'Le maillot du club se met sur les photos sans fond.',
  );

  const ClubPhotoMode(this.id, this.label, this.description);

  /// Nom du choix côté serveur.
  final String id;
  final String label;
  final String description;
}

/// Les photos des joueurs du club du compte connecté : le choix du club et,
/// s'il le permet, les photos par maillot.
///
/// La photo habituelle d'un joueur est celle du maillot par défaut. Les autres sont
/// rangées ici, par dossier (celui du compte, ou `season/` et la fiche) puis
/// par maillot. Le dossier se lit dans la photo habituelle : tous les écrans
/// en profitent sans rien demander de plus au serveur.
abstract final class KitPhotos {
  static final ValueNotifier<int> _revision = ValueNotifier<int>(0);
  static ClubPhotoMode _mode = ClubPhotoMode.single;
  static Map<String, Map<String, String>> _photos = const {};

  /// Change à chaque mise à jour du réglage ou des photos.
  static ValueListenable<int> get revision => _revision;

  static ClubPhotoMode get mode => _mode;
  static bool get perKit => _mode == ClubPhotoMode.perKit;
  static bool get drawnKit => _mode == ClubPhotoMode.drawnKit;

  static void reset() => setFromJson(null);

  static void setFromJson(Object? json) {
    final data = json is Map ? json : const <String, dynamic>{};
    final photos = data['photos'];
    _mode = ClubPhotoMode.values.firstWhere(
      (mode) => mode.id == data['mode'],
      orElse: () => ClubPhotoMode.single,
    );
    _photos = {
      if (photos is Map)
        for (final MapEntry(:key, :value) in photos.entries)
          if (value is Map)
            '$key': {
              for (final kit in value.entries) '${kit.key}': '${kit.value}',
            },
    };
    _revision.value++;
  }

  /// Dossier du joueur, lu dans sa photo habituelle.
  static String? folderOf(String? photoUrl) {
    final path = ProfilePhotoUrlCache.storagePath(photoUrl);
    final cut = path?.lastIndexOf('/') ?? -1;
    return cut <= 0 ? null : path!.substring(0, cut);
  }

  /// La photo mise exprès pour ce maillot, ou null.
  static String? specific(String? photoUrl, JerseyOption slot) =>
      perKit ? (_photos[folderOf(photoUrl)] ?? const {})[slot.id] : null;

  /// La photo à montrer pour ce maillot ; hors match, celle par défaut.
  static String? resolve(String? photoUrl, {JerseyOption? slot}) =>
      specific(photoUrl, slot ?? defaultKit.slot) ?? photoUrl;

  /// Le maillot par défaut : le premier proposé par le club.
  static ClubKit get defaultKit =>
      ClubKits.enabled.firstOrNull ?? ClubKits.all.first;
}
