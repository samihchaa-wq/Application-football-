/// Compare deux noms pour un tri alphabétique à la française :
/// sans tenir compte de la casse ni des accents (« Émile » se range avec
/// les E, pas après les Z).
int compareNames(String a, String b) => _fold(a).compareTo(_fold(b));

/// Vrai si [text] contient [query], sans tenir compte de la casse, des accents
/// ni du type d'apostrophe : « etoile » trouve « Étoile », « l'union » tapé
/// sur Android trouve « L’Union » écrit sur iPhone.
bool nameContains(String text, String query) =>
    _fold(text).contains(_fold(query));

const _from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ’\u00A0';
const _to = "aaaaaaceeeeiiiinooooouuuuyy' ";

String _fold(String s) {
  final lower =
      s.trim().toLowerCase().replaceAll('œ', 'oe').replaceAll('æ', 'ae');
  final out = StringBuffer();
  for (final r in lower.runes) {
    final c = String.fromCharCode(r);
    final i = _from.indexOf(c);
    out.write(i < 0 ? c : _to[i]);
  }
  return out.toString();
}
