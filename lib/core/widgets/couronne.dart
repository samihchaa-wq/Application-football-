import 'package:flutter/material.dart';

/// La couronne de l'Homme du match.
class Couronne extends StatelessWidget {
  const Couronne({required this.hauteur, super.key});

  final double hauteur;

  /// Largeur sur hauteur de l'image.
  static const rapport = 1501 / 980;

  /// Sa place sur une photo de joueur de ce côté, coin en haut à gauche à
  /// zéro : entière dans le carré, tout en haut. Le cadrage la montre au même
  /// endroit, pour que le joueur glisse sa tête dessous.
  static Rect surPhoto(double cote) {
    final large = cote * .42;
    final haut = large / rapport;
    return Rect.fromLTWH((cote - large) / 2, cote * .01, large, haut);
  }

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/couronne.webp',
        height: hauteur,
        width: hauteur * rapport,
        excludeFromSemantics: true,
      );
}
