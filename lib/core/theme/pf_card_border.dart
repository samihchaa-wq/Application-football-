import 'package:flutter/material.dart';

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
    // Des bulles unies, sans contour ni lumière.
    return;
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
