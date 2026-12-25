import 'dart:typed_data';
import 'dart:ui';

/// Ce que le stade doit savoir pour se préparer.
class StadeReglages {
  const StadeReglages({
    required this.taille,
    required this.une,
    required this.deux,
    required this.tuile,
    required this.ecusson,
  });

  final Size taille;

  /// Les deux couleurs du maillot du match.
  final Color une, deux;

  /// La largeur, en mètres, d'un carreau du grain d'herbe.
  final double tuile;

  /// L'écusson du club, en 400 × 480, sans transparence prémultipliée.
  final Uint8List ecusson;

  static const ecussonLarge = 400, ecussonHaut = 480;
}

/// Où est la caméra.
typedef StadeCamera = ({
  double x,
  double y,
  double th,
  double p,
  double s,
  double cx,
  double cy,
});

/// Ce qui se passe dans le stade à un instant donné : les noms sont ceux que
/// lit `assets/composition/stade.js`.
typedef StadeEtat = ({
  Map<String, double> nombres,
  List<double> lampes,
  List<double> ronds,
  List<double> faisceaux,
});
