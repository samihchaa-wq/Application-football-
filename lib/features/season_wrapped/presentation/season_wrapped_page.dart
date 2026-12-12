import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/wrapped_music.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_share_sheet.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_motion.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Bilan personnel de la saison qui vient de se terminer.
///
/// L'écran n'est atteignable que pendant l'intersaison. Les chiffres sont
/// figés au moment de la clôture : ils ne bougent plus.
class SeasonWrappedPage extends ConsumerWidget {
  const SeasonWrappedPage({super.key, this.preview = false});

  /// Aperçu administrateur : des chiffres d'exemple, annoncés comme tels.
  /// Il ne consulte pas la base, et fonctionne donc avant même que le calcul
  /// des bilans soit déployé.
  final bool preview;

  /// Le récap couvre une année civile : son nom est l'année.
  static String currentSeasonName(DateTime now) => '${now.year}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (preview) {
      final seasonName =
          ref.watch(seasonWrappedStateProvider).valueOrNull?.seasonName ??
              currentSeasonName(DateTime.now());
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: _WrappedStory(
          wrapped: demoSeasonWrapped(seasonName),
          preview: true,
        ),
      );
    }

    final wrapped = ref.watch(mySeasonWrappedProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: wrapped.when(
        loading: () => const _WrappedLoading(),
        error: (_, __) => const _WrappedMessage(
          icon: Icons.cloud_off_outlined,
          title: 'Bilan indisponible',
          message: 'Ton bilan n’a pas pu être chargé. Réessaie plus tard.',
        ),
        data: (data) {
          if (data == null) {
            return const _WrappedMessage(
              icon: Icons.description_outlined,
              title: 'Pas encore de bilan',
              message: 'Ton bilan apparaîtra à la fin de l’année.',
            );
          }
          return _WrappedStory(wrapped: data);
        },
      ),
    );
  }
}

class _WrappedLoading extends StatelessWidget {
  const _WrappedLoading();

  @override
  Widget build(BuildContext context) {
    return const Stack(
      children: [
        Center(
          child: PfLoader.page(message: 'Préparation de ton bilan'),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: EdgeInsets.only(left: 6, top: 4),
              child: PfClubHomeButton(),
            ),
          ),
        ),
      ],
    );
  }
}

class _WrappedMessage extends StatelessWidget {
  const _WrappedMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return WrappedBackdrop(
      skin: WrappedSkin.night,
      child: SafeArea(
        child: Stack(
          children: [
            Center(
              child: PfEmptyState(
                icon: icon,
                title: title,
                message: message,
              ),
            ),
            const Positioned(
              top: 4,
              left: 6,
              child: PfClubHomeButton(),
            ),
            const _CloseButton(),
          ],
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 4,
      right: 4,
      child: IconButton(
        tooltip: 'Fermer',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.close, color: AppTheme.textPrimary),
      ),
    );
  }
}

class _WrappedStory extends ConsumerStatefulWidget {
  const _WrappedStory({required this.wrapped, this.preview = false});

  final SeasonWrapped wrapped;
  final bool preview;

  @override
  ConsumerState<_WrappedStory> createState() => _WrappedStoryState();
}

class _WrappedStoryState extends ConsumerState<_WrappedStory>
    with SingleTickerProviderStateMixin {
  /// L'ouverture se lit plus longtemps que les autres : le texte s'y écrit
  /// à la machine. La dernière page ne défile pas — on y reste.
  static const Duration _openingDuration = Duration(milliseconds: 6800);
  static const Duration _slideDuration = Duration(milliseconds: 5600);

  /// Pas d'avance automatique : on passe à l'écran suivant en touchant.
  static const bool _autoAdvance = false;

  late final AnimationController _progress = AnimationController(vsync: this)
    ..addStatusListener(_onSegmentFinished);

  // Résolue à l'ouverture, pas à la volée : la fermeture de l'écran doit
  // pouvoir arrêter la musique alors que le fournisseur n'est plus joignable.
  late final WrappedMusic _music;
  final GlobalKey _captureKey = GlobalKey();

  int _index = 0;
  bool _muted = false;

  /// `true` pendant un appui maintenu ou un partage. Sans ce drapeau, chaque
  /// appui simple demandait une reprise de la musique — et le lecteur web
  /// repartait alors du début.
  bool _suspended = false;
  bool _isSharing = false;
  Widget? _sheetBeingCaptured;
  String? _capturedName;

  int get _slideCount =>
      wrappedSlidePlan(widget.wrapped, ClubRules.wrappedStatsMask).length;
  bool get _isLastSlide => _index == _slideCount - 1;

  /// Lu sur la plateforme et non dans `MediaQuery` : appelé depuis
  /// `initState`, où les widgets hérités ne sont pas encore accessibles.
  bool get _reducedMotion => WidgetsBinding
      .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  void initState() {
    super.initState();
    _music = ref.read(wrappedMusicProvider);
    _startSegment();
    // Le club peut couper la musique du bilan pour tout le monde.
    if (!ClubRules.wrappedMusicEnabled) {
      _muted = true;
      return;
    }
    WrappedMusic.readMuted().then((muted) {
      if (!mounted) return;
      setState(() => _muted = muted);
      if (!muted) _music.start();
    });
  }

  bool _pausedForScreenReader = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Lecteur d'écran actif : le défilement automatique se met en pause une
    // fois, la personne reprend elle-même quand elle le souhaite.
    final screenReader = MediaQuery.accessibleNavigationOf(context);
    if (screenReader && !_pausedForScreenReader) {
      _pausedForScreenReader = true;
      _pause();
    } else if (!screenReader) {
      _pausedForScreenReader = false;
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    _music.dispose();
    super.dispose();
  }

  void _startSegment() {
    if (_isLastSlide) {
      _progress.stop();
      _progress.value = 1;
      return;
    }
    // « Réduire les animations » : plus d'avance automatique, on change
    // d'écran soi-même (toucher ou clavier).
    if (_reducedMotion || !_autoAdvance) {
      _progress
        ..stop()
        ..value = 0;
      return;
    }
    _progress
      ..duration = _index == 0 ? _openingDuration : _slideDuration
      ..forward(from: 0);
    // En pause : on change d'écran sans relancer le défilement.
    if (_suspended) _progress.stop();
  }

  void _onSegmentFinished(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_isLastSlide) {
      _goTo(_index + 1);
    }
  }

  void _goTo(int next) {
    if (next < 0 || next >= _slideCount) return;
    setState(() => _index = next);
    _startSegment();
  }

  void _pause() {
    if (_suspended) return;
    _suspended = true;
    _progress.stop();
    if (!_muted) _music.pause();
  }

  void _resume() {
    if (!_suspended) return;
    _suspended = false;
    if (!_isLastSlide && !_reducedMotion && _autoAdvance) {
      _progress.forward();
    }
    if (!_muted) _music.resume();
  }

  Future<void> _toggleMute() async {
    final muted = !_muted;
    setState(() => _muted = muted);
    await WrappedMusic.writeMuted(muted);
    if (muted) {
      await _music.pause();
    } else {
      await _music.resume();
    }
  }

  /// Photographie une feuille dessinée hors écran, puis ouvre le partage du
  /// système — enregistrer l'image, l'envoyer, la publier.
  Future<void> _shareSheet(Widget sheet) async {
    if (_isSharing) return;
    _pause();
    setState(() {
      _isSharing = true;
      _sheetBeingCaptured = sheet;
      _capturedName = ref.read(wrappedPlayerNameProvider);
    });

    try {
      final image = await _capture();
      if (image == null) throw StateError('capture vide');
      final name = 'bilan-${widget.wrapped.seasonName}.png';
      await Share.shareXFiles(
        [XFile.fromData(image, mimeType: 'image/png', name: name)],
        fileNameOverrides: [name],
      );
    } catch (error, stackTrace) {
      debugPrint('Partage du bilan impossible : $error\n$stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('L’image n’a pas pu être préparée.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
          _sheetBeingCaptured = null;
          _capturedName = null;
        });
        _resume();
      }
    }
  }

  /// Attend que la feuille hors écran soit réellement peinte avant de la
  /// photographier : sans cette attente, la capture arrive trop tôt et rend
  /// une image vide.
  Future<Uint8List?> _capture() async {
    RenderRepaintBoundary? boundary;
    for (var attempt = 0; attempt < 5; attempt += 1) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return null;
      boundary = _captureKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary != null && !boundary.debugNeedsPaint) break;
      boundary = null;
    }
    if (boundary == null) return null;

    final image = await boundary.toImage(
      pixelRatio: kSeasonWrappedSharePixelRatio,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Clavier : flèches pour changer d'écran, Espace pour suspendre ou
    // reprendre, Échap pour quitter. Sans cela, le bilan n'était utilisable
    // qu'au toucher.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _goTo(_index + 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _goTo(_index - 1),
        const SingleActivator(LogicalKeyboardKey.space): () =>
            setState(() => _suspended ? _resume() : _pause()),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(autofocus: true, child: _buildStory(context)),
    );
  }

  Widget _buildStory(BuildContext context) {
    final playerName = ref.watch(wrappedPlayerNameProvider);
    final playerPhoto = ref.watch(wrappedPlayerPhotoProvider);
    final statsMask = ClubRules.wrappedStatsMask;
    final skin = wrappedSlideSkins(widget.wrapped, statsMask)[_index];
    final slides = buildWrappedSlides(
      wrapped: widget.wrapped,
      playerName: playerName,
      playerPhoto: playerPhoto,
      onShare: () => _shareSheet(
        SeasonWrappedFullShareSheet(
          wrapped: widget.wrapped,
          playerName: playerName,
          statsMask: statsMask,
        ),
      ),
      preview: widget.preview,
      statsMask: statsMask,
    );

    return _WrappedStage(
      skin: skin,
      onPrevious: () => _goTo(_index - 1),
      onNext: _isLastSlide ? null : () => _goTo(_index + 1),
      child: Stack(
        children: [
          // Le contenu de l'écran courant seulement : une page voisine
          // préchargée jouerait ses animations hors champ.
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: wrappedReducedMotion(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 320),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(.04, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey<int>(_index),
                child: slides[_index],
              ),
            ),
          ),
          Positioned.fill(child: _buildGestureLayer()),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Column(
                children: [
                  _ProgressBar(
                    count: _slideCount,
                    index: _index,
                    animation: _progress,
                    color: skin.text,
                  ),
                  _StoryControls(
                    color: skin.text,
                    preview: widget.preview,
                    muted: _muted,
                    onToggleMute:
                        ClubRules.wrappedMusicEnabled ? _toggleMute : null,
                    onClose: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
          ),
          if (_sheetBeingCaptured != null)
            Positioned(
              left: -kSeasonWrappedShareWidth * 4,
              top: 0,
              child: IgnorePointer(
                child: RepaintBoundary(
                  key: _captureKey,
                  child: _CaptureHost(
                    playerName: _capturedName,
                    child: _sheetBeingCaptured!,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGestureLayer() {
    // La zone basse est laissée libre : c'est là que se trouvent les boutons
    // de la dernière page. Chaque zone est aussi un bouton nommé pour les
    // lecteurs d'écran et les commandes à contacteur.
    return Stack(
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: 'Page précédente',
                onTap: () => _goTo(_index - 1),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => _goTo(_index - 1),
                  onLongPressStart: (_) => _pause(),
                  onLongPressEnd: (_) => _resume(),
                  onLongPressCancel: _resume,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Semantics(
                button: true,
                label: 'Page suivante',
                enabled: !_isLastSlide,
                onTap: _isLastSlide ? null : () => _goTo(_index + 1),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _isLastSlide ? null : () => _goTo(_index + 1),
                  onLongPressStart: (_) => _pause(),
                  onLongPressEnd: (_) => _resume(),
                  onLongPressCancel: _resume,
                ),
              ),
            ),
          ],
        ),
        Align(
          alignment: Alignment.topCenter,
          child: Semantics(
            button: true,
            label: _suspended ? 'Reprendre le défilement' : 'Mettre en pause',
            onTap: () => setState(() => _suspended ? _resume() : _pause()),
            excludeSemantics: true,
            child: const SizedBox(width: 48, height: 48),
          ),
        ),
      ],
    );
  }
}

/// Enveloppe la feuille capturée : la police et la direction du texte
/// doivent être fixées, l'image ne dépend pas du thème de l'appareil.
class _CaptureHost extends StatelessWidget {
  const _CaptureHost({required this.child, required this.playerName});

  final Widget child;
  final String? playerName;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(),
        child: Material(color: AppTheme.background, child: child),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.count,
    required this.index,
    required this.animation,
    required this.color,
  });

  final int count;
  final int index;
  final Animation<double> animation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: Row(
        children: [
          for (var i = 0; i < count; i += 1)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                    height: 3,
                    child: AnimatedBuilder(
                      animation: animation,
                      builder: (context, _) {
                        final value = i < index
                            ? 1.0
                            : i == index
                                ? animation.value
                                : 0.0;
                        return LinearProgressIndicator(
                          value: value,
                          minHeight: 3,
                          backgroundColor: color.withValues(alpha: .28),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StoryControls extends StatelessWidget {
  const _StoryControls({
    required this.color,
    required this.preview,
    required this.muted,
    required this.onToggleMute,
    required this.onClose,
  });

  final Color color;
  final bool preview;
  final bool muted;
  final VoidCallback? onToggleMute;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          const PfClubHomeButton(),
          if (preview)
            // Des chiffres d'exemple ne doivent jamais pouvoir passer pour
            // un vrai bilan : l'aperçu le dit sur chaque écran.
            Container(
              key: const ValueKey('wrapped-preview-badge'),
              margin: const EdgeInsets.only(left: 10),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.admin,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'APERÇU · CHIFFRES D’EXEMPLE',
                style: WrappedType.label(AppTheme.textPrimary, size: 10),
              ),
            ),
          const Spacer(),
          if (onToggleMute != null)
            IconButton(
              key: const ValueKey('wrapped-mute-button'),
              tooltip: muted ? 'Remettre la musique' : 'Couper la musique',
              onPressed: onToggleMute,
              iconSize: 20,
              color: color,
              icon: Icon(
                  muted ? Icons.volume_off_outlined : Icons.volume_up_outlined),
            ),
          IconButton(
            key: const ValueKey('wrapped-close-button'),
            tooltip: 'Fermer',
            onPressed: onClose,
            iconSize: 20,
            color: color,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

/// Sur grand écran (ordinateur, tablette à plat), le récap garde sa mise en
/// page de téléphone, agrandie proportionnellement à la hauteur disponible,
/// au centre d'un fond aux couleurs de l'écran. Sur téléphone, rien ne change.
class _WrappedStage extends StatelessWidget {
  const _WrappedStage({
    required this.skin,
    required this.child,
    required this.onPrevious,
    required this.onNext,
  });

  final WrappedSkin skin;
  final Widget child;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  static const double _designWidth = 390;
  static const double _designHeight = 844;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (!width.isFinite ||
            !height.isFinite ||
            width < 900 ||
            width / height < .8) {
          return child;
        }

        final margin = height > 600 ? 24.0 : 8.0;
        final scale = math.min(
          (height - margin * 2) / _designHeight,
          (width - margin * 2) / _designWidth,
        );
        final media = MediaQuery.of(context);

        return Stack(
          fit: StackFit.expand,
          children: [
            // Un clic à côté de la scène avance ou recule, comme un toucher.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                if (details.localPosition.dx < width / 2) {
                  onPrevious();
                } else {
                  onNext?.call();
                }
              },
              child: WrappedBackdrop(
                skin: skin,
                child: ColoredBox(
                  color: const Color(0xFF000000).withValues(alpha: .38),
                ),
              ),
            ),
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32 * scale),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 60,
                      offset: Offset(0, 24),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32 * scale),
                  child: SizedBox(
                    width: _designWidth * scale,
                    height: _designHeight * scale,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: _designWidth,
                        height: _designHeight,
                        child: MediaQuery(
                          data: media.copyWith(
                            size: const Size(_designWidth, _designHeight),
                            padding: EdgeInsets.zero,
                            viewPadding: EdgeInsets.zero,
                            viewInsets: EdgeInsets.zero,
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
