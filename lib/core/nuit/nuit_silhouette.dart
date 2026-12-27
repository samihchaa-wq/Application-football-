import 'package:flutter/material.dart';

/// Un joueur sans photo : une silhouette grise, la même pour tous.
class NuitSilhouette extends StatelessWidget {
  const NuitSilhouette({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(
        painter: _Silhouette(),
        child: SizedBox.expand(),
      );
}

class _Silhouette extends CustomPainter {
  const _Silhouette();

  @override
  void paint(Canvas canvas, Size size) {
    final e = size.shortestSide / 58;
    canvas
      ..translate((size.width - 56 * e) / 2, (size.height - 58 * e) / 2)
      ..scale(e)
      ..translate(-4, -6);
    final p = Paint()..color = const Color(0xFF8A95A3);
    canvas
      ..drawPath(
        Path()
          ..moveTo(25.5, 36)
          ..relativeLineTo(13, 0)
          ..relativeLineTo(0, 13)
          ..relativeCubicTo(-2, 5, -11, 5, -13, 0)
          ..close(),
        p,
      )
      ..drawPath(
        Path()
          ..moveTo(4, 64)
          ..relativeCubicTo(.5, -10, 5, -14, 21, -17.5)
          ..relativeCubicTo(2, 3, 12, 3, 14, 0)
          ..cubicTo(55, 50, 59.5, 54, 60, 64)
          ..close(),
        p,
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(32, 26), width: 25, height: 31),
        p,
      );
  }

  @override
  bool shouldRepaint(_Silhouette oldDelegate) => false;
}
