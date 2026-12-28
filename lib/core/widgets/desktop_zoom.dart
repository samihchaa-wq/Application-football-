import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/theme/app_theme.dart';

/// L'échelle de toute l'appli.
///
/// Nouveau design : l'appli s'affiche à sa vraie taille et se range selon la
/// place (`NuitPlace`). Seule une très grande fenêtre l'agrandit un peu, comme
/// un zoom du navigateur, pour que tout reste lisible de loin.
///
/// Ancien design : exactement la mise en page du téléphone, agrandie.
class DesktopZoom extends StatelessWidget {
  const DesktopZoom({required this.builder, super.key});

  /// Construit l'appli. Le contexte fourni connaît la taille agrandie : lire
  /// celle de la fenêtre avec le contexte du dessus donnait aux écrans une
  /// largeur qu'ils n'ont pas (grille de badges à deux colonnes sur
  /// ordinateur, colonnes de stats trop larges sur tablette).
  final WidgetBuilder builder;

  /// Hauteur « téléphone » de référence, en pixels logiques.
  static const double referenceHeight = 640;
  static const double maxLogicalWidth = 800;
  static const double minWindowWidth = 700;

  /// Échelle à appliquer pour une fenêtre [width] × [height] (1 : inchangé).
  static double scaleFor(double width, double height) {
    if (width < minWindowWidth) return 1;
    if (NouveauDesign.actif) {
      return math.min(height / 900, width / 1600).clamp(1.0, 3.0);
    }
    return math.min(height / referenceHeight, width / 400).clamp(1.0, 3.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final s = scaleFor(w, h);
        final child = Builder(builder: builder);
        if (s <= 1.001) return child;
        final vw =
            NouveauDesign.actif ? w / s : math.min(w / s, maxLogicalWidth);
        final vh = h / s;
        return ColoredBox(
          color: AppTheme.background,
          child: Center(
            child: SizedBox(
              width: vw * s,
              height: h,
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: vw,
                  height: vh,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: Size(vw, vh),
                      // Les images se préparent à la taille vue à l'écran :
                      // sans cela, un badge était décodé trop petit puis
                      // agrandi, donc flou.
                      devicePixelRatio:
                          MediaQuery.devicePixelRatioOf(context) * s,
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
