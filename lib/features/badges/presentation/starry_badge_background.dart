import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';

bool isBallonDorBadgeColor(String? hex) =>
    hex?.trim().toUpperCase() == kBallonDorBadgeColorHex;

/// Fond des badges du Ballon d'or : ciel noir, beaucoup d'étoiles blanches qui
/// scintillent, étoiles filantes blanches. Sans animation si le téléphone
/// demande de réduire les mouvements.
class StarryBadgeBackground extends StatefulWidget {
  const StarryBadgeBackground({super.key});

  @override
  State<StarryBadgeBackground> createState() => _StarryBadgeBackgroundState();
}

class _StarryBadgeBackgroundState extends State<StarryBadgeBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _StarsPainter(_controller.value * 60),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _StarsPainter extends CustomPainter {
  _StarsPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    final scale = size.width / 300;
    final random = math.Random(11);
    for (var i = 0; i < 220; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final phase = random.nextDouble() * 6.28;
      final speed = 1.5 + random.nextDouble() * 3.5;
      final base = .35 + random.nextDouble() * .4;
      final alpha =
          (base + (1 - base) * (0.5 + 0.5 * math.sin(t * speed + phase)))
              .clamp(0.0, 1.0);
      final radius = (.5 + random.nextDouble() * 1.3) * scale;
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
      if (radius > 1.4 * scale) {
        final cross = Paint()
          ..color = Colors.white.withValues(alpha: alpha * .6)
          ..strokeWidth = .8 * scale;
        canvas.drawLine(
            Offset(x - 3.5 * scale, y), Offset(x + 3.5 * scale, y), cross);
        canvas.drawLine(
            Offset(x, y - 3.5 * scale), Offset(x, y + 3.5 * scale), cross);
      }
    }
    for (var i = 0; i < 9; i++) {
      final period = 1.4 + random.nextDouble() * 1.4;
      final offset = random.nextDouble() * period;
      final p = ((t + offset) % period) / period;
      final startX = random.nextDouble() * size.width * 1.2;
      final startY = -20 * scale + random.nextDouble() * size.height * .6;
      const dx = .8, dy = .6;
      final distance = p * size.width * 1.3;
      final head = Offset(
        startX - dx * distance + size.width * .2,
        startY + dy * distance,
      );
      final length = (70 + random.nextDouble() * 60) * scale;
      final tail = head + Offset(dx * length, -dy * length);
      final fade = math.sin(p * math.pi);
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..strokeWidth = 2 * scale
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(tail, head, [
            const Color(0x00FFFFFF),
            Colors.white.withValues(alpha: fade),
          ]),
      );
      canvas.drawCircle(
        head,
        2.4 * scale,
        Paint()..color = Colors.white.withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter old) => old.t != t;
}
