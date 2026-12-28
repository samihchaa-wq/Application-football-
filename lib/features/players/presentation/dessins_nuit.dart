import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

/// Le ballon d'un but, la chaussure à crampons d'une passe décisive et la
/// couronne de l'homme du match, sans cadre. Sur la pelouse, une [ombre] douce
/// les détache du vert et des maillots.
/// Licence du ballon et de la couronne : `assets/fonts/LICENSE-dessins.txt`.
class DessinNuit extends StatelessWidget {
  const DessinNuit.ballon({
    this.hauteur = 18,
    this.couleur = Colors.white,
    this.ombre = false,
    super.key,
  })  : _trace = _ballon,
        _boite = const Size(24, 24);

  /// Un peu d'air au-dessus et au-dessous : à la même hauteur, elle paraît
  /// aussi grosse que le ballon.
  const DessinNuit.chaussure({
    this.hauteur = 18,
    this.couleur = Colors.white,
    this.ombre = false,
    super.key,
  })  : _trace = _chaussure,
        _boite = const Size(22, 15.5);

  const DessinNuit.couronne({
    this.hauteur = 14,
    this.couleur = NuitCouleurs.or,
    this.ombre = false,
    super.key,
  })  : _trace = _couronne,
        _boite = const Size(28.3, 23);

  final double hauteur;
  final Color couleur;
  final bool ombre;
  final String _trace;
  final Size _boite;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(hauteur * _boite.width / _boite.height, hauteur),
        painter: _Peintre(_trace, _boite, couleur, ombre),
      );
}

const _ballon = 'M12 0C5.37 0 0 5.37 0 12C0 18.63 5.37 24 12 24'
    'C18.63 24 24 18.63 24 12C23.99 5.38 18.62 0.01 12 -0ZM12.92 4.54'
    'L15.78 2.58C17.42 3.24 18.86 4.31 19.96 5.69L19.04 8.8'
    'C19.01 8.8 18.99 8.81 18.96 8.82L16.33 9.67'
    'C16.29 9.69 16.25 9.7 16.22 9.72L12.92 7.46'
    'C12.92 7.43 12.92 7.41 12.92 7.38L12.92 4.62'
    'C12.92 4.59 12.92 4.57 12.92 4.54ZM8.22 2.58L11.08 4.54'
    'C11.08 4.57 11.08 4.59 11.08 4.62L11.08 7.38'
    'C11.08 7.41 11.08 7.43 11.08 7.46L7.78 9.73'
    'C7.74 9.71 7.71 9.69 7.67 9.68L5.03 8.82'
    'C5.01 8.82 4.99 8.81 4.96 8.8L4.04 5.7C5.14 4.31 6.58 3.24 8.22 2.58'
    'ZM6.72 17.47L3.45 17.47C2.49 15.98 1.94 14.27 1.86 12.5L4.4 10.55'
    'C4.42 10.56 4.44 10.57 4.46 10.58L7.1 11.44'
    'C7.13 11.45 7.17 11.45 7.21 11.46L8.45 15.09'
    'C8.43 15.11 8.42 15.13 8.4 15.15L6.77 17.39'
    'C6.75 17.42 6.74 17.44 6.72 17.47ZM14.62 21.81'
    'C12.9 22.26 11.1 22.26 9.38 21.81L8.22 18.53'
    'C8.24 18.51 8.25 18.5 8.27 18.48L9.89 16.23'
    'C9.91 16.21 9.93 16.18 9.95 16.15L14.05 16.15'
    'C14.07 16.18 14.09 16.21 14.11 16.23L15.73 18.48'
    'C15.75 18.5 15.76 18.51 15.78 18.53L14.62 21.81ZM17.28 17.47'
    'C17.26 17.44 17.25 17.41 17.23 17.39L15.6 15.15'
    'C15.58 15.13 15.57 15.11 15.55 15.09L16.79 11.46'
    'C16.83 11.45 16.87 11.45 16.9 11.44L19.53 10.58'
    'C19.56 10.57 19.58 10.56 19.6 10.55L22.14 12.5'
    'C22.05 14.27 21.51 15.98 20.55 17.47L17.28 17.47Z';

const _chaussure = 'M0.76 3.74C0.96 2.94 1.76 2.44 2.56 2.84'
    'C4.36 3.64 6.16 3.24 7.96 1.84C8.76 1.24 9.76 1.34 10.36 2.24'
    'C10.71 2.76 11.08 3.23 11.48 3.66L9.32 6.54'
    'C9.1 6.83 9.16 7.26 9.46 7.48C9.75 7.7 10.18 7.64 10.4 7.35'
    'L12.46 4.6C12.97 5.01 13.51 5.38 14.1 5.69L12.42 7.93'
    'C12.2 8.23 12.26 8.66 12.55 8.88C12.85 9.1 13.28 9.04 13.5 8.74'
    'L15.36 6.26C15.98 6.49 16.64 6.68 17.36 6.84'
    'C19.26 7.24 20.86 7.44 21.56 8.74'
    'C22.26 10.04 21.46 11.34 19.56 11.34L19.17 11.34L18.86 13.44'
    'C18.79 13.84 18.57 14.04 18.21 14.04L17.61 14.04'
    'C17.24 14.04 17.02 13.84 16.96 13.44L16.65 11.34L15.07 11.34'
    'L14.76 13.44C14.69 13.84 14.47 14.04 14.11 14.04L13.51 14.04'
    'C13.14 14.04 12.92 13.84 12.86 13.44L12.55 11.34L8.07 11.34'
    'L7.76 13.44C7.69 13.84 7.47 14.04 7.11 14.04L6.51 14.04'
    'C6.14 14.04 5.92 13.84 5.86 13.44L5.55 11.34L3.87 11.34L3.56 13.44'
    'C3.49 13.84 3.27 14.04 2.91 14.04L2.31 14.04'
    'C1.94 14.04 1.72 13.84 1.66 13.44L1.33 11.2'
    'C0.84 11 0.49 10.6 0.36 9.94C0.06 8.34 0.16 5.94 0.76 3.74Z';

const _couronne = 'M28.12 8.35C28.12 8.37 28.12 8.38 28.11 8.39L25.27 21.38'
    'C25.09 22.32 24.27 23 23.31 23L4.99 23C4.03 23 3.2 22.32 3.02 21.38'
    'L0.19 8.39C0.19 8.38 0.18 8.37 0.18 8.35'
    'C0.02 7.47 0.47 6.59 1.28 6.2C2.09 5.8 3.06 6 3.65 6.67L7.86 11.21'
    'L12.33 1.17C12.33 1.17 12.33 1.17 12.33 1.16'
    'C12.66 0.45 13.37 -0 14.15 -0C14.93 -0 15.64 0.45 15.97 1.16'
    'C15.97 1.17 15.97 1.17 15.97 1.17L20.44 11.21L24.65 6.67'
    'C25.24 6.01 26.21 5.81 27.02 6.2C27.82 6.59 28.27 7.47 28.11 8.35'
    'L28.12 8.35Z';

class _Peintre extends CustomPainter {
  const _Peintre(this.trace, this.boite, this.couleur, this.ombre);

  final String trace;
  final Size boite;
  final Color couleur;
  final bool ombre;

  @override
  void paint(Canvas canvas, Size size) {
    final echelle = size.height / boite.height;
    final chemin = _chemin(trace);
    canvas.scale(size.width / boite.width, echelle);
    if (ombre) {
      final flou = Paint()
        ..color = const Color(0xB3000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.3 / echelle);
      canvas.drawPath(chemin.shift(Offset(0, .8 / echelle)), flou);
    }
    // Les pièces noires du ballon.
    if (trace == _ballon) {
      canvas.drawCircle(
        const Offset(12, 12),
        11,
        Paint()..color = NuitCouleurs.sol,
      );
    }
    canvas.drawPath(chemin, Paint()..color = couleur);
  }

  @override
  bool shouldRepaint(_Peintre ancien) =>
      ancien.trace != trace ||
      ancien.couleur != couleur ||
      ancien.ombre != ombre;
}

final _chemins = <String, Path>{};
final _morceaux = RegExp(r'[MLCZ]|-?\d+\.?\d*');

/// Lit un des tracés d'au-dessus : aller à, ligne, courbe, fermer.
Path _chemin(String d) => _chemins.putIfAbsent(d, () {
      final p = Path();
      final m = [for (final x in _morceaux.allMatches(d)) x[0]!];
      var i = 0;
      double n() => double.parse(m[i++]);
      while (i < m.length) {
        switch (m[i++]) {
          case 'M':
            p.moveTo(n(), n());
          case 'L':
            p.lineTo(n(), n());
          case 'C':
            p.cubicTo(n(), n(), n(), n(), n(), n());
          default:
            p.close();
        }
      }
      return p;
    });
