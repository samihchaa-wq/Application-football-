import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/deferred_code.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/core/widgets/couronne.dart';
import 'package:petit_filet/core/widgets/transparent_background_check.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/widgets/kit_portrait.dart';
import 'package:petit_filet/core/utils/image_redraw.dart';
import 'package:petit_filet/core/widgets/portrait_alignment_guide.dart';
import 'package:petit_filet/core/storage/avatar_image.dart';
import 'package:petit_filet/core/storage/avatar_image_codec.dart'
    deferred as avatar_codec;
import 'package:flutter/material.dart';

/// Une photo cadrée, prête à envoyer. [mode] dit si elle a un fond.
typedef CroppedPhoto = ({Uint8List bytes, PlayerPhotoMode mode});

/// Ouvre l'éditeur utilisé pour les photos de joueur : déplacement libre,
/// pinch-to-zoom / dézoom et export JPEG, ou PNG si la photo a des zones
/// transparentes.
///
/// Une image sans fond reste sans fond ; une image avec fond s'affiche dans un
/// rond. L'appli le reconnaît toute seule.
///
/// L'export est calculé directement depuis l'image source et la matrice de
/// transformation. On ne capture pas le widget à l'écran : cela évite les
/// échecs de RenderRepaintBoundary sur Flutter Web / iOS PWA et garantit un
/// rendu identique à l'aperçu.
Future<CroppedPhoto?> cropProfilePhoto(
  BuildContext context,
  Uint8List bytes, {
  bool isGoalkeeper = false,
}) =>
    nuitFeuilleLibre(
      context,
      contenu: (_) => _PhotoCropDialog(
        bytes: bytes,
        isGoalkeeper: isGoalkeeper,
      ),
      glisse: false,
    );

class _PhotoCropDialog extends StatefulWidget {
  const _PhotoCropDialog({required this.bytes, required this.isGoalkeeper});

  final Uint8List bytes;
  final bool isGoalkeeper;

  @override
  State<_PhotoCropDialog> createState() => _PhotoCropDialogState();
}

class _PhotoCropDialogState extends State<_PhotoCropDialog> {
  static const double _cropSize = 300;

  /// Le rendu est calculé à la taille de stockage, pas à un multiple arbitraire
  /// de l'aperçu : c'est ce qui décide du poids réel de la photo à télécharger.
  static const double _exportScale = avatarStorageSide / _cropSize;

  static final _couronne = Couronne.surPhoto(_cropSize);

  final _transformationController = TransformationController();
  double _childWidth = _cropSize;
  double _childHeight = _cropSize;
  bool _ready = false;
  bool _busy = false;
  String? _imageError;

  /// Reconnu à la lecture de l'image.
  PlayerPhotoMode _mode = PlayerPhotoMode.other;

  @override
  void initState() {
    super.initState();
    _prepare().catchError((Object error) {
      if (mounted) {
        setState(() => _imageError = 'Impossible de lire cette image.');
      }
    });
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    final codec = await ui.instantiateImageCodec(widget.bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final sansFond = pixels != null &&
        hasTransparentBackground(
          pixels.buffer.asUint8List(
            pixels.offsetInBytes,
            pixels.lengthInBytes,
          ),
          image.width,
          image.height,
        );
    final coverScale = math.max(
      _cropSize / image.width,
      _cropSize / image.height,
    );
    final childWidth = image.width * coverScale;
    final childHeight = image.height * coverScale;
    image.dispose();
    codec.dispose();
    if (!mounted) return;

    setState(() {
      _childWidth = childWidth;
      _childHeight = childHeight;
      _mode = sansFond ? PlayerPhotoMode.player : PlayerPhotoMode.other;
      _transformationController.value = Matrix4.identity()
        ..translateByDouble(
          -(childWidth - _cropSize) / 2,
          -(childHeight - _cropSize) / 2,
          0,
          1,
        );
      _ready = true;
    });
  }

  Future<Uint8List> _renderCrop() async {
    final codec = await ui.instantiateImageCodec(widget.bytes);
    final frame = await codec.getNextFrame();
    final source = frame.image;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.scale(_exportScale, _exportScale);
    canvas.clipRect(ui.Rect.fromLTWH(0, 0, _cropSize, _cropSize));
    // Pas de fond peint : une photo détourée garde sa transparence, comme une
    // zone laissée découverte par le cadrage (voir encodeAvatar).
    canvas.transform(_transformationController.value.storage);
    drawReduced(
      canvas,
      source,
      ui.Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, _childWidth, _childHeight),
    );

    final picture = recorder.endRecording();
    const side = avatarStorageSide;
    final output = await picture.toImage(side, side);
    // dart:ui ne sait encoder que du PNG, sans perte : les avatars pesaient
    // 171 à 250 ko pièce, soit ~2,5 Mo pour une composition de onze joueurs.
    // On récupère donc les pixels bruts et on les encode en JPEG, sauf photo
    // transparente (voir encodeAvatar).
    final data = await output.toByteData(format: ui.ImageByteFormat.rawRgba);

    output.dispose();
    source.dispose();
    codec.dispose();

    if (data == null) {
      throw StateError('Impossible de générer la photo recadrée.');
    }

    // Encodeur chargé à la demande (voir avatar_image_codec.dart).
    await loadDeferredCode(avatar_codec.loadLibrary);
    return avatar_codec.encodeAvatarFromRawRgba(data, side, side);
  }

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final jpeg = await _renderCrop();
      if (!mounted) return;
      closeWindow(context, (bytes: jpeg, mode: _mode));
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible de préparer cette image. Réessaie.'),
        ),
      );
    }
  }

  /// Le club dessine son maillot sur les photos sans fond.
  bool get _habille => _mode == PlayerPhotoMode.player && KitPhotos.drawnKit;

  /// L'image, le damier là où elle est transparente, et le maillot dessiné si
  /// le club l'a choisi. Il n'est pas enregistré dans la photo.
  Widget _photoFrame() {
    final photo = !_ready
        ? const ColoredBox(color: Color(0x1FFFFFFF))
        : InteractiveViewer(
            transformationController: _transformationController,
            constrained: false,
            boundaryMargin: const EdgeInsets.all(_cropSize * 4),
            minScale: 0.05,
            maxScale: 8,
            panEnabled: true,
            scaleEnabled: true,
            child: Image.memory(
              widget.bytes,
              width: _childWidth,
              height: _childHeight,
              fit: BoxFit.fill,
            ),
          );

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const TransparentPhotoBackground(),
          if (_habille)
            KitPortrait(
              kit: KitPhotos.defaultKit,
              isGoalkeeper: widget.isGoalkeeper,
              child: photo,
            )
          else
            photo,
        ],
      ),
    );
  }

  Widget _nuit() {
    void ferme() => Navigator.pop(context, null);
    if (_imageError != null) {
      return NuitCorps(
        titre: 'Image illisible',
        texte: 'Choisis-en une autre.',
        bas: NuitBouton.noir('Fermer', onTap: ferme),
      );
    }
    final rond = _mode == PlayerPhotoMode.other;
    return NuitCorps(
      titre: 'Cadrer ton image',
      ecart: 16,
      texte: rond
          ? 'Elle sera affichée avec son fond, dans un rond.'
          : _habille
              ? 'Place ton visage au-dessus du maillot.'
              : 'Elle sera affichée sans fond.',
      contenu: Column(
        children: [
          Container(
            height: 240,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: NuitCouleurs.sol,
              borderRadius: BorderRadius.circular(20),
            ),
            // La couronne dépasse au-dessus du cadre.
            padding: const EdgeInsets.only(top: 22),
            child: SizedBox.square(
              dimension: 190,
              child: FittedBox(
                child: SizedBox.square(
                  dimension: _cropSize,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(rond ? _cropSize : 16),
                        child: SizedBox.square(
                          key: const ValueKey('portrait-crop-frame'),
                          dimension: _cropSize,
                          child: _photoFrame(),
                        ),
                      ),
                      // Le patron : elle n'est pas enregistrée dans la photo.
                      Positioned.fromRect(
                        rect: _couronne,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: .8,
                            child: Couronne(hauteur: _couronne.height),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Déplace l’image et pince pour zoomer : place le haut de la tête '
            'dans la couronne. Elle ne s’affiche que pour l’Homme du match.',
            textAlign: TextAlign.center,
            style: NuitTexte.petit.enGris.copyWith(height: 21 / 15),
          ),
        ],
      ),
      bas: NuitDuo(
        NuitBouton.noir('Annuler', onTap: _busy ? null : ferme),
        NuitBouton.rouge(
          'Utiliser',
          occupe: _busy,
          onTap: _ready ? _confirm : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(canPop: !_busy, child: _nuit());
  }
}
