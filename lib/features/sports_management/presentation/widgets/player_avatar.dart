import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/storage/profile_photo_urls.dart';
import 'package:petit_filet/core/widgets/kit_portrait.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:flutter/material.dart';

class PlayerAvatar extends StatefulWidget {
  const PlayerAvatar({
    super.key,
    required this.photoUrl,
    this.isGoalkeeper = false,
    this.kit,
    this.size = 52,
    this.fallbackScale = .84,
  });

  /// La photo habituelle du joueur (celle du maillot par défaut). Dans un match, ou si
  /// le club propose une photo par maillot, une autre peut la remplacer.
  final String? photoUrl;

  /// Pour le maillot dessiné : la tenue du gardien.
  final bool isGoalkeeper;

  /// Tenue prioritaire si l'écran en fournit une. Sinon, la tenue du match
  /// provient de CompositionKitScope ; ailleurs, celle par défaut du club.
  final ClubKit? kit;
  final double size;

  /// Les initiales restent dans le même emplacement que la photo, mais leur
  /// carré est volontairement plus petit pour ne jamais dominer ni déborder
  /// visuellement sur les compositions compactes.
  final double fallbackScale;

  @override
  State<PlayerAvatar> createState() => _PlayerAvatarState();
}

class _PlayerAvatarState extends State<PlayerAvatar> {
  /// Une seule nouvelle signature après un échec de chargement. Au-delà, la
  /// photo est considérée comme indisponible : réessayer en boucle ne faisait
  /// que multiplier les requêtes sans jamais rien afficher.
  static const _maxRetries = 1;

  int _attempt = 0;
  String? _photoUrl;
  String? _resolvedPhotoUrl;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_settingsChanged);
  }

  @override
  void dispose() {
    _settings.removeListener(_settingsChanged);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _choosePhoto();
  }

  @override
  void didUpdateWidget(PlayerAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _choosePhoto();
  }

  /// Changer les réglages du club repeint les photos, sans rien réimporter.
  static final _settings =
      Listenable.merge([KitPhotos.revision, ClubKits.revision]);

  void _settingsChanged() {
    _choosePhoto();
    setState(() {});
  }

  /// La photo du maillot porté : celui du match quand l'écran en montre un,
  /// sinon celui par défaut.
  void _choosePhoto() {
    final kit = widget.kit ?? CompositionKitScope.maybeOf(context);
    final chosen = KitPhotos.resolve(widget.photoUrl, slot: kit?.slot)?.trim();
    if (chosen == _photoUrl) return;
    setState(() {
      _photoUrl = chosen;
      _attempt = 0;
      // Une URL déjà signée est réutilisée immédiatement : la photo apparaît
      // dès la première image, sans passer par la silhouette.
      _resolvedPhotoUrl = ProfilePhotoUrlCache.instance.cached(chosen);
    });
    if (_resolvedPhotoUrl == null) _resolvePhoto();
  }

  Future<void> _resolvePhoto() async {
    final original = _photoUrl;
    if (original == null || original.isEmpty) return;
    final signed = await ProfilePhotoUrlCache.instance.resolve(original);
    if (!mounted || _photoUrl != original) return;
    if (signed == _resolvedPhotoUrl) return;
    setState(() => _resolvedPhotoUrl = signed);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final url = _resolvedPhotoUrl;
    final showPhoto = (_photoUrl ?? '').isNotEmpty && url != null;
    final avatar = showPhoto ? _photo(url) : _initials();

    // Le nom est toujours écrit à côté : sans cela, « Lulu Db » était lu
    // « LD Lulu Db ».
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: avatar,
      ),
    );
  }

  Widget _initials() => const NuitSilhouette();

  /// Sans fond, la photo est montrée telle quelle, ou avec le maillot dessiné
  /// si le club l'a choisi ; avec son fond, dans un rond.
  Widget _photo(String url) {
    final image = _image(url);
    return PlayerPhotoMode.fromPhotoUrl(_photoUrl) == PlayerPhotoMode.other
        ? ClipOval(child: image)
        : image;
  }

  Widget _image(String url) {
    return Image.network(
      url,
      key: ValueKey('$url#$_attempt'),
      width: widget.size,
      height: widget.size,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      // Le maillot suit la photo décodée : rien par-dessus la silhouette.
      frameBuilder: (context, child, frame, _) => frame == null ||
              !KitPhotos.drawnKit ||
              PlayerPhotoMode.fromPhotoUrl(_photoUrl) == PlayerPhotoMode.other
          ? child
          : KitPortrait(
              kit: widget.kit ??
                  CompositionKitScope.maybeOf(context) ??
                  KitPhotos.defaultKit,
              isGoalkeeper: widget.isGoalkeeper,
              child: child,
            ),
      // Les vues HTML créent un overlay de composition par avatar sur le Web.
      // Sur iOS, la grille d'effectif pouvait ainsi dépasser les ressources de
      // WebKit et faire recharger toute la page. Supabase autorise le chargement
      // CORS des URLs signées : Flutter peut donc décoder l'image normalement.
      // On ne retombe sur un élément HTML que pour une éventuelle URL externe
      // qui refuserait le chargement CORS.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : _initials(),
      errorBuilder: (context, error, stack) {
        if (_attempt < _maxRetries) {
          // Une URL signée peut avoir expiré ou pointer vers un fichier
          // supprimé : on l'oublie et on en redemande une neuve, une fois.
          ProfilePhotoUrlCache.instance.invalidate(_photoUrl);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() {
              _attempt += 1;
              _resolvedPhotoUrl = null;
            });
            _resolvePhoto();
          });
        }
        return _initials();
      },
    );
  }
}

/// Traçage des lignes d'un terrain de foot. Public afin d'être partagé par
/// la composition Live et par la fiche d'un match archivé : les deux
/// affichages doivent rester visuellement identiques.
