// Ce qui est vraiment dessiné à l'écran : chaque texte, icône, fond et trait,
// avec sa place, sa taille et sa couleur. Sert à comparer un écran à sa
// maquette sans se fier à l'œil.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';

String releve(Finder racine) {
  final textes = <Map<String, Object?>>[];
  final icones = <Map<String, Object?>>[];
  final fonds = <Map<String, Object?>>[];
  final traits = <Map<String, Object?>>[];

  double n(double v) => (v * 10).round() / 10;
  List<Object> couleur(Color c, double opacite) => [
        (c.r * 255).round(),
        (c.g * 255).round(),
        (c.b * 255).round(),
        (c.a * opacite * 100).round() / 100,
      ];

  /// L'opacité de tout ce qui l'entoure ; null : rien n'est visible.
  double? voit(RenderBox b, Rect place) {
    var r = place;
    var opacite = 1.0;
    RenderObject enfant = b;
    for (var p = b.parent; p != null; enfant = p, p = p.parent) {
      if (!p.paintsChild(enfant)) return null;
      if (p is RenderOpacity) opacite *= p.opacity;
      if (p is RenderAnimatedOpacity) opacite *= p.opacity.value;
      final clip = p.describeApproximatePaintClip(enfant);
      if (clip != null) {
        r = r
            .intersect(MatrixUtils.transformRect(p.getTransformTo(null), clip));
        if (r.width <= .5 || r.height <= .5) return null;
      }
    }
    return opacite < .02 ? null : opacite;
  }

  void boite(RenderBox b, BoxDecoration d, Rect place, double opacite) {
    final bord = d.border;
    if (d.shape == BoxShape.rectangle && bord is Border) {
      for (final (cote, r) in [
        (bord.top, Rect.fromLTWH(place.left, place.top, place.width, 1)),
        (
          bord.bottom,
          Rect.fromLTWH(place.left, place.bottom - 1, place.width, 1)
        ),
      ]) {
        if (cote.style == BorderStyle.none || cote.width == 0) continue;
        if (bord.left.style != BorderStyle.none) continue;
        traits.add({
          'x': n(r.left),
          'y': n(r.top),
          'l': n(r.width),
          'h': cote.width,
          'c': couleur(cote.color, opacite),
        });
      }
    }
    final c = d.color;
    if (c == null || c.a * opacite < .02) return;
    final rayon = d.borderRadius;
    fonds.add({
      'x': n(place.left),
      'y': n(place.top),
      'l': n(place.width),
      'h': n(place.height),
      'c': couleur(c, opacite),
      'r': d.shape == BoxShape.circle
          ? n(place.shortestSide / 2)
          : rayon is BorderRadius
              ? rayon.topLeft.x
              : 0,
    });
  }

  void paragraphe(RenderParagraph p, double opacite) {
    final peintre = TextPainter(
      text: p.text,
      textAlign: p.textAlign,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      maxLines: p.maxLines,
      ellipsis: p.overflow == TextOverflow.ellipsis ? '…' : null,
      strutStyle: p.strutStyle,
      textWidthBasis: p.textWidthBasis,
      textHeightBehavior: p.textHeightBehavior,
    );
    // Les morceaux qui ne sont pas du texte gardent leur place.
    final places = <PlaceholderDimensions>[];
    p.visitChildren((c) => places.add(PlaceholderDimensions(
          size: (c as RenderBox).size,
          alignment: _alignement(c),
        )));
    if (places.isNotEmpty) peintre.setPlaceholderDimensions(places);
    peintre.layout(minWidth: p.size.width, maxWidth: p.size.width);
    final lignes = peintre.computeLineMetrics();
    var debut = 0;
    void feuille(InlineSpan s, TextStyle? herite) {
      final style = herite?.merge(s.style) ?? s.style;
      if (s is PlaceholderSpan) debut += 1;
      if (s is! TextSpan) return;
      final texte = s.text;
      if (texte != null && texte.isNotEmpty) {
        final fin = debut + texte.length;
        final boites = peintre.getBoxesForSelection(
          TextSelection(baseOffset: debut, extentOffset: fin),
        );
        debut = fin;
        final pleines = [
          for (final b in boites)
            if (b.right - b.left > .2) b.toRect(),
        ];
        if (pleines.isNotEmpty && texte.trim().isNotEmpty) {
          LineMetrics ligneDe(Rect r) => lignes.firstWhere(
                (l) =>
                    r.center.dy >= l.baseline - l.ascent - .5 &&
                    r.center.dy <= l.baseline + l.descent + .5,
                orElse: () => lignes.first,
              );
          Offset ecran(double x, double y) => p.localToGlobal(Offset(x, y));
          final premiere =
              ecran(pleines.first.left, ligneDe(pleines.first).baseline);
          final derniere =
              ecran(pleines.last.right, ligneDe(pleines.last).baseline);
          final gauche =
              pleines.map((r) => r.left).reduce((a, b) => a < b ? a : b);
          final droite =
              pleines.map((r) => r.right).reduce((a, b) => a > b ? a : b);
          final taille = p.textScaler.scale(style?.fontSize ?? 14);
          final fonte = style?.fontFamily ?? '';
          final m = {
            't': texte,
            'x': n(ecran(gauche, 0).dx),
            'd': n(ecran(droite, 0).dx),
            'y': n(premiere.dy),
            'y2': n(derniere.dy),
            'n': pleines.map((r) => ligneDe(r).lineNumber).toSet().length,
            'fs': n(taille),
            'fw': (style?.fontWeight ?? FontWeight.normal).value,
            'c': couleur(style?.color ?? const Color(0xFFFFFFFF), opacite),
          };
          if (fonte.contains('Icones') || fonte.contains('MaterialIcons')) {
            final r = p.localToGlobal(Offset.zero) & p.size;
            icones.add({
              'code': texte.runes.first,
              'x': n(r.center.dx),
              'y': n(r.center.dy),
              't': n(taille),
              'c': m['c'],
            });
          } else {
            textes.add(m);
          }
        } else {
          debut = fin;
        }
      }
      for (final e in s.children ?? const <InlineSpan>[]) {
        feuille(e, style);
      }
    }

    feuille(p.text, null);
    peintre.dispose();
  }

  void visite(Element e) {
    final o = e.renderObject;
    final barre = e.widget;
    // Les badges ne sont pas redessinés : la maquette en montre une photo.
    if (barre is BadgeEmblem) return;
    if (barre is NuitReponse && o is RenderBox && o.hasSize) {
      final place = MatrixUtils.transformRect(
        o.getTransformTo(null),
        Offset.zero & o.size,
      );
      final opacite = voit(o, place);
      if (opacite != null) {
        boite(
          o,
          BoxDecoration(
            color: barre.choisi ? barre.couleur : NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          place,
          opacite,
        );
      }
    }
    // Le fond d'un champ : son dessin est privé à Flutter.
    if ('${barre.runtimeType}' == '_BorderContainer' &&
        o is RenderBox &&
        o.hasSize) {
      final place = MatrixUtils.transformRect(
        o.getTransformTo(null),
        Offset.zero & o.size,
      );
      final opacite = voit(o, place);
      final champ = barre as dynamic;
      final tour = champ.border;
      if (opacite != null) {
        boite(
          o,
          BoxDecoration(
            color: champ.fillColor as Color?,
            borderRadius: tour is OutlineInputBorder ? tour.borderRadius : null,
          ),
          place,
          opacite,
        );
      }
    }
    if (barre is Ink && o is RenderBox && o.hasSize) {
      final place = MatrixUtils.transformRect(
        o.getTransformTo(null),
        Offset.zero & o.size,
      );
      final opacite = voit(o, place);
      if (opacite != null && barre.decoration is BoxDecoration) {
        boite(o, barre.decoration! as BoxDecoration, place, opacite);
      }
    }
    if (barre is LinearProgressIndicator && o is RenderBox && o.hasSize) {
      final place = MatrixUtils.transformRect(
        o.getTransformTo(null),
        Offset.zero & o.size,
      );
      final opacite = voit(o, place);
      if (opacite != null) {
        void morceau(Color? c, double part) => boite(
              o,
              BoxDecoration(color: c, borderRadius: barre.borderRadius),
              place.topLeft & Size(place.width * part, place.height),
              opacite,
            );
        morceau(barre.backgroundColor, 1);
        morceau(barre.color, barre.value ?? 0);
      }
    }
    if (e is RenderObjectElement && o is RenderBox && o.hasSize) {
      final place = MatrixUtils.transformRect(
        o.getTransformTo(null),
        Offset.zero & o.size,
      );
      final w = e.widget;
      final dessine = o is RenderParagraph ||
          o is RenderEditable ||
          w is ColoredBox ||
          w is DecoratedBox ||
          w is PhysicalModel ||
          w is PhysicalShape;
      if (dessine && place.width > .5 && place.height > .5) {
        final opacite = voit(o, place);
        if (opacite != null) {
          if (o is RenderParagraph) paragraphe(o, opacite);
          if (o is RenderEditable && o.plainText.trim().isNotEmpty) {
            final h = o.localToGlobal(Offset.zero);
            final style = o.text?.style;
            textes.add({
              't': o.plainText,
              'x': n(h.dx),
              'd': n(h.dx + o.size.width),
              'y': n(h.dy + o.preferredLineHeight * .75),
              'y2': n(h.dy + o.size.height - o.preferredLineHeight * .25),
              'n': (o.size.height / o.preferredLineHeight).round(),
              'fs': n(style?.fontSize ?? 0),
              'fw': (style?.fontWeight ?? FontWeight.normal).value,
              'c': couleur(style?.color ?? const Color(0xFFFFFFFF), opacite),
            });
          }
          if (w is ColoredBox) {
            boite(o, BoxDecoration(color: w.color), place, opacite);
          }
          if (w is DecoratedBox && w.decoration is BoxDecoration) {
            boite(o, w.decoration as BoxDecoration, place, opacite);
          }
          if (w is PhysicalModel) {
            boite(
                o,
                BoxDecoration(color: w.color, borderRadius: w.borderRadius),
                place,
                opacite);
          }
          if (w is PhysicalShape) {
            boite(o, BoxDecoration(color: w.color), place, opacite);
          }
        }
      }
    }
    e.debugVisitOnstageChildren(visite);
  }

  racine.evaluate().first.debugVisitOnstageChildren(visite);
  return jsonEncode({
    'textes': textes,
    'icones': icones,
    'fonds': fonds,
    'traits': traits,
  });
}

PlaceholderAlignment _alignement(RenderObject c) =>
    (c.parentData as TextParentData?)?.span?.alignment ??
    PlaceholderAlignment.bottom;
