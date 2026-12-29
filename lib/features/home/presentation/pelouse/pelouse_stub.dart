import 'package:flutter/material.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_etat.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_simple.dart';

class Pelouse extends StatelessWidget {
  const Pelouse({
    required this.etat,
    required this.zone,
    required this.hauteur,
    required this.controleur,
    this.repli,
    super.key,
  });

  final PelouseEtat etat;
  final Rect zone;

  /// La plus grande hauteur que peut prendre le bloc : le dessin la garde.
  final double hauteur;
  final PelouseControleur controleur;

  /// À la place de la version simple, quand la 3D n'est pas là.
  final Widget? repli;

  @override
  Widget build(BuildContext context) =>
      repli ?? PelouseSimple(etat: etat, zone: zone);
}
