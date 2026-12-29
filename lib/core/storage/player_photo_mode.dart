/// Deux sortes de photo : sans fond (détourée), montrée telle quelle, ou avec
/// son fond, montrée dans un rond.
///
/// Le mode appartient à l'objet photo : il voyage avec sa référence dans les
/// RPC, les caches et les URLs signées. Mode et image sont enregistrés ensemble,
/// sans état local ni modification des dossiers contrôlés par RLS.
enum PlayerPhotoMode {
  player(
    'player',
  ),
  other(
    'other',
  );

  const PlayerPhotoMode(
    this.storageTag,
  );
  final String storageTag;

  String filename(int stamp, String extension) =>
      'avatar_${storageTag}_$stamp.$extension';
  static PlayerPhotoMode fromPhotoUrl(String? value) {
    final path = Uri.tryParse(value?.trim() ?? '')?.path ?? '';
    final filename = path.split('/').last;
    // Un JPEG n'a pas de transparence : il a forcément un fond.
    return RegExp(r'(^avatar_other_[0-9]+\.(png|webp)|\.jpe?g)$',
                caseSensitive: false)
            .hasMatch(filename)
        ? other
        : player;
  }
}
