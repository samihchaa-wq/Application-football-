import 'package:flutter/material.dart';

/// Le ballon d'un but, la chaussure d'une passe et la couronne de l'homme du
/// match, repris tels quels des maquettes (`joueur-badges`, « a-dessins »).
class DessinNuit extends StatelessWidget {
  const DessinNuit.ballon({this.hauteur = 19, super.key})
      : _traits = _ballon,
        _boite = const Size(24, 24);

  const DessinNuit.chaussure({this.hauteur = 19, super.key})
      : _traits = _chaussure,
        _boite = const Size(52, 38);

  const DessinNuit.couronne({this.hauteur = 15.2, super.key})
      : _traits = _couronne,
        _boite = const Size(30, 24);

  final double hauteur;
  final List<_Trait> _traits;
  final Size _boite;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(hauteur * _boite.width / _boite.height, hauteur),
        painter: _Peintre(_traits, _boite),
      );
}

typedef _Trait = ({String d, Color? fond, Color? tour, double epais});

const _noir = Color(0xFF0B1210);
const _blanc = Colors.white;

const _semelle = 'M8 28h6.2l-1.2 5.8H9.2zM17.2 28h6.2l-1.2 5.8h-3.8z'
    'M27.6 28h6.2l-1.2 5.8h-3.8zM36.6 28h6.2l-1.5 5.8h-3.5z';

const _ballon = <_Trait>[
  (
    // Un rond de 11, en quatre courbes.
    d: 'M12 1C18.075 1 23 5.925 23 12C23 18.075 18.075 23 12 23'
        'C5.925 23 1 18.075 1 12C1 5.925 5.925 1 12 1z',
    fond: _blanc,
    tour: _noir,
    epais: 1.6
  ),
  (
    d: 'M12 7.7l4.1 3-1.6 4.8h-5L7.9 10.7zM8 1.5l2 2 2 .5 2-.5 2-2z'
        'M20.8 4.9l-1.3 2.6 .1 2 1.1 1.7 2.6 1.4zM21.5 18.2l-2.9-.5-1.9 .8'
        '-1.3 1.5-.5 2.9zM9.1 22.9l-.5-2.9-1.3-1.5-1.9-.8-2.9 .5z'
        'M.7 12.6l2.6-1.4 1.1-1.7 .1-2-1.3-2.6z',
    fond: _noir,
    tour: null,
    epais: 0
  ),
  (
    d: 'M12 8V3.7M15.8 10.8l4.1-1.4M14.4 15.2l2.5 3.5M9.6 15.2l-2.5 3.5'
        'M8.2 10.8L4.1 9.4',
    fond: null,
    tour: _noir,
    epais: 1.1
  ),
];

const _chaussure = <_Trait>[
  (
    d: 'M5.6 9.8C5.5 13.2 6.7 15.2 5.9 18.4C5.3 20.8 5 22.4 5.3 24.4'
        'C5.6 26.3 6.9 27.2 8.6 27.2H41C45 27.2 47.7 24 47.5 20.2'
        'C47.3 17 45.2 15.4 41.6 14.6C35.8 13.3 31.2 12.2 27.4 7.2'
        'C26.3 5.8 24.4 5.5 23.1 6.6C19.4 9.7 13 11.2 8.8 8.3'
        'C7.5 7.4 5.7 8.1 5.6 9.8Z$_semelle',
    fond: _noir,
    tour: _noir,
    epais: 5.8
  ),
  (
    d: 'M5.6 9.8C5.5 13.2 6.7 15.2 5.9 18.4C5.3 20.8 5.1 22.4 5.4 24.2'
        'H40.8C44.6 24.2 47.4 22.8 47.5 20.2C47.3 17 45.2 15.4 41.6 14.6'
        'C35.8 13.3 31.2 12.2 27.4 7.2C26.3 5.8 24.4 5.5 23.1 6.6'
        'C19.4 9.7 13 11.2 8.8 8.3C7.5 7.4 5.7 8.1 5.6 9.8Z$_semelle',
    fond: _blanc,
    tour: null,
    epais: 0
  ),
  (
    d: 'M28.6 9L24.2 12.6M32.4 11.4L28.4 15.4M36.4 13L32.8 17.4',
    fond: null,
    tour: _noir,
    epais: 2.1
  ),
];

const _couronne = <_Trait>[
  (
    d: 'M4.5 21.5h21l2.6-13.2-6.7 4.3L15 2.5l-6.4 10.1-6.7-4.3z',
    fond: Color(0xFFFFC21F),
    tour: _noir,
    epais: 1.8
  ),
  (d: 'M5.3 18.2h19.4', fond: null, tour: _noir, epais: 1.3),
  (
    d: 'M15 11.7C16.05 11.7 16.9 12.55 16.9 13.6C16.9 14.65 16.05 15.5 15 15.5'
        'C13.95 15.5 13.1 14.65 13.1 13.6C13.1 12.55 13.95 11.7 15 11.7z',
    fond: Color(0xFFD71932),
    tour: null,
    epais: 0
  ),
];

class _Peintre extends CustomPainter {
  const _Peintre(this.traits, this.boite);

  final List<_Trait> traits;
  final Size boite;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / boite.width, size.height / boite.height);
    for (final t in traits) {
      final c = _chemin(t.d);
      if (t.fond != null) canvas.drawPath(c, Paint()..color = t.fond!);
      if (t.tour != null) {
        canvas.drawPath(
          c,
          Paint()
            ..color = t.tour!
            ..style = PaintingStyle.stroke
            ..strokeWidth = t.epais
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Peintre ancien) => ancien.traits != traits;
}

final _chemins = <String, Path>{};
final _morceaux = RegExp(r'[MLHVCZlhz]|-?(?:\d+\.?\d*|\.\d+)');

/// Lit le dessin d'un fichier SVG, pour les seuls ordres utilisés ici.
Path _chemin(String d) => _chemins.putIfAbsent(d, () {
      final p = Path();
      final m = [for (final x in _morceaux.allMatches(d)) x[0]!];
      var i = 0;
      var ordre = '';
      var (x, y) = (0.0, 0.0);
      double n() => double.parse(m[i++]);
      while (i < m.length) {
        if (RegExp('[A-Za-z]').hasMatch(m[i])) ordre = m[i++];
        switch (ordre) {
          case 'M':
            p.moveTo(x = n(), y = n());
            ordre = 'L';
          case 'L':
            p.lineTo(x = n(), y = n());
          case 'l':
            p.lineTo(x += n(), y += n());
          case 'H':
            p.lineTo(x = n(), y);
          case 'h':
            p.lineTo(x += n(), y);
          case 'V':
            p.lineTo(x, y = n());
          case 'C':
            p.cubicTo(n(), n(), n(), n(), x = n(), y = n());
          default:
            p.close();
        }
      }
      return p;
    });
