import 'package:flutter/material.dart';

/// Les trois petits dessins d'un match dans le nouveau design : le ballon (un
/// but), la chaussure (une passe décisive), la couronne (Homme du match).
/// Repris trait pour trait des maquettes.
enum DessinMatch {
  balle(Size(24, 24)),
  crampon(Size(52, 38)),
  couronne(Size(30, 24));

  const DessinMatch(this.boite);
  final Size boite;
}

class DessinMatchNuit extends StatelessWidget {
  /// Le ballon.
  const DessinMatchNuit.balle({double taille = 19, super.key})
      : dessin = DessinMatch.balle,
        _l = taille,
        _h = taille;

  /// La chaussure, un peu plus large que haute.
  const DessinMatchNuit.crampon({double taille = 19, super.key})
      : dessin = DessinMatch.crampon,
        _l = taille * 26 / 19,
        _h = taille;

  const DessinMatchNuit.couronne({double largeur = 28, super.key})
      : dessin = DessinMatch.couronne,
        _l = largeur,
        _h = largeur * 23 / 28;

  final DessinMatch dessin;
  final double _l;
  final double _h;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(size: Size(_l, _h), painter: _Peintre(dessin)),
      );
}

const _noir = Color(0xFF0B1210);

class _Peintre extends CustomPainter {
  const _Peintre(this.dessin);

  final DessinMatch dessin;

  @override
  void paint(Canvas canvas, Size size) {
    final b = dessin.boite;
    final e = size.width / b.width < size.height / b.height
        ? size.width / b.width
        : size.height / b.height;
    canvas
      ..save()
      ..translate(
          (size.width - b.width * e) / 2, (size.height - b.height * e) / 2)
      ..scale(e);
    final plein = Paint()..isAntiAlias = true;
    Paint trait(double l, [Color c = _noir]) => Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = l
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = c;
    switch (dessin) {
      case DessinMatch.balle:
        const centre = Offset(12, 12);
        canvas
          ..drawCircle(centre, 11, plein..color = Colors.white)
          ..drawCircle(centre, 11, trait(1.6))
          ..drawPath(_pentagones, Paint()..color = _noir)
          ..drawPath(_coutures, trait(1.1)..strokeCap = StrokeCap.butt);
      case DessinMatch.crampon:
        canvas
          ..drawPath(_ombre, Paint()..color = _noir)
          ..drawPath(_ombre, trait(5.8))
          ..drawPath(_chaussure, Paint()..color = Colors.white)
          ..drawPath(_lacets, trait(2.1));
      case DessinMatch.couronne:
        canvas
          ..drawPath(_couronne, Paint()..color = const Color(0xFFFFC21F))
          ..drawPath(_couronne, trait(1.8))
          ..drawPath(_bandeau, trait(1.3)..strokeCap = StrokeCap.butt)
          ..drawCircle(
            const Offset(15, 13.6),
            1.9,
            Paint()..color = const Color(0xFFD71932),
          );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Peintre ancien) => ancien.dessin != dessin;
}

final _pentagones =
    cheminSvg('M12 7.700l4.100 3-1.600 4.800h-5L7.900 10.700zM8 1.500l2 2 2'
        ' .5 2-.5 2-2zM20.800 4.900l-1.300 2.600.1 2 1.100 1.700 2.600'
        ' 1.400zM21.500 18.200l-2.900-.5-1.900.8-1.300 1.500-.5 2.900z'
        'M9.100 22.900l-.5-2.900-1.300-1.500-1.900-.8-2.900.5zM.7'
        ' 12.600l2.600-1.400 1.100-1.700.1-2-1.300-2.600z');
final _coutures =
    cheminSvg('M12 8V3.700M15.800 10.800l4.100-1.400M14.400 15.200l2.500'
        ' 3.500M9.600 15.200l-2.500 3.500M8.200 10.800L4.100 9.400');
final _ombre =
    cheminSvg('M5.6 9.8C5.5 13.2 6.7 15.2 5.9 18.4C5.3 20.8 5 22.4 5.3 24.4'
        'C5.6 26.3 6.9 27.2 8.6 27.2H41C45 27.2 47.7 24 47.5 20.2C47.3'
        ' 17 45.2 15.4 41.6 14.6C35.8 13.3 31.2 12.2 27.4 7.2C26.3 5.8'
        ' 24.4 5.5 23.1 6.6C19.4 9.7 13 11.2 8.8 8.3C7.5 7.4 5.7 8.1'
        ' 5.6 9.8ZM8 28h6.2l-1.2 5.8H9.2zM17.2 28h6.2l-1.2 5.8h-3.8z'
        'M27.6 28h6.2l-1.2 5.8h-3.8zM36.6 28h6.2l-1.5 5.8h-3.5z');
final _chaussure =
    cheminSvg('M5.6 9.8C5.5 13.2 6.7 15.2 5.9 18.4C5.3 20.8 5.1 22.4 5.4'
        ' 24.2H40.8C44.6 24.2 47.4 22.8 47.5 20.2C47.3 17 45.2 15.4'
        ' 41.6 14.6C35.8 13.3 31.2 12.2 27.4 7.2C26.3 5.8 24.4 5.5'
        ' 23.1 6.6C19.4 9.7 13 11.2 8.8 8.3C7.5 7.4 5.7 8.1 5.6 9.8ZM8'
        ' 28h6.2l-1.2 5.8H9.2zM17.2 28h6.2l-1.2 5.8h-3.8zM27.6 28h6.2l'
        '-1.2 5.8h-3.8zM36.6 28h6.2l-1.5 5.8h-3.5z');
final _lacets =
    cheminSvg('M28.6 9L24.2 12.6M32.4 11.4L28.4 15.4M36.4 13L32.8 17.4');
final _couronne =
    cheminSvg('M4.500 21.500h21l2.600-13.200-6.700 4.300L15 2.500l-6.400'
        ' 10.100-6.700-4.300z');
final _bandeau = cheminSvg('M5.300 18.200h19.400');

/// Lit un tracé écrit comme dans une image SVG : M, L, H, V, C, Q, Z, en
/// grand (place exacte) ou en petit (depuis le point d'avant).
Path cheminSvg(String d) {
  final p = Path();
  final mots = RegExp(r'[a-zA-Z]|-?(?:\d+\.?\d*|\.\d+)').allMatches(d);
  final suite = [for (final m in mots) m[0]!];
  var i = 0;
  var x = 0.0, y = 0.0, dx = 0.0, dy = 0.0;
  var ordre = '';
  double n() => double.parse(suite[i++]);
  while (i < suite.length) {
    if (RegExp('[a-zA-Z]').hasMatch(suite[i])) ordre = suite[i++];
    final rel = ordre == ordre.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (ordre.toUpperCase()) {
      case 'M':
        x = ox + n();
        y = oy + n();
        dx = x;
        dy = y;
        p.moveTo(x, y);
        ordre = rel ? 'l' : 'L';
      case 'L':
        x = ox + n();
        y = oy + n();
        p.lineTo(x, y);
      case 'H':
        x = ox + n();
        p.lineTo(x, y);
      case 'V':
        y = oy + n();
        p.lineTo(x, y);
      case 'C':
        final a = ox + n(), b = oy + n(), c = ox + n(), e = oy + n();
        x = ox + n();
        y = oy + n();
        p.cubicTo(a, b, c, e, x, y);
      case 'Q':
        final a = ox + n(), b = oy + n();
        x = ox + n();
        y = oy + n();
        p.quadraticBezierTo(a, b, x, y);
      case 'Z':
        p.close();
        x = dx;
        y = dy;
      default:
        throw FormatException('Tracé inconnu', ordre);
    }
  }
  return p;
}
