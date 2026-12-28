import 'dart:ui' as ui;

import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/wrapped_music.dart';
import 'package:petit_filet/features/season_wrapped/presentation/scene_nuit.dart';
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_share_sheet.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_motion.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

part 'season_wrapped_nuit.dart';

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
              currentSeasonName(ServerClock.now().toClub());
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
          iconeNuit: NuitIcones.rcNuage,
          title: 'Bilan indisponible',
          message: 'Ton bilan n’a pas pu être chargé. Réessaie plus tard.',
        ),
        data: (data) {
          if (data == null) {
            return const _WrappedMessage(
              icon: Icons.description_outlined,
              iconeNuit: NuitIcones.rcDoc,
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
    if (NouveauDesign.actif) {
      return const _SeulNuit(titre: 'Préparation de ton bilan');
    }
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
    required this.iconeNuit,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final IconData iconeNuit;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return _SeulNuit(icone: iconeNuit, titre: title, texte: message);
    }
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
    // Le navigateur peut refuser un son lancé sans appui : chaque appui
    // sur une diapositive retente le démarrage tant que rien ne joue.
    if (!_muted && ClubRules.wrappedMusicEnabled) _music.ensurePlaying();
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

  /// Ouvert par un lien, il n'y a rien derrière : on va à l'accueil.
  void _quitte() {
    final navigateur = Navigator.of(context);
    navigateur.canPop()
        ? navigateur.maybePop()
        : GoRouter.maybeOf(context)?.go('/');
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
        const SingleActivator(LogicalKeyboardKey.escape): _quitte,
      },
      child: Focus(autofocus: true, child: _buildStory(context)),
    );
  }

  Widget _buildStory(BuildContext context) {
    final playerName = ref.watch(wrappedPlayerNameProvider);
    final playerPhoto = ref.watch(wrappedPlayerPhotoProvider);
    final statsMask = ClubRules.wrappedStatsMask;
    final skin = wrappedSlideSkins(widget.wrapped, statsMask)[_index];
    void share() => _shareSheet(
          SeasonWrappedFullShareSheet(
            wrapped: widget.wrapped,
            playerName: playerName,
            statsMask: statsMask,
          ),
        );
    final slides = buildWrappedSlides(
      wrapped: widget.wrapped,
      playerName: playerName,
      playerPhoto: playerPhoto,
      onShare: share,
      preview: widget.preview,
      statsMask: statsMask,
    );

    return WrappedRosterSize(
      size: widget.wrapped.rosterSize,
      child: NouveauDesign.actif
          ? _nuit(context, slides, share)
          : _PhoneFrame(child: _storyStack(context, skin, slides)),
    );
  }

  Widget _storyStack(
    BuildContext context,
    WrappedSkin skin,
    List<Widget> slides,
  ) {
    return Stack(
      children: [
        // Le contenu de l'écran courant seulement : une page voisine
        // préchargée jouerait ses animations hors champ.
        Positioned.fill(
          child: _withGestures(
            _passage(context, slides),
          ),
        ),
        Positioned.fill(child: _buildSemanticsLayer()),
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
        if (_sheetBeingCaptured != null) _horsEcran(),
      ],
    );
  }

  Widget _passage(BuildContext context, List<Widget> slides) =>
      AnimatedSwitcher(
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
      );

  /// La feuille à photographier, dessinée hors de l'écran.
  Widget _horsEcran() => Positioned(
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
      );

  /// Toucher le tiers gauche recule, le reste avance ; maintenir l'appui met
  /// en pause.
  ///
  /// Ces gestes entourent l'écran au lieu de le recouvrir : un bouton de
  /// l'écran (le partage, sur la dernière page) reçoit l'appui avant eux.
  Widget _withGestures(Widget child) {
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: (details) => _goTo(
          details.localPosition.dx < box.maxWidth / 3 ? _index - 1 : _index + 1,
        ),
        onLongPressStart: (_) => _pause(),
        onLongPressEnd: (_) => _resume(),
        onLongPressCancel: _resume,
        child: child,
      ),
    );
  }

  /// Les mêmes zones, en boutons nommés pour les lecteurs d'écran et les
  /// commandes à contacteur. Elles ne captent pas les appuis au doigt.
  Widget _buildSemanticsLayer() {
    return Stack(
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: 'Page précédente',
                onTap: () => _goTo(_index - 1),
                child: const SizedBox.expand(),
              ),
            ),
            Expanded(
              flex: 2,
              child: Semantics(
                button: true,
                label: 'Page suivante',
                enabled: !_isLastSlide,
                onTap: _isLastSlide ? null : () => _goTo(_index + 1),
                child: const SizedBox.expand(),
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

/// Sur un écran large, le bilan garde son format « histoire » de téléphone,
/// centré à pleine hauteur, au lieu de s'étirer en paysage (texte collé à
/// gauche, 60 % de vide).
class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child, this.fond});

  final Widget child;
  final Color? fond;

  static const double _w = 390;
  static const double _h = 844;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (!c.hasBoundedHeight || c.maxWidth < c.maxHeight * .75) return child;
        // Téléphone couché : réduit à cette hauteur, plus rien ne se lirait.
        if (NouveauDesign.actif && c.maxHeight < 600) return child;
        return ColoredBox(
          color: fond ?? AppTheme.background,
          child: Center(
            child: AspectRatio(
              aspectRatio: _w / _h,
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: _w,
                  height: _h,
                  child: MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(size: const Size(_w, _h)),
                    child: ClipRect(child: child),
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
            Flexible(
              child: Container(
                key: const ValueKey('wrapped-preview-badge'),
                margin: const EdgeInsets.only(left: 10),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.admin,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'APERÇU · CHIFFRES D’EXEMPLE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: WrappedType.label(AppTheme.textPrimary, size: 10),
                ),
              ),
            ),
          const Spacer(),
          if (onToggleMute != null)
            IconButton(
              key: const ValueKey('wrapped-mute-button'),
              tooltip: muted ? 'Remettre la musique' : 'Couper la musique',
              onPressed: onToggleMute,
              iconSize: 24,
              color: color,
              icon: Icon(
                  muted ? Icons.volume_off_outlined : Icons.volume_up_outlined),
            ),
          IconButton(
            key: const ValueKey('wrapped-close-button'),
            tooltip: 'Fermer',
            onPressed: onClose,
            iconSize: 26,
            color: color,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}
