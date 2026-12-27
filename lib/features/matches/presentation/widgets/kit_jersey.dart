import 'dart:math' as math;

import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/widgets/kit_pattern_paint.dart';
import 'package:flutter/material.dart';

/// Le tour du maillot, dans le nouveau design.
enum TourMaillot {
  /// Fiche du match : sombre et épais, avec une ombre sur le côté.
  epais,

  /// Composition : le même, posé sur un léger halo clair.
  halo,

  /// Réglages et création d'un match : fin, clair autour d'un maillot sombre.
  fin,
}

/// Pictogramme simple et lisible pour « Info maillots », le choix du match
/// et l'administration : couleurs et motif, sans simulation de textile.
/// Le portrait habillé utilise séparément KitPortrait et son rendu naturel.
class KitJersey extends StatelessWidget {
  const KitJersey({
    required this.kit,
    this.isGoalkeeper = false,
    this.tour = TourMaillot.epais,
    this.semanticLabel,
    super.key,
  });

  final ClubKit kit;
  final bool isGoalkeeper;
  final TourMaillot tour;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final nuit = NouveauDesign.actif ? tour : null;
    final cadre = nuit == TourMaillot.fin
        ? const Rect.fromLTWH(8, 16, 504, 576)
        : const Rect.fromLTWH(0, 0, 520, 600);
    return Semantics(
      label: semanticLabel ??
          (isGoalkeeper
              ? 'Maillot gardien ${kit.label}'
              : 'Maillot ${kit.label}'),
      image: true,
      child: AspectRatio(
        aspectRatio: cadre.width / cadre.height,
        child: CustomPaint(
          painter: _KitJerseyPainter(
            cadre: cadre,
            tour: nuit,
            body: isGoalkeeper ? kit.goalkeeperBody : kit.body,
            trim: isGoalkeeper ? kit.goalkeeperTrim : kit.trim,
            pattern: isGoalkeeper ? kit.goalkeeperPattern : kit.pattern,
          ),
        ),
      ),
    );
  }
}

class _KitJerseyPainter extends CustomPainter {
  _KitJerseyPainter({
    required this.cadre,
    required this.tour,
    required this.body,
    required this.trim,
    required this.pattern,
  });

  /// La partie montrée du dessin (520 sur 600, comme les anciennes
  /// illustrations).
  final Rect cadre;

  /// Vide : l'ancien design.
  final TourMaillot? tour;

  final Color body;
  final Color trim;
  final KitPattern pattern;

  static Color _shade(Color color, double amount) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  static Path _shirt() => Path()
    ..moveTo(190, 28)
    ..quadraticBezierTo(260, 70, 330, 28)
    ..lineTo(430, 60)
    ..quadraticBezierTo(490, 85, 502, 200)
    ..lineTo(418, 232)
    ..lineTo(405, 152)
    ..lineTo(405, 560)
    ..quadraticBezierTo(405, 580, 385, 580)
    ..lineTo(135, 580)
    ..quadraticBezierTo(115, 580, 115, 560)
    ..lineTo(115, 152)
    ..lineTo(102, 232)
    ..lineTo(18, 200)
    ..quadraticBezierTo(30, 85, 90, 60)
    ..close();

  static Path _cuffs() => Path()
    ..moveTo(410, 190)
    ..lineTo(496, 163)
    ..lineTo(502, 200)
    ..lineTo(418, 232)
    ..close()
    ..moveTo(110, 190)
    ..lineTo(24, 163)
    ..lineTo(18, 200)
    ..lineTo(102, 232)
    ..close();

  static Path _collar() => Path()
    ..moveTo(190, 28)
    ..quadraticBezierTo(260, 70, 330, 28)
    ..quadraticBezierTo(326, 64, 260, 74)
    ..quadraticBezierTo(194, 64, 190, 28)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / cadre.width,
      size.height / cadre.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - cadre.width * scale) / 2 - cadre.left * scale,
        (size.height - cadre.height * scale) / 2 - cadre.top * scale,
      )
      ..scale(scale);

    final shirt = _shirt();
    // Contour plus foncé que le maillot ; plus clair pour un maillot très
    // sombre, qui resterait sinon invisible sur le fond de l'application.
    final luminance = body.computeLuminance();
    final (outline, trait) = switch (tour) {
      TourMaillot.fin => (
          luminance < .12 ? const Color(0xFF98A3B0) : const Color(0x59000000),
          9.0,
        ),
      TourMaillot() => (const Color(0xFF0B1210), 16.0),
      null => (
          luminance < .03
              ? _shade(body, -.28)
              : _shade(body, luminance > .5 ? .35 : .18),
          8.0,
        ),
    };
    if (tour == TourMaillot.halo) {
      final halo = Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, .8 / scale);
      canvas
        ..drawPath(shirt, halo)
        ..drawPath(
          shirt,
          halo
            ..style = PaintingStyle.stroke
            ..strokeWidth = trait,
        );
    }

    canvas
      ..drawPath(shirt, Paint()..color = body)
      ..save()
      ..clipPath(shirt);
    paintKitPattern(
      canvas,
      const Rect.fromLTWH(115, 28, 290, 552),
      pattern,
      trim,
    );
    canvas
      ..drawPath(_cuffs(), Paint()..color = trim)
      ..drawPath(_collar(), Paint()..color = trim);
    if (tour != null && tour != TourMaillot.fin) {
      // L'ombre d'un pli, sur le côté.
      canvas.drawPath(
        Path()
          ..moveTo(300, 580)
          ..relativeQuadraticBezierTo(46, -120, 40, -300)
          ..relativeQuadraticBezierTo(40, 120, 28, 300)
          ..close(),
        Paint()..color = const Color(0x210B0F14),
      );
    }
    canvas
      ..restore()
      ..drawPath(
        shirt,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = trait
          ..strokeJoin = StrokeJoin.round
          ..color = outline,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_KitJerseyPainter oldDelegate) =>
      oldDelegate.tour != tour ||
      oldDelegate.body != body ||
      oldDelegate.trim != trim ||
      oldDelegate.pattern != pattern;
}
