/// Le nom d'une équipe, coupé en lignes bien équilibrées.
abstract final class CalendarTeamName {
  static const int maxLines = 4;

  /// Découpe [name] en lignes de longueur la plus égale possible.
  ///
  /// Si le nom tient sur une ligne, il reste entier. Sinon on cherche le plus
  /// petit nombre de lignes qui tiennent dans [maxWidth], puis, parmi toutes
  /// les coupures entre les mots, celle dont la ligne la plus longue est la
  /// plus courte. On évite ainsi un « 2 » ou un « FC » seul en dessous :
  /// « TOAC Foot / Loisir 2 » plutôt que « TOAC Foot Loisir / 2 ».
  ///
  /// Un nom composé trop large pour une ligne se coupe aussi après son trait
  /// d'union : « Étoile Sportive / de Lombez- / Samatan » plutôt que quatre
  /// lignes dont un « de » seul.
  static List<String> balancedLines(
    String name,
    double Function(String line) widthOf,
    double maxWidth, {
    int lineLimit = maxLines,
  }) {
    final trimmed = name.trim();
    if (widthOf(trimmed) <= maxWidth) return [trimmed];
    final words = [
      for (final word in trimmed.split(RegExp(r'\s+'))) '$word ',
    ];
    final lines = _balance(words, widthOf, maxWidth, lineLimit);
    if (lines.every((line) => widthOf(line) <= maxWidth)) return lines;
    final pieces = [
      for (final word in words)
        ...RegExp(r'[^-]*-+(?=[^-\s])|.+').allMatches(word).map((m) => m[0]!),
    ];
    if (pieces.length == words.length) return lines;
    return _balance(pieces, widthOf, maxWidth, lineLimit);
  }

  /// [pieces] se collent telles quelles : chaque mot porte son espace final.
  static List<String> _balance(
    List<String> pieces,
    double Function(String line) widthOf,
    double maxWidth,
    int lineLimit,
  ) {
    String join(Iterable<String> parts) => parts.join().trimRight();
    if (pieces.length < 2) return [join(pieces)];

    List<String>? fallback;
    var fallbackWidth = double.infinity;
    for (var count = 2; count <= lineLimit && count <= pieces.length; count++) {
      List<String>? best;
      var bestWidth = double.infinity;

      void search(int start, List<String> lines) {
        final remaining = count - lines.length;
        if (remaining == 1) {
          final candidate = [...lines, join(pieces.sublist(start))];
          final widest = candidate.map(widthOf).reduce((a, b) => a > b ? a : b);
          if (widest < bestWidth) {
            bestWidth = widest;
            best = candidate;
          }
          return;
        }
        // Laisse au moins un mot pour chacune des lignes restantes.
        for (var end = start + 1;
            end <= pieces.length - (remaining - 1);
            end++) {
          search(end, [...lines, join(pieces.sublist(start, end))]);
        }
      }

      search(0, const []);
      if (best != null && bestWidth <= maxWidth) return best!;
      if (best != null && bestWidth < fallbackWidth) {
        fallbackWidth = bestWidth;
        fallback = best;
      }
    }
    // Un mot à lui seul plus large que la place : on garde la coupure la plus
    // équilibrée, et le retour à la ligne automatique termine le travail.
    return fallback ?? [join(pieces)];
  }
}
