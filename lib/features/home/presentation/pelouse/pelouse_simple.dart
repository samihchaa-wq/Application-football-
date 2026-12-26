import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_etat.dart';

/// De quoi demander à la pelouse si un joueur a été touché.
class PelouseControleur {
  bool Function(Offset position)? _touche;

  /// Vrai si le toucher était pour un joueur : son prénom s'affiche.
  bool touche(Offset position) => _touche?.call(position) ?? false;

  // ignore: use_setters_to_change_properties
  void branche(bool Function(Offset position)? touche) => _touche = touche;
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
