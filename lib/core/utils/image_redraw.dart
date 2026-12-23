import 'dart:async';

import 'package:flutter/widgets.dart';

/// Redessine l'écran une fois de plus quand de nouvelles images sont arrivées.
///
/// Sur le web, une image est dessinée sans lissage la première fois qu'elle
/// apparaît, puis correctement dès le dessin suivant. Sans cela, la dernière
/// image arrivée sur un écran immobile (photo, écusson) restait en escalier
/// jusqu'au prochain geste.
void redrawAfterNewImages() {
  final binding = WidgetsBinding.instance;
  var drawn = 0;
  Timer? redraw;
  binding.addPersistentFrameCallback((_) {
    final loaded = imageCache.currentSize;
    if (loaded == drawn) return;
    drawn = loaded;
    // Pas tout de suite : un téléphone lent saute le premier de deux dessins
    // trop rapprochés, et le second redevient alors « la première fois ».
    redraw?.cancel();
    redraw = Timer(const Duration(milliseconds: 100), binding.scheduleFrame);
  });
}
