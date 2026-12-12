import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Icône de la cérémonie : un ballon de football doré posé sur un petit socle.
/// Dessin original, sans reprendre le trophée officiel.
class BallonDorIcon extends StatelessWidget {
  const BallonDorIcon({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ballon d’or',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _BallonDorPainter()),
      ),
    );
  }
}

class _BallonDorPainter extends CustomPainter {
  static const _gold = Color(0xFFFFD76A);
  static const _goldMid = Color(0xFFF2B632);
  static const _goldDeep = Color(0xFF9A6A12);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ballCenter = Offset(w * .5, h * .4);
    final r = w * .36;

    // Socle : un col et une base arrondie.
    final base = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_goldMid, _goldDeep],
      ).createShader(Rect.fromLTWH(0, h * .72, w, h * .28));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * .43, h * .72, w * .14, h * .1),
        Radius.circular(w * .02),
      ),
      base,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * .24, h * .81, w * .52, h * .13),
        Radius.circular(w * .05),
      ),
      base,
    );

    // Ballon doré.
    canvas.drawCircle(
      ballCenter,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.35, -.4),
          colors: [Color(0xFFFFF0B8), _gold, _goldMid],
          stops: [0, .45, 1],
        ).createShader(Rect.fromCircle(center: ballCenter, radius: r)),
    );

    // Pentagone central et coutures, comme un ballon classique.
    final patch = Paint()..color = _goldDeep;
    final pentagon = Path();
    final pr = r * .36;
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      final p = ballCenter + Offset(math.cos(a), math.sin(a)) * pr;
      i == 0 ? pentagon.moveTo(p.dx, p.dy) : pentagon.lineTo(p.dx, p.dy);
    }
    pentagon.close();
    canvas.drawPath(pentagon, patch);
    final seam = Paint()
      ..color = _goldDeep
      ..strokeWidth = w * .035
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      final from = ballCenter + Offset(math.cos(a), math.sin(a)) * pr;
      final to = ballCenter + Offset(math.cos(a), math.sin(a)) * r * .92;
      canvas.drawLine(from, to, seam);
    }
    canvas.drawCircle(
      ballCenter,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * .03
        ..color = _goldDeep,
    );
  }

  @override
  bool shouldRepaint(covariant _BallonDorPainter oldDelegate) => false;
}
