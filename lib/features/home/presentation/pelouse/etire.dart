import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Une colonne dont un seul élément prend la place qui reste. À la différence
/// d'un `Expanded`, elle marche dans une page qui défile : si tout ne tient
/// pas, elle est simplement plus haute.
class Etire extends MultiChildRenderObjectWidget {
  const Etire({
    required this.etire,
    required super.children,
    this.hauteurMin = 0,
    this.minEtire = 0,
    this.surZone,
    super.key,
  });

  /// Lequel des enfants s'étire.
  final int etire;
  final double hauteurMin;
  final double minEtire;

  /// Où est l'élément qui s'étire, et la taille de l'ensemble.
  final void Function(Rect zone, Size bloc)? surZone;

  @override
  RenderEtire createRenderObject(BuildContext context) =>
      RenderEtire(etire, hauteurMin, minEtire, surZone);

  @override
  void updateRenderObject(BuildContext context, RenderEtire renderObject) {
    renderObject
      ..etire = etire
      ..hauteurMin = hauteurMin
      ..minEtire = minEtire
      ..surZone = surZone;
  }
}

class _Donnees extends ContainerBoxParentData<RenderBox> {}

class RenderEtire extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Donnees>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Donnees> {
  RenderEtire(this._etire, this._hauteurMin, this._minEtire, this.surZone);

  int _etire;
  set etire(int v) {
    if (v == _etire) return;
    _etire = v;
    markNeedsLayout();
  }

  double _hauteurMin;
  set hauteurMin(double v) {
    if (v == _hauteurMin) return;
    _hauteurMin = v;
    markNeedsLayout();
  }

  double _minEtire;
  set minEtire(double v) {
    if (v == _minEtire) return;
    _minEtire = v;
    markNeedsLayout();
  }

  void Function(Rect zone, Size bloc)? surZone;
  (Rect, Size)? _dit;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Donnees) child.parentData = _Donnees();
  }

  @override
  void performLayout() {
    final large = constraints.maxWidth;
    final libre = BoxConstraints.tightFor(width: large);
    var pris = 0.0;
    var i = 0;
    RenderBox? grand;
    for (var e = firstChild; e != null; e = childAfter(e)) {
      if (i++ == _etire) {
        grand = e;
      } else {
        e.layout(libre, parentUsesSize: true);
        pris += e.size.height;
      }
    }
    final voulu = math.max(constraints.minHeight, _hauteurMin);
    grand?.layout(
      BoxConstraints(
        minWidth: large,
        maxWidth: large,
        minHeight: math.max(_minEtire, voulu - pris),
        maxHeight:
            _minEtire > 0 ? math.max(_minEtire, voulu - pris) : double.infinity,
      ),
      parentUsesSize: true,
    );
    var y = 0.0;
    for (var e = firstChild; e != null; e = childAfter(e)) {
      (e.parentData! as _Donnees).offset = Offset(0, y);
      y += e.size.height;
    }
    size = constraints.constrain(Size(large, y));
    if (surZone != null && grand != null) {
      final dit = ((grand.parentData! as _Donnees).offset & grand.size, size);
      if (dit != _dit) {
        _dit = dit;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => surZone?.call(dit.$1, dit.$2),
        );
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
