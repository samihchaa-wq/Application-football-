import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_etat.dart';

/// Ce qu'on peut demander à la pelouse dessinée en 3D. La pelouse simple ne
/// répond rien.
class PelouseControleur {
  bool Function(Offset position)? _touche;
  String? Function(Offset position)? _joueur;
  List<MotPeint> Function()? _date;
  void Function({required bool oui, required bool sansDate})? _fige;

  /// Vrai si le toucher était pour un joueur : son prénom s'affiche.
  bool touche(Offset position) => _touche?.call(position) ?? false;

  /// Qui est à cet endroit, sans rien afficher. Nul : personne, ou le coach.
  String? joueur(Offset position) => _joueur?.call(position);

  /// Les mots de la date peinte dans l'herbe. Vide s'il n'y en a pas.
  List<MotPeint> date() => _date?.call() ?? const [];

  /// Arrête le dessin sur une image, avec ou sans sa date, ou le relance.
  void fige({required bool oui, required bool sansDate}) =>
      _fige?.call(oui: oui, sansDate: sansDate);

  void branche({
    required bool Function(Offset position) touche,
    required String? Function(Offset position) joueur,
    required List<MotPeint> Function() date,
    required void Function({required bool oui, required bool sansDate}) fige,
  }) {
    _touche = touche;
    _joueur = joueur;
    _date = date;
    _fige = fige;
  }

  void debranche() {
    _touche = null;
    _joueur = null;
    _date = null;
    _fige = null;
  }
}

/// La même pelouse, sans joueurs ni mouvement : les lignes, et ce qui est
/// peint au milieu.
class PelouseSimple extends StatelessWidget {
  const PelouseSimple({required this.etat, required this.zone, super.key});

  final PelouseEtat etat;

  /// La place libre entre le nom des équipes et l'adresse.
  final Rect zone;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _Herbe(etat, zone),
        child: zone.isEmpty
            ? null
            : Stack(
                children: [
                  Positioned.fromRect(
                    rect: zone,
                    child: Center(
                      child: SizedBox(
                        width: _Herbe.rayon(zone) * 1.7,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            [
                              etat.haut,
                              etat.texte,
                              if (etat.chrono != null && etat.marche)
                                '${etat.chrono! ~/ 60}'.padLeft(2, '0')
                              else
                                etat.bas,
                            ].where((t) => t.isNotEmpty).join('\n'),
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: NuitTexte.grand.enFort
                                .copyWith(color: Colors.white, height: 1.3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      );
}

class _Herbe extends CustomPainter {
  const _Herbe(this.etat, this.zone);

  final PelouseEtat etat;
  final Rect zone;

  static double rayon(Rect z) => math.min(z.height * .40, z.width * .325);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFF226C37));
    final r = zone.isEmpty ? 0.0 : rayon(zone);
    if (r > 0) {
      final pas = r * .62;
      final clair = Paint()..color = const Color(0xFF2C7F41);
      final milieu = zone.center;
      for (var i = -12; i < 12; i++) {
        canvas.drawRect(
          Rect.fromLTWH(0, milieu.dy + 2 * i * pas, size.width, pas),
          clair,
        );
      }
      final trait = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      if (!etat.large) {
        canvas
          ..drawArc(
            Rect.fromCircle(center: milieu, radius: r),
            -math.pi / 2,
            2 * math.pi * (etat.trace ?? 1),
            false,
            trait,
          )
          ..drawLine(
            Offset(0, milieu.dy),
            Offset(milieu.dx - r, milieu.dy),
            trait,
          )
          ..drawLine(
            Offset(milieu.dx + r, milieu.dy),
            Offset(size.width, milieu.dy),
            trait,
          );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Herbe old) => old.zone != zone || old.etat != etat;
}
