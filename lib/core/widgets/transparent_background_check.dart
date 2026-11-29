/// Vérifie qu'une photo est réellement détourée (fond transparent), et pas
/// seulement qu'elle contient un pixel transparent isolé.
///
/// [rgba] : pixels RGBA (4 octets par pixel), ligne par ligne.
/// Une photo est acceptée si au moins [minTransparentShare] de ses pixels sont
/// (quasi) transparents ET si au moins 3 de ses 4 coins le sont : un joueur
/// détouré laisse toujours du vide autour de lui.
bool hasTransparentBackground(
  List<int> rgba,
  int width,
  int height, {
  double minTransparentShare = 0.10,
  int transparentBelowAlpha = 16,
}) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return false;
  }
  bool clear(int x, int y) =>
      rgba[(y * width + x) * 4 + 3] < transparentBelowAlpha;

  var transparent = 0;
  for (var i = 3; i < width * height * 4; i += 4) {
    if (rgba[i] < transparentBelowAlpha) transparent++;
  }
  if (transparent / (width * height) < minTransparentShare) return false;

  // Petit carré dans chaque coin : transparent si au moins 90 % de ses pixels.
  final block = (width < height ? width : height) ~/ 16 + 1;
  var clearCorners = 0;
  for (final x0 in [0, width - block]) {
    for (final y0 in [0, height - block]) {
      var count = 0;
      for (var y = y0; y < y0 + block; y++) {
        for (var x = x0; x < x0 + block; x++) {
          if (clear(x, y)) count++;
        }
      }
      if (count >= block * block * 0.9) clearCorners++;
    }
  }
  return clearCorners >= 3;
}
