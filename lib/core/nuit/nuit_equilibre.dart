import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Un texte dont les lignes ont à peu près la même longueur, sans mot seul à
/// la fin : la largeur la plus petite qui garde le même nombre de lignes.
class NuitEquilibre extends SingleChildRenderObjectWidget {
  const NuitEquilibre({required Text super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenduEquilibre();
}

class _RenduEquilibre extends RenderProxyBox {
  BoxConstraints _serre(BoxConstraints c) {
    final enfant = child!;
    if (!c.hasBoundedWidth) return c;
    final large = enfant.getMaxIntrinsicWidth(double.infinity);
    if (large <= c.maxWidth) return c;
    final hauteur = enfant.getMaxIntrinsicHeight(c.maxWidth);
    // Jamais plus étroit que le mot le plus long, sinon il serait coupé.
    var bas = enfant.getMinIntrinsicWidth(double.infinity);
    var haut = c.maxWidth;
    if (bas >= haut) return c;
    while (haut - bas > 1) {
      final milieu = (bas + haut) / 2;
      if (enfant.getMaxIntrinsicHeight(milieu) > hauteur) {
        bas = milieu;
      } else {
        haut = milieu;
      }
    }
    return BoxConstraints(maxWidth: haut, maxHeight: c.maxHeight);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_serre(constraints)));

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline base) =>
      child!.getDryBaseline(_serre(constraints), base);

  @override
  void performLayout() {
    child!.layout(_serre(constraints), parentUsesSize: true);
    size = constraints.constrain(child!.size);
  }
}
