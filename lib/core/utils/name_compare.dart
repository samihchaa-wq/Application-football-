/// Compare deux noms pour un tri alphabétique à la française :
/// sans tenir compte de la casse ni des accents (« Émile » se range avec
/// les E, pas après les Z).
int compareNames(String a, String b) => _fold(a).compareTo(_fold(b));

const _from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿœæ';
const _to = 'aaaaaaceeeeiiiinooooouuuuyyoa';

String _fold(String s) {
  final lower = s.trim().toLowerCase();
  final out = StringBuffer();
  for (final r in lower.runes) {
    final c = String.fromCharCode(r);
    final i = _from.indexOf(c);
    out.write(i < 0 ? c : _to[i]);
  }
  return out.toString();
}
