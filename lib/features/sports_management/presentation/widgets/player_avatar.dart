import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/club/club_kits.dart';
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

  final String? photoUrl;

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
  String? _resolvedPhotoUrl;

  @override
  void initState() {
    super.initState();
    // Une URL déjà signée est réutilisée immédiatement : la photo apparaît dès
    // la première image, sans passer par les initiales.
    _resolvedPhotoUrl = ProfilePhotoUrlCache.instance.cached(widget.photoUrl);
    if (_resolvedPhotoUrl == null) _resolvePhoto();
  }

  @override
  void didUpdateWidget(PlayerAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoUrl != widget.photoUrl) {
      _attempt = 0;
      _resolvedPhotoUrl = ProfilePhotoUrlCache.instance.cached(widget.photoUrl);
      if (_resolvedPhotoUrl == null) _resolvePhoto();
    }
  }

  Future<void> _resolvePhoto() async {
    final original = widget.photoUrl?.trim();
    if (original == null || original.isEmpty) return;
    final signed = await ProfilePhotoUrlCache.instance.resolve(original);
    if (!mounted || widget.photoUrl?.trim() != original) return;
    if (signed == _resolvedPhotoUrl) return;
    setState(() => _resolvedPhotoUrl = signed);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: ClubKits.revision,
        builder: (context, _, __) => _buildAvatar(context),
      );

  /// Un point d'entrée unique pour toutes les photos : profil, effectif,
  /// listes, fiches, compositions, Live et vidéo. Changer les réglages du club
  /// repeint les maillots, sans réimporter ni altérer les photos sauvegardées.
  Widget _buildAvatar(BuildContext context) {
    final size = widget.size;
    // Type joueur : un visage unique habillé selon la tenue. Autre : la photo
    // reste entière. La couronne est gérée séparément par les écrans.
    // En contexte de match, la tenue choisie (ou son snapshot) prime ; dans
    // les autres écrans, afficher la première tenue activée du club.
    final original = widget.photoUrl?.trim();
    final hasPhoto = original != null && original.isNotEmpty;
    final url = _resolvedPhotoUrl;
    final showPhoto = hasPhoto && url != null;
    final visualSize = size;
    final kit = widget.kit ??
        CompositionKitScope.maybeOf(context) ??
        ClubKits.enabled.firstOrNull ??
        ClubKits.all.first;
    // La tenue suit la photo décodée uniquement. Pendant le chargement ou
    // lorsque le joueur n'a pas de photo, conserver les initiales habituelles.
    // L'option historique dressPlayers n'occulte plus le maillot : le portrait
    // standard doit être identique partout, même dans les petites vignettes.
    final avatar = showPhoto ? _photo(url, kit: kit) : _initials(visualSize);

    // Le nom est toujours écrit à côté : sans cela, « Lulu Db » était lu
    // « LD Lulu Db ».
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Center(
          child: SizedBox(width: visualSize, height: visualSize, child: avatar),
        ),
      ),
    );
  }

  Widget _initials(double visualSize) {
    return const NuitSilhouette();
  }

  Widget _photo(String url, {required ClubKit kit}) {
    final image = _image(url, kit: kit);
    return PlayerPhotoMode.fromPhotoUrl(widget.photoUrl) ==
            PlayerPhotoMode.other
        ? ClipOval(child: image)
        : image;
  }

  Widget _image(String url, {required ClubKit kit}) {
    final fallbackSize =
        widget.size * widget.fallbackScale.clamp(.5, 1).toDouble();
    return Image.network(
      url,
      key: ValueKey('$url#$_attempt'),
      width: widget.size,
      height: widget.size,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
          frame == null ||
                  PlayerPhotoMode.fromPhotoUrl(widget.photoUrl) ==
                      PlayerPhotoMode.other
              ? child
              : KitPortrait(
                  kit: kit,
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
          progress == null ? child : _initials(fallbackSize),
      errorBuilder: (context, error, stack) {
        if (_attempt < _maxRetries) {
          // Une URL signée peut avoir expiré ou pointer vers un fichier
          // supprimé : on l'oublie et on en redemande une neuve, une fois.
          ProfilePhotoUrlCache.instance.invalidate(widget.photoUrl);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() {
              _attempt += 1;
              _resolvedPhotoUrl = null;
            });
            _resolvePhoto();
          });
        }
        return _initials(fallbackSize);
      },
    );
  }
}

/// Traçage des lignes d'un terrain de foot. Public afin d'être partagé par
/// la composition Live et par la fiche d'un match archivé : les deux
/// affichages doivent rester visuellement identiques.
