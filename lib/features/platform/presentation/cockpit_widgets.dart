import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';

/// État d'un indicateur : vert, orange, rouge, ou « pas mesuré ».
enum CockpitKind { ok, warn, bad, unknown }

/// Anneau de jauge : [fraction] entre 0 et 1, texte au centre.
class RingGauge extends StatelessWidget {
  const RingGauge({
    required this.fraction,
    required this.center,
    required this.label,
    this.color = AppTheme.success,
    super.key,
  });

  final double fraction;
  final String center;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }

  Widget _nuit() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 76,
            child: CustomPaint(
              painter: _RingPainter(
                fraction.clamp(0, 1).toDouble(),
                color,
                fond: NuitCouleurs.sol,
                trait: 7,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(center, style: NuitTexte.petit.enDemi),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          NuitEquilibre(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: NuitTexte.petit.enGris,
            ),
          ),
        ],
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(
    this.fraction,
    this.color, {
    this.fond = Colors.white12,
    this.trait = 8,
  });

  final Color fond;
  final double trait;

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = trait;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = fond;
    canvas.drawArc(arc, 0, math.pi * 2, false, track);
    if (fraction <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..color = color;
    // Un trait minimal reste visible pour une valeur très basse.
    final sweep = math.max(fraction, .02) * math.pi * 2;
    canvas.drawArc(arc, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color;
}
