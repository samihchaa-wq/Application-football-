part of 'terrain_nuit.dart';

/// La pelouse vue de dessus : onze bandes tondues, un grain d'herbe, et les
/// lignes d'un vrai terrain.
class PelouseNuit extends StatelessWidget {
  const PelouseNuit({this.trait = .34, super.key});

  /// La largeur d'une ligne, en mètres.
  final double trait;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _Bandes(),
        foregroundPainter: LignesNuit(trait: trait),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/composition/herbe_nuit.webp'),
              repeat: ImageRepeat.repeat,
              alignment: Alignment.topLeft,
              scale: 2,
            ),
          ),
          child: SizedBox.expand(),
        ),
      );
}

class _Bandes extends CustomPainter {
  const _Bandes();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF2B7F40),
    );
    final sombre = Paint()..color = const Color(0xFF247039);
    final bande = size.height * .095454;
    for (var i = 1; i < 11; i += 2) {
      canvas.drawRect(
        Rect.fromLTWH(0, size.height * .022727 + i * bande, size.width, bande),
        sombre,
      );
    }
  }

  @override
  bool shouldRepaint(_Bandes old) => false;
}

/// Le terrain, en mètres : 105 sur 68, avec les vraies surfaces, le rond de
/// 9 m 15 et ses arcs.
class LignesNuit extends CustomPainter {
  const LignesNuit({required this.trait});

  /// La largeur d'une ligne, en mètres.
  final double trait;

  /// La pelouse entière, bords compris.
  static const largeur = 74.8;
  static const longueur = 110.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / largeur, size.height / longueur);
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = trait;
    final point = Paint()..color = Colors.white;
    const milieu = Offset(37.4, 55);
    canvas
      ..drawRect(const Rect.fromLTWH(3.4, 2.5, 68, 105), p)
      ..drawLine(const Offset(3.4, 55), const Offset(71.4, 55), p)
      ..drawCircle(milieu, 9.15, p)
      ..drawCircle(milieu, .6, point);
    for (final bas in [false, true]) {
      canvas.save();
      if (bas) {
        canvas
          ..translate(0, longueur)
          ..scale(1, -1);
      }
      canvas
        ..drawRect(const Rect.fromLTRB(17.24, 2.5, 57.56, 19), p)
        ..drawRect(const Rect.fromLTRB(28.24, 2.5, 46.56, 8), p)
        ..drawArc(
          Rect.fromCircle(center: const Offset(37.4, 13.5), radius: 9.15),
          math.asin(5.5 / 9.15),
          math.pi - 2 * math.asin(5.5 / 9.15),
          false,
          p,
        )
        ..drawArc(
          Rect.fromCircle(center: const Offset(3.4, 2.5), radius: 1),
          0,
          math.pi / 2,
          false,
          p,
        )
        ..drawArc(
          Rect.fromCircle(center: const Offset(71.4, 2.5), radius: 1),
          math.pi / 2,
          math.pi / 2,
          false,
          p,
        )
        ..drawCircle(const Offset(37.4, 13.5), .6, point)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(LignesNuit old) => old.trait != trait;
}

/// Une place libre : un rond en pointillé, plein quand on peut y aller.
class _RondPointille extends CustomPainter {
  const _RondPointille({required this.fond, required this.plein});

  final Color fond;
  final bool plein;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 - 1;
    final centre = size.center(Offset.zero);
    canvas.drawCircle(centre, r, Paint()..color = fond);
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = plein ? 3 : 2;
    if (plein) {
      canvas.drawCircle(centre, r, p);
      return;
    }
    const n = 16;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: r),
        i * 2 * math.pi / n,
        1.15 * math.pi / n,
        false,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_RondPointille old) =>
      old.fond != fond || old.plein != plein;
}
