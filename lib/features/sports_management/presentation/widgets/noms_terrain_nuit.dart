import 'dart:math' as math;
import 'dart:ui';

import 'package:petit_filet/core/widgets/couronne.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/reperes_nuit.dart';

/// Un joueur sur la pelouse, vu par le rangement des noms.
class NomTerrain {
  NomTerrain({
    required this.centre,
    required this.uneLigne,
    this.deuxLignes,
    this.buts,
    this.passes,
    this.couronne = false,
    this.passage,
  });

  /// Le milieu de sa photo.
  final Offset centre;

  /// La place que prend son nom écrit sur une ligne, puis sur deux si c'est
  /// un nom composé.
  final Size uneLigne;
  final Size? deuxLignes;

  /// La largeur de ses repères, s'il a marqué ou fait une passe.
  final double? buts;
  final double? passes;

  /// L'Homme du match : une couronne au-dessus de sa photo.
  final bool couronne;

  /// Pendant un match, son repère de passage sur le banc : en haut à droite de
  /// sa photo, ou sous son nom s'il n'y a pas de photo.
  final Size? passage;

  /// Le résultat : où écrire le nom, sur combien de lignes, et de quel côté
  /// de la photo vont les repères.
  Rect get place => Rect.fromLTWH(_l, _y, _w, _h);
  bool get surDeuxLignes => _ensemble[_f].deux;
  bool get aDroite => (buts != null || passes != null) && _cote == 1;

  bool get _marque => buts != null || passes != null || couronne;
  double _l = 0, _y = 0, _w = 0, _h = 0, _dx = 0, _gene = 0;
  int _f = 0, _cote = 0;
  List<int> _cotes = const [0];
  List<_Forme> _ensemble = _formes;
  List<Rect> _passe = const [];

  /// Les cases que les autres noms doivent laisser libres.
  late final List<List<Rect>> _repres;
  List<Rect> get _pris => _marque ? _repres[_cote] : _passe;
  double get _r => _l + _w;
  double get _b => _y + _h;
}

/// Une façon d'écrire un nom : une ligne ou deux, dessous ou au-dessus,
/// remonté de tant, et ce que ça coûte.
typedef _Forme = ({bool deux, bool dessus, double monte, double cout});

const List<_Forme> _formes = [
  (deux: false, dessus: false, monte: 0, cout: 0),
  (deux: false, dessus: false, monte: 8, cout: 3),
  (deux: true, dessus: false, monte: 0, cout: 5),
  (deux: true, dessus: false, monte: 8, cout: 8),
  (deux: false, dessus: true, monte: 0, cout: 30),
  (deux: true, dessus: true, monte: 0, cout: 34),
];

/// Sans photo, le nom est posé sur son poste : il monte ou descend un peu.
final List<_Forme> _formesSeuls = [
  for (final l in const [0, 1])
    for (final s in const [0.0, 12.0, -12.0, 26.0, -26.0])
      (
        deux: l == 1,
        dessus: false,
        monte: s,
        cout: 5.0 * l + s.abs() / 2 + (s.abs() > 12 ? 12 : 0),
      ),
];

/// Range les noms sur la pelouse, toujours à la même taille. Quand un nom en
/// gêne un autre, il s'écarte ou se rapproche de sa photo ; si ça ne suffit
/// pas, un nom composé prend deux lignes, ou un nom passe au-dessus.
///
/// [rayon] : celui d'une photo. [marge] : ce que les noms laissent libre au
/// bord du terrain. [seuls] : les noms, sans les photos.
void rangeNoms(
  List<NomTerrain> noms,
  Size terrain, {
  required double rayon,
  double marge = 5,
  bool seuls = false,
}) {
  final formes = seuls ? _formesSeuls : _formes;
  final w = terrain.width;
  final h = terrain.height;
  // Un nom peut mordre un peu sur l'épaule d'un voisin, jamais sur son visage.
  final a = math.min(rayon + 2, math.max(22, rayon * .85));
  final ecart = ReperesNuit.ecart(rayon * 2);
  for (final b in noms) {
    b
      .._f = 0
      .._dx = 0
      .._ensemble = formes
      .._cote = 0;
    final x = b.centre.dx;
    final c = b.centre.dy;
    b._passe = [
      if (b.passage case final p? when !seuls)
        Rect.fromLTWH(
          x + 4 + math.min(0, w - 38 - x),
          c - rayon - 7,
          p.width + 2,
          p.height + 2,
        ),
    ];
    if (!b._marque) continue;
    final wb = b.buts ?? 0;
    final wp = b.passes ?? 0;
    final m = math.max(wb, wp);
    // À gauche de la photo d'habitude ; à droite tout au bord du terrain.
    b
      .._cotes = [
        for (final d in const [0, 1])
          if (d == 1 ? x + ecart + m <= w : x - ecart - ReperesNuit.large >= 0)
            d,
      ]
      .._repres = [
        for (final d in const [0, 1])
          [
            for (final (l, haut) in [
              if (b.buts != null) (wb, c - rayon + ReperesNuit.retrait),
              if (b.passes != null)
                (
                  wp,
                  c -
                      rayon +
                      ReperesNuit.retrait +
                      (b.buts == null ? 0 : ReperesNuit.pas)
                ),
            ])
              d == 1
                  ? Rect.fromLTRB(
                      x + ecart - 2,
                      haut,
                      x + ecart + l,
                      haut + ReperesNuit.haut,
                    )
                  : Rect.fromLTRB(
                      x - ecart - ReperesNuit.large,
                      haut,
                      x - ecart - ReperesNuit.large + l,
                      haut + ReperesNuit.haut,
                    ),
            if (b.couronne)
              Couronne.surPhoto(rayon * 2).translate(x - rayon, c - rayon),
          ],
      ]
      .._cote = b._cotes.isEmpty ? 1 : b._cotes.first;
  }
  final marques = [
    for (final b in noms)
      if (b._marque) b
  ];

  void borne(NomTerrain b) {
    final m = math.max(0.0, b._w / 2 - 5);
    final x = b.centre.dx;
    final bas = marge - x + b._w / 2;
    final haut = w - marge - x - b._w / 2;
    b._dx = b._dx.clamp(-m, m);
    b._dx = math.max(bas, math.min(haut, b._dx));
    b._l = x + b._dx - b._w / 2;
    if (b.passage case final p? when seuls) {
      final m = b._l + b._w / 2;
      b._passe = [
        Rect.fromLTRB(
          m - p.width / 2 - 1,
          b._b,
          m + p.width / 2 + 1,
          b._b + p.height + 1,
        ),
      ];
    }
  }

  void forme(NomTerrain b) {
    final f = formes[b._f];
    final t = f.deux ? b.deuxLignes! : b.uneLigne;
    b
      .._w = t.width
      .._h = t.height;
    final c = b.centre.dy;
    final y = seuls
        ? c - b._h / 2 - f.monte
        : f.dessus
            ? c - b._h - rayon - (b.couronne ? 14 : 3)
            : c + rayon + 3 - f.monte;
    b
      .._y = math.max(
        3.0,
        math.min(
          h - 3 - b._h - (seuls ? (b.passage?.height ?? 1) - 1 : 0),
          y,
        ),
      )
      .._dx = 0;
    borne(b);
  }

  double aire(NomTerrain n, double l, double r, double t, double b) {
    final x = math.min(n._r, r) - math.max(n._l, l);
    final y = math.min(n._b, b) - math.max(n._y, t);
    return x > 0 && y > 0 ? x * y : 0;
  }

  // De combien le nom de n mord sur la photo de b.
  double mord(NomTerrain n, NomTerrain b) {
    final x = b.centre.dx.clamp(n._l, n._r) - b.centre.dx;
    final y = b.centre.dy.clamp(n._y, n._b) - b.centre.dy;
    return a - math.sqrt(x * x + y * y);
  }

  double gene(NomTerrain n, NomTerrain b) {
    var s = aire(n, b._l - 3, b._r + 3, b._y - 1, b._b + 1) / 2;
    for (final o in b._pris) {
      s += aire(n, o.left, o.right, o.top, o.bottom);
    }
    if (seuls) return s;
    final e = mord(n, b);
    return e > 0 ? s + e * e * 3 : s;
  }

  double croise(Rect p, Rect q) {
    final o = p.intersect(q);
    return o.width > 1 && o.height > 1 ? o.width * o.height : 0;
  }

  // Vrai quand il n'y a plus rien à bouger.
  bool ecarte(NomTerrain n, double l, double r, [double max = 18]) {
    final u = r - n._l;
    final v = n._r - l;
    if (u <= .5 || v <= .5 || math.min(u, v) > max) return true;
    final avant = n._dx;
    n._dx += u < v ? u : -v;
    borne(n);
    return (n._dx - avant).abs() <= .5;
  }

  void pousse() {
    for (var k = 0, fini = false; k < 12 && !fini; k++) {
      fini = true;
      for (var i = 0; i < noms.length; i++) {
        for (var j = i + 1; j < noms.length; j++) {
          final p = noms[i];
          final q = noms[j];
          if (p._y >= q._b + 1 || q._y >= p._b + 1) continue;
          final t = math.min(p._r, q._r) - math.max(p._l, q._l) + 3;
          if (t > .5) {
            final s = p.centre.dx <= q.centre.dx ? 1 : -1;
            p._dx -= s * t / 2;
            q._dx += s * t / 2;
            borne(p);
            borne(q);
            fini = false;
          }
        }
      }
      for (final n in marques) {
        for (final o in n._pris) {
          if (n._y < o.bottom - 2 &&
              n._b > o.top &&
              !ecarte(n, o.left, o.right, 30)) {
            fini = false;
          }
        }
      }
      for (final n in noms) {
        for (final b in noms) {
          if (identical(n, b)) continue;
          for (final o in b._pris) {
            if (n._y < o.bottom &&
                n._b > o.top &&
                !ecarte(n, o.left, o.right)) {
              fini = false;
            }
          }
          if (seuls) continue;
          final y = b.centre.dy.clamp(n._y, n._b) - b.centre.dy;
          if (y.abs() < a) {
            final d = math.sqrt(a * a - y * y);
            if (!ecarte(n, b.centre.dx - d, b.centre.dx + d)) fini = false;
          }
        }
      }
    }
  }

  double range() {
    for (final b in noms) {
      forme(b);
      b._gene = 0;
    }
    pousse();
    var s = 0.0;
    for (final n in noms) {
      s += formes[n._f].cout;
      for (final b in noms) {
        if (identical(n, b)) continue;
        final v = gene(n, b);
        s += v;
        n._gene += v;
        b._gene += v;
      }
    }
    for (final n in marques) {
      if (n._cotes.isNotEmpty && n._cote != n._cotes.first) s += 6;
      for (final o in n._pris) {
        final v = aire(n, o.left, o.right, o.top, o.bottom - 2);
        s += v;
        n._gene += v;
        for (final b in noms) {
          if (identical(n, b)) continue;
          final v = croise(
            o,
            Rect.fromCenter(
              center: b.centre,
              width: 2 * rayon - 10,
              height: 18,
            ),
          );
          s += v;
          n._gene += v;
        }
        for (final b in marques) {
          if (identical(n, b)) continue;
          for (final q in b._pris) {
            final v = croise(o, q) / 2;
            s += v;
            n._gene += v;
            b._gene += v;
          }
        }
      }
    }
    return s;
  }

  double cherche() {
    var v = range();
    for (var k = 0; k < 10 && v > 4; k++) {
      final genes = [
        for (final b in noms)
          if (b._gene > 4) b
      ];
      if (genes.isEmpty) break;
      NomTerrain? qui;
      var mieux = v - 1;
      var f = 0;
      var cote = 0;
      for (final n in genes) {
        final f0 = n._f;
        final d0 = n._cote;
        for (final d in n._cotes.isEmpty ? [d0] : n._cotes) {
          n._cote = d;
          for (var e = 0; e < formes.length; e++) {
            if (e == f0 && d == d0) continue;
            if (formes[e].deux && n.deuxLignes == null) continue;
            n._f = e;
            final t = range();
            if (t < mieux) {
              mieux = t;
              qui = n;
              f = e;
              cote = d;
            }
          }
        }
        n
          .._f = f0
          .._cote = d0;
      }
      if (qui == null) {
        range();
        break;
      }
      qui
        .._f = f
        .._cote = cote;
      v = range();
    }
    return v;
  }

  // Deuxième essai, en partant des noms composés sur deux lignes : on garde
  // le meilleur.
  final v = cherche();
  if (noms.any((b) => b._gene > 4)) {
    final avant = [for (final b in noms) (b._f, b._cote)];
    final deux = formes.indexWhere((f) => f.deux);
    for (final b in noms) {
      b._f = b.deuxLignes == null ? 0 : deux;
    }
    if (cherche() >= v) {
      for (var i = 0; i < noms.length; i++) {
        noms[i]
          .._f = avant[i].$1
          .._cote = avant[i].$2;
      }
      range();
    }
  }
}
