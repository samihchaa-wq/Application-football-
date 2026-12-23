import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

// Sur le web, une image réduite n'est lissée qu'à partir de son deuxième
// dessin : la première fois, elle sort avec des bords en escalier.

var _otherImages = 0;

/// À appeler quand une image chargée sans passer par le cache de Flutter est
/// prête : [redrawAfterNewImages] ne la verrait pas arriver.
void countNewImage() => _otherImages++;

/// Redessine l'écran une fois de plus quand de nouvelles images sont arrivées.
///
/// Sans cela, la dernière image arrivée sur un écran immobile (photo, écusson)
/// restait en escalier jusqu'au prochain geste.
void redrawAfterNewImages() {
  final binding = WidgetsBinding.instance;
  var drawn = 0;
  Timer? redraw;
  binding.addPersistentFrameCallback((_) {
    final loaded = imageCache.currentSize + _otherImages;
    if (loaded == drawn) return;
    drawn = loaded;
    // Pas tout de suite : tant qu'un dessin est en cours, le moteur web ne
    // garde que le dernier demandé. Les deux nôtres n'en feraient plus qu'un.
    redraw?.cancel();
    redraw = Timer(const Duration(milliseconds: 100), binding.scheduleFrame);
  });
}

/// Dessine [image] réduite dans une image à enregistrer.
///
/// Deux fois, la seconde remplaçant la première, pour qu'elle soit lissée. Le
/// calque protège ce qui est déjà peint dessous (la couleur d'un badge).
void drawReduced(
  ui.Canvas canvas,
  ui.Image image,
  ui.Rect source,
  ui.Rect target,
) {
  // « medium » et pas « high », réservé aux agrandissements.
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
  canvas
    ..saveLayer(null, ui.Paint())
    ..drawImageRect(image, source, target, paint)
    ..drawImageRect(
      image,
      source,
      target,
      paint..blendMode = ui.BlendMode.src,
    )
    ..restore();
}
