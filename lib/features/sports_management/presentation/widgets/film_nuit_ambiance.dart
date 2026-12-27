part of 'film_nuit.dart';

/// Une lampe qui s'allume : deux hésitations, puis pleine lumière.
double _allume(double t) => t <= 0
    ? 0
    : t < .05
        ? .75
        : t < .11
            ? .12
            : t < .17
                ? .9
                : t < .23
                    ? .35
                    : math.min(1, .75 + (t - .23) * 1.4);

/// Ce qui se passe dans le stade : d'abord la nuit et les téléphones, puis les
/// projecteurs, le tifo, les drapeaux et les fumigènes.
extension on _Plan {
  StadeEtat ambiance(
    double t,
    double v,
    List<(Offset, double, double)> cercles,
    List<(Offset, double, double)> ombres,
  ) {
    const pi = math.pi;
    final t0 = tA + 1.15;
    final onze = [
      for (final e in lignes)
        if (e.joueurs.first.terrain) e,
    ];
    final complet = onze.isEmpty ? tA : onze.last.fin;
    final lampes = [
      for (final d in const [0, .2, .38, .54]) _allume(t - t0 - d),
    ];
    final jour = lampes.reduce((a, b) => a + b) / 4;
    var saut = .3, tir = t0 + 1.25;
    _Ligne? vise;
    for (final e in onze) {
      saut = math.max(
        saut,
        math.sin(pi * _seg(t, e.fin - .5, e.fin + 1.3)),
      );
      final f = e.joueurs.first.t2 - .1;
      if (t > f) tir = f;
      if (t > e.debut && t <= e.fin + .3) vise = e;
    }
    saut = math.max(saut, math.sin(pi * _seg(t, t0 + .3, rang1 + .2))) *
        _seg(t, t0, t0 + .5);
    final ronds = <double>[
      for (final (c, r, a) in ombres) ...[c.dx, c.dy, r, a, 0, 0, 0, 0],
      for (final (c, r, a) in cercles) ...[c.dx, c.dy, r, a, 1, .045, 0, 0],
    ];
    // Les projecteurs balaient le terrain, puis se posent sur la ligne qu'on
    // présente.
    final faisceaux = <double>[];
    final fort = (.42 - .24 * _seg(t, rang1 - .3, rang1 + .6)) *
        jour *
        math.min(1, v * 2);
    if (fort > .01) {
      const pieds = [-41.0, -14.0, 14.0, 41.0, -27.0, 27.0];
      for (final (i, a) in pieds.indexed) {
        var x = 30 * math.sin(t * .85 + i * 1.35);
        var y = 8 + 34 * math.cos(t * .6 + i * 2.1);
        var k = 0.0;
        if (vise != null) {
          k = _doux(_seg(t, vise.debut, vise.debut + .9));
          final c = vise.joueurs[i % vise.joueurs.length];
          x = _mi(x, c.x, k);
          y = _mi(y, c.y, k);
        }
        faisceaux.addAll([a, 87.8, 40, x, y, 0, fort]);
        ronds.addAll([
          x,
          y,
          _mi(12, 8.5, k),
          .26 * fort + (vise == null ? 0 : .05 * k),
          2,
          0,
          0,
          0,
        ]);
      }
    }
    return (
      nombres: {
        't': t,
        'jour': jour,
        'plat': _doux(_seg(t, tT - .75, tT - .05)),
        'tel': _seg(t, tA, tA + .5) * math.max(0, 1 - jour * 1.6),
        'feuille': 1.1 * _seg(t, t0 + .75, t0 + 1.7),
        'baisse': 1.1 * _seg(t, rang1 + .6, rang1 + 1.7),
        'toile': _arrive(_seg(t, t0 + .65, t0 + 1.75)) *
            (1 - _doux(_seg(t, rang1 + .5, rang1 + 1.5))),
        'drap': _seg(t, t0 + .5, t0 + 1.5),
        'fete': t0 + 1.55,
        'feu': t0 + 1.35,
        'fini': rang1 - 1.5,
        'saut': saut,
        'tir': t < tir ? 1000 : tir,
        'conf': t - complet + .15,
      },
      lampes: lampes,
      ronds: ronds,
      faisceaux: faisceaux,
    );
  }
}
