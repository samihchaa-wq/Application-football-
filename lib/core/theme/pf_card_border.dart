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
    return;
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
