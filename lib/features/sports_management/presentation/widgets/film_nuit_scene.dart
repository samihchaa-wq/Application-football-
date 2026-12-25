part of 'film_nuit.dart';

/// Le terrain vu par la caméra. Tout est en mètres, le rond central au milieu,
/// l'attaque vers le haut.
class _Scene extends CustomPainter {
  const _Scene({
    required this.cam,
    required this.v,
    required this.z,
    required this.drapeau,
    required this.herbe,
    required this.ronds,
    required this.ombres,
  });

  final _Camera cam;

  /// 0 : vu d'au-dessus. 1 : vu de la tribune.
  final double v;
  final double z;
  final Color drapeau;
  final ui.Image? herbe;
  final List<(Offset, double, double)> ronds;
  final List<(Offset, double, double)> ombres;

  static const _l = LignesNuit.largeur / 2, _h = LignesNuit.longueur / 2;

  Offset _p(double x, double y, [double z = 0]) {
    final r = cam.regard(x, y, z);
    return Offset(r.x, r.y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final si = math.sin(cam.th);
    // Rien derrière la caméra.
    final pres = cam.p * si > 1e-4
        ? cam.y - .84 / (cam.p * si)
        : double.negativeInfinity;
    void poly(Iterable<Offset> pts, Color c) => canvas.drawPath(
          Path()..addPolygon(pts.toList(), true),
          Paint()..color = c,
        );
    void sol(double x0, double x1, double y0, double y1, Color c) {
      final bas = math.max(y0, pres);
      if (y1 > bas) {
        poly([_p(x0, bas), _p(x1, bas), _p(x1, y1), _p(x0, y1)], c);
      }
    }

    // La nuit autour, puis la pelouse tondue en bandes, comme sur la page.
    canvas.drawRect(Offset.zero & size, Paint()..color = NuitCouleurs.sol);
    if (v > .02) sol(-41, 41, -60, 60, const Color(0xFF154327));
    sol(-_l, _l, -_h, _h, const Color(0xFF247039));
    for (var k = 0; k < 11; k += 2) {
      sol(
        -_l,
        _l,
        math.max(-_h, 55 - 10.5 * (k + 1)),
        55 - 10.5 * k,
        const Color(0xFF2B7F40),
      );
    }
    final grain = herbe;
    if (v <= .02 && grain != null) {
      final r = Rect.fromPoints(_p(-_l, _h), _p(_l, -_h));
      final e = z / 2;
      canvas.drawRect(
        r,
        Paint()
          ..shader = ImageShader(
            grain,
            TileMode.repeated,
            TileMode.repeated,
            (Matrix4.identity()
                  ..translateByDouble(r.left, r.top, 0, 1)
                  ..scaleByDouble(e, e, 1, 1))
                .storage,
          ),
      );
    }
    _lignes(canvas, pres);
    // Un joueur vient de se poser : un cercle s'élargit dans l'herbe.
    for (final (c, r, a) in ronds) {
      canvas.drawPath(
        Path()
          ..addPolygon([
            for (var i = 0; i <= 30; i++)
              _p(
                c.dx + r * math.cos(i * math.pi / 15),
                c.dy + r * math.sin(i * math.pi / 15),
              ),
          ], false),
        Paint()
          ..color = Colors.white.withValues(alpha: a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    for (final (c, r, a) in ombres) {
      poly(
        [
          for (var i = 0; i < 18; i++)
            _p(
              c.dx + r * math.cos(i * math.pi / 9),
              c.dy + r * .8 * math.sin(i * math.pi / 9),
            ),
        ],
        Color.fromRGBO(4, 26, 12, a),
      );
    }
    if (v > .02) _buts(canvas, pres);
  }

  /// D'un demi-mètre vues de la tribune, plus fines vues d'au-dessus, comme
  /// sur la page.
  void _lignes(Canvas canvas, double pres) {
    final e = _mi(.17, .25, math.min(1, v * 4));
    final chemin = Path();
    void q(double x0, double x1, double y0, double y1) {
      final bas = math.max(y0, pres);
      if (y1 <= bas) return;
      chemin.addPolygon(
        [_p(x0, bas), _p(x1, bas), _p(x1, y1), _p(x0, y1)],
        true,
      );
    }

    void arc(double x, double y, double r, double a, double b, int n) {
      if (y + r < pres) return;
      Offset pt(double r, double u) => _p(
            x + r * math.cos(u),
            math.max(pres, y + r * math.sin(u)),
          );
      chemin.addPolygon([
        for (var i = 0; i <= n; i++) pt(r + e, _mi(a, b, i / n)),
        for (var i = n; i >= 0; i--) pt(r - e, _mi(a, b, i / n)),
      ], true);
    }

    for (final y in const [-52.5, 0.0, 52.5]) {
      q(-34 - e, 34 + e, y - e, y + e);
    }
    for (final x in const [-34.0, 34.0]) {
      q(x - e, x + e, -52.5, 52.5);
    }
    for (final c in const [-1, 1]) {
      void bande(double x0, double x1, double a, double b) =>
          c > 0 ? q(x0, x1, a, b) : q(x0, x1, -b, -a);
      bande(-20.16 - e, 20.16 + e, 36 - e, 36 + e);
      bande(-9.16 - e, 9.16 + e, 47 - e, 47 + e);
      for (final x in const [-1, 1]) {
        bande(x * 20.16 - e, x * 20.16 + e, 36, 52.5);
        bande(x * 9.16 - e, x * 9.16 + e, 47, 52.5);
      }
    }
    const pi = math.pi;
    arc(0, 0, 9.15, 0, pi, 30);
    arc(0, 0, 9.15, pi, 2 * pi, 30);
    final f = math.asin(5.5 / 9.15);
    arc(0, 41.5, 9.15, pi + f, 2 * pi - f, 18);
    arc(0, -41.5, 9.15, f, pi - f, 18);
    for (final (x, y, a) in const [
      (-34.0, 52.5, -pi / 2),
      (34.0, 52.5, pi),
      (34.0, -52.5, pi / 2),
      (-34.0, -52.5, 0.0),
    ]) {
      arc(x, y, 1, a, a + pi / 2, 5);
    }
    for (final y in const [-41.5, 0.0, 41.5]) {
      if (y - .6 < pres) continue;
      chemin.addPolygon([
        for (var i = 0; i < 14; i++)
          _p(.6 * math.cos(i * pi / 7), y + .6 * math.sin(i * pi / 7)),
      ], true);
    }
    canvas.drawPath(chemin, Paint()..color = Colors.white);
  }

  /// Les buts et leurs filets, les poteaux de corner.
  void _buts(Canvas canvas, double pres) {
    final a = math.min(1.0, v * 4);
    const x = 3.66, z = 2.44;
    for (final c in const [1, -1]) {
      final y = 52.5 * c, f = y + 2.1 * c;
      if (math.min(y, f) < pres) continue;
      final filet = Path();
      void trace(List<Offset> pts) => filet.addPolygon(pts, false);
      for (var i = 0; i <= 8; i++) {
        final u = _mi(-x, x, i / 8);
        trace([_p(u, y, z), _p(u, _mi(y, f, .45), z), _p(u, f)]);
      }
      for (var i = 1; i <= 4; i++) {
        final w = i / 4.5;
        final fond = _mi(y, f, .45 + w * .55), haut = z * (1 - w);
        trace([_p(-x, fond, haut), _p(x, fond, haut)]);
        trace([_p(-x, y, haut), _p(-x, fond, haut)]);
        trace([_p(x, y, haut), _p(x, fond, haut)]);
      }
      final trait = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = .8
        ..color = Colors.white.withValues(alpha: .38 * a);
      canvas
        ..drawPath(filet, trait)
        ..drawPath(
          Path()
            ..addPolygon(
              [_p(-x, y), _p(-x, y, z), _p(x, y, z), _p(x, y)],
              false,
            ),
          trait
            ..color = Colors.white.withValues(alpha: a)
            ..strokeWidth = math.max(1.3, .13 * cam.s * cam.regard(0, y).k),
        );
    }
    for (final x in const [-34.0, 34.0]) {
      for (final y in const [52.5, -52.5]) {
        if (y < pres) continue;
        canvas
          ..drawLine(
            _p(x, y),
            _p(x, y, 1.6),
            Paint()
              ..color = Colors.white.withValues(alpha: a)
              ..strokeWidth = 1.4,
          )
          ..drawPath(
            Path()
              ..addPolygon(
                [_p(x, y, 1.6), _p(x + .95, y, 1.3), _p(x, y, 1)],
                true,
              ),
            Paint()..color = drapeau.withValues(alpha: a),
          );
      }
    }
  }

  @override
  bool shouldRepaint(_Scene old) => true;
}
