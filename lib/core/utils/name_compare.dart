/// Compare deux noms pour un tri alphabétique à la française :
/// sans tenir compte de la casse ni des accents (« Émile » se range avec
/// les E, pas après les Z).
int compareNames(String a, String b) => _fold(a).compareTo(_fold(b));

/// Vrai si [text] contient [query], sans tenir compte de la casse, des accents
/// ni du type d'apostrophe : « etoile » trouve « Étoile », « l'union » tapé
/// sur Android trouve « L’Union » écrit sur iPhone.
bool nameContains(String text, String query) =>
    _fold(text).contains(_fold(query));

/// Clé d'un nom : deux écritures de la même personne ou du même club donnent
/// la même clé (casse, accents, tirets, apostrophes, espaces). Même règle que
/// `private.fold_name` côté serveur.
String nameKey(String name) => _fold(name).replaceAll(_separators, ' ').trim();

final _separators = RegExp('[\\s\u202F\u2010-\u2015-]+');
final _combiningAccents = RegExp('[\u0300-\u036F]');

const _plain = {
  'a': 'àáâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ďđ',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'h': 'ĥħ',
  'i': 'ìíîïĩīĭįı',
  'j': 'ĵ',
  'k': 'ķ',
  'l': 'ĺļľł',
  'n': 'ñńņň',
  'o': 'òóôõöøōŏő',
  'r': 'ŕŗř',
  's': 'śŝşšș',
  't': 'ţťŧț',
  'u': 'ùúûüũūŭůűų',
  'w': 'ŵ',
  'y': 'ýÿŷ',
  'z': 'źżž',
  'ae': 'æ',
  'oe': 'œ',
  'ss': 'ß',
  "'": '’',
  ' ': '\u00A0',
};

final _folds = {
  for (final MapEntry(key: plain, value: variants) in _plain.entries)
    for (final rune in variants.runes) rune: plain,
};

String _fold(String s) {
  // Accents écrits à part de la lettre (fichiers préparés sur Mac).
  final lower = s.trim().toLowerCase().replaceAll(_combiningAccents, '');
  final out = StringBuffer();
  for (final rune in lower.runes) {
    out.write(_folds[rune] ?? String.fromCharCode(rune));
  }
  return out.toString();
}
