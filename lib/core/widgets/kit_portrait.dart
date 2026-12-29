import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/utils/image_redraw.dart';
import 'package:petit_filet/core/widgets/kit_pattern_paint.dart';
import 'package:petit_filet/core/widgets/kit_portrait_silhouette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Habille le portrait sans retoucher ni stocker une nouvelle photo. Le visage
/// reste celui de l'image source. Le même repère carré est utilisé au recadrage,
/// sur le terrain et dans la présentation animée.
class KitPortrait extends StatelessWidget {
  const KitPortrait({
    super.key,
    required this.kit,
    required this.child,
    this.isGoalkeeper = false,
  });

  final ClubKit kit;
  final bool isGoalkeeper;
  final Widget child;

  /// Le maillot validé : une carte de lumière (plis, mailles, coutures) et
  /// un masque du col. Les couleurs du club sont appliquées par-dessus, donc
  /// la forme et le tissu restent identiques quelle que soit la tenue.
  /// Décodées une seule fois pour tous les portraits. Un échec (réseau coupé)
  /// n'est pas gardé : le prochain portrait affiché réessaie.
  static Future<_PortraitJerseyImages?>? _images;

  static Future<_PortraitJerseyImages?> _jerseyImages() =>
      _images ??= _loadImages().then((images) {
        if (images == null) {
          _images = null;
        } else {
          countNewImage();
        }
        return images;
      });

  static Future<ui.Image> _decode(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  static Future<_PortraitJerseyImages?> _loadImages() async {
    try {
      return _PortraitJerseyImages(
        luma: await _decode('assets/composition/portrait_jersey_luma.webp'),
        collar: await _decode('assets/composition/portrait_jersey_collar.webp'),
      );
    } catch (_) {
      // Degradation gracieuse en mode hors ligne / moteur Flutter réduit.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          ClipPath(clipper: const _HeadClipper(), child: child),
          Positioned.fill(
            child: IgnorePointer(
              child: Semantics(
                label: '${isGoalkeeper ? 'Gardien' : 'Joueur'} — ${kit.label}',
                image: true,
                child: FutureBuilder<_PortraitJerseyImages?>(
                  future: _jerseyImages(),
                  builder: (context, snapshot) => CustomPaint(
                    key: ValueKey(
                      'portrait-jersey-${isGoalkeeper ? 'goalkeeper' : 'field'}',
                    ),
                    painter: PortraitJerseyPainter(
                      body: isGoalkeeper ? kit.goalkeeperBody : kit.body,
                      trim: isGoalkeeper ? kit.goalkeeperTrim : kit.trim,
                      pattern:
                          isGoalkeeper ? kit.goalkeeperPattern : kit.pattern,
                      luma: snapshot.data?.luma,
                      collar: snapshot.data?.collar,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}

class _PortraitJerseyImages {
  const _PortraitJerseyImages({required this.luma, required this.collar});

  final ui.Image luma;
  final ui.Image collar;
}

/// Patron partagé par la découpe photo et le maillot. Le haut du maillot
/// (épaules, col) est relevé sur le modèle validé ; la photo est découpée
/// exactement sur ce tracé pour éviter les décalages et les vêtements
/// d'origine apparents.
abstract final class _PortraitGeometry {
  /// Le maillot occupe le bas du carré : l'image fournie couvre de 60 % à
  /// 100 % de la hauteur.
  static const jerseyTop = .60;

  /// Marge cachée sous le col : la photo passe juste sous son bord.
  static const _neckOverlap = .004;

  static Offset _point(int index) => Offset(
        portraitSilhouette[index * 2],
        portraitSilhouette[index * 2 + 1],
      );

  /// Ouverture du col : la photo reste visible jusqu'au bord intérieur du col
  /// (le maillot, peint au-dessus, couvre les derniers pixels).
  static Path headClip(Size size) {
    final w = size.width;
    final h = size.height;
    final right = _point(portraitNeckEnd);
    final left = _point(portraitNeckStart);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * .485)
      ..cubicTo(w * .925, h * .520, w * .845, h * .570, w * .777, h * .625)
      ..cubicTo(
          w * .738, h * .640, w * .700, h * .632, w * right.dx, h * right.dy);
    for (var i = portraitNeckEnd; i >= portraitNeckStart; i--) {
      final p = _point(i);
      path.lineTo(w * p.dx, h * (p.dy + _neckOverlap));
    }
    path
      ..lineTo(w * left.dx, h * left.dy)
      ..cubicTo(w * .300, h * .632, w * .262, h * .640, w * .223, h * .625)
      ..cubicTo(w * .155, h * .570, w * .075, h * .520, 0, h * .485)
      ..close();
    return path;
  }

  /// Silhouette complète du maillot en fraction du carré : sert quand les
  /// images ne sont pas encore chargées.
  static Path shirt() {
    final path = Path()..moveTo(0, 1.03);
    final first = _point(0);
    path.lineTo(0, first.dy);
    for (var i = 0; i < portraitSilhouette.length ~/ 2; i++) {
      final p = _point(i);
      path.lineTo(p.dx, p.dy);
    }
    final last = _point(portraitSilhouette.length ~/ 2 - 1);
    path
      ..lineTo(1, last.dy)
      ..lineTo(1, 1.03)
      ..close();
    return path;
  }

  /// Ouverture du col, de pointe à pointe.
  static Path innerCollar() {
    final path = Path();
    for (var i = portraitNeckStart; i <= portraitNeckEnd; i++) {
      final p = _point(i);
      if (i == portraitNeckStart) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path;
  }
}

class _HeadClipper extends CustomClipper<Path> {
  const _HeadClipper();

  @override
  Path getClip(Size size) => _PortraitGeometry.headClip(size);

  @override
  bool shouldReclip(_HeadClipper oldClipper) => false;
}

/// Maillot du portrait. La forme, les plis, les mailles et le col viennent du
/// modèle validé ; les couleurs et le motif sont ceux de la tenue du club.
/// Le visage est toujours la photographie réelle, sans transformation de ses
/// pixels.
class PortraitJerseyPainter extends CustomPainter {
  const PortraitJerseyPainter({
    required this.body,
    required this.trim,
    required this.pattern,
    this.luma,
    this.collar,
  });

  final Color body;
  final Color trim;
  final KitPattern pattern;

  /// Carte de lumière du maillot (gris), son canal alpha est la silhouette.
  final ui.Image? luma;

  /// Masque (alpha) de la bande du col.
  final ui.Image? collar;

  /// La carte de lumière ne sait qu'assombrir : la teinte de départ est
  /// éclaircie d'autant, pour que les zones moyennes (230 sur 255)
  /// retrouvent la couleur de la tenue. Jamais plus que ce que permet sa
  /// composante la plus vive : au-delà, un jaune d'or virait au citron.
  static const _lift = 255 / 230;

  static Color _lifted(Color c) {
    final vif = math.max(c.r, math.max(c.g, c.b));
    final gain = vif * _lift > 1 ? 1 / vif : _lift;
    return Color.from(
      alpha: 1,
      red: c.r * gain,
      green: c.g * gain,
      blue: c.b * gain,
    );
  }

  static Rect _source(ui.Image image) =>
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width, size.height);
    const area = Rect.fromLTWH(
      0,
      _PortraitGeometry.jerseyTop,
      1,
      1 - _PortraitGeometry.jerseyTop,
    );
    final luma = this.luma;
    final collar = this.collar;
    if (luma != null && collar != null) {
      // Bords francs sur les côtés : lissés, l'aplat et la découpe ne
      // couvraient qu'une partie de la colonne du bord, qui gardait alors un
      // reste de couleur — un trait vertical de chaque côté du portrait.
      canvas.clipRect(area, doAntiAlias: false);
      canvas.saveLayer(area, Paint());
      // L'aplat démarre un peu sous le haut de la zone, là où le modèle est
      // encore transparent (ses premiers 3,3 % le sont). Peint depuis le bord
      // exact, il laissait une ligne d'un pixel sur toute la largeur : ce
      // bord tombe souvent entre deux pixels, et la découpe finale n'efface
      // alors qu'une partie de cette rangée.
      canvas.drawRect(
        Rect.fromLTRB(0, _PortraitGeometry.jerseyTop + .02, 1, 1),
        Paint()
          ..color = _lifted(body)
          ..isAntiAlias = false,
      );
      paintKitPattern(
        canvas,
        const Rect.fromLTWH(0, .64, 1, .38),
        pattern,
        _lifted(trim),
      );
      // Col : la couleur secondaire de la tenue, à la place du corps.
      canvas.drawImageRect(
        collar,
        _source(collar),
        area,
        Paint()
          ..colorFilter = ColorFilter.mode(_lifted(trim), BlendMode.srcIn)
          ..filterQuality = FilterQuality.medium,
      );
      // Lumière, plis et mailles du modèle, puis découpe à sa silhouette.
      canvas.drawImageRect(
        luma,
        _source(luma),
        area,
        Paint()
          ..blendMode = BlendMode.multiply
          ..filterQuality = FilterQuality.medium,
      );
      canvas.drawImageRect(
        luma,
        _source(luma),
        area,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..isAntiAlias = false
          ..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
    } else {
      // Images pas encore chargées (ou indisponibles) : même silhouette,
      // en aplat, pour ne jamais laisser la tenue d'origine visible.
      final shirt = _PortraitGeometry.shirt();
      canvas.save();
      canvas.clipPath(shirt);
      canvas.drawPath(shirt, Paint()..color = body);
      paintKitPattern(
        canvas,
        const Rect.fromLTWH(0, .64, 1, .38),
        pattern,
        trim,
      );
      canvas.restore();
      canvas.drawPath(
        _PortraitGeometry.innerCollar().shift(const Offset(0, .015)),
        Paint()
          ..color = trim
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = .03,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PortraitJerseyPainter oldDelegate) =>
      oldDelegate.body != body ||
      oldDelegate.trim != trim ||
      oldDelegate.pattern != pattern ||
      oldDelegate.luma != luma ||
      oldDelegate.collar != collar;
}
