import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';

/// Contour et fond travaillés des cartes « Nuit » : un dégradé de lumière
/// qui part du coin haut-gauche, un liseré lumineux en haut, et un très
/// discret tracé de terrain (rond central et ligne médiane) dans le coin bas
/// droit. Tout est peint derrière le contenu : rien ne bouge dans la mise en
/// page.
class PfCardBorder extends ShapeBorder {
  const PfCardBorder({
    required this.radius,
    required this.borderColor,
    this.borderWidth = 1,
    this.tint = 0,
    this.stripe = false,
    this.flat = false,
  });

  /// Part de la couleur du contour diffusée dans le fond (0 = aucune).
  final double tint;

  /// Aplat : ni lumière diagonale, ni dégradé de teinte, ni tracé de terrain.
  /// Seuls le contour, le liseré gauche et le fond de la carte restent : les
  /// couleurs sont unies et les bandeaux de la carte ressortent nettement.
  final bool flat;

  /// Liseré plein sur le bord gauche, de la couleur du contour (« billet »).
  final bool stripe;

  final double radius;
  final Color borderColor;
  final double borderWidth;

  RRect _rrect(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderWidth);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_rrect(rect.deflate(borderWidth)));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_rrect(rect));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    // Nouveau design : des bulles unies, sans contour ni lumière.
    if (rect.isEmpty || NouveauDesign.actif) return;
    final rrect = _rrect(rect);
    canvas.save();
    canvas.clipRRect(rrect);

    // Lumière diagonale.
    if (!flat) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: .075),
              Colors.white.withValues(alpha: .0),
              Colors.black.withValues(alpha: .10),
            ],
            stops: const [0, .5, 1],
          ).createShader(rect),
      );
    }

    if (tint > 0 && !flat) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              borderColor.withValues(alpha: tint),
              borderColor.withValues(alpha: 0),
            ],
            stops: const [0, .8],
          ).createShader(rect),
      );
    }
    if (stripe) {
      canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.top, 5, rect.height),
        Paint()..color = borderColor,
      );
    }

    // Tracé de terrain, en bas à droite.
    if (!flat) _paintPitch(canvas, rect);

    // Liseré lumineux en haut.
    if (!flat) {
      canvas.drawLine(
        Offset(rect.left + radius, rect.top + .5),
        Offset(rect.right - radius, rect.top + .5),
        Paint()
          ..strokeWidth = 1
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: .26),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }
    canvas.restore();

    // Contour.
    if (borderWidth > 0) {
      canvas.drawRRect(
        rrect.deflate(borderWidth / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..color = borderColor,
      );
    }
  }

  void _paintPitch(Canvas canvas, Rect rect) {
    final motif = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: .055);
    final r = math.min(rect.height * .55, 74.0);
    final c = Offset(rect.right - r * .55, rect.bottom - r * .35);
    canvas.drawCircle(c, r, motif);
    canvas.drawLine(
      Offset(c.dx - r * 1.6, c.dy + r * 1.2),
      Offset(c.dx + r * 1.6, c.dy - r * 1.2),
      motif,
    );
    canvas.drawCircle(c, 2.2, motif..style = PaintingStyle.fill);
  }

  @override
  ShapeBorder scale(double t) => PfCardBorder(
        radius: radius * t,
        borderColor: borderColor,
        borderWidth: borderWidth * t,
        tint: tint,
        stripe: stripe,
        flat: flat,
      );
}
