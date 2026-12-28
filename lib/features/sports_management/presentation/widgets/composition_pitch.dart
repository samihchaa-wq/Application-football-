import 'package:petit_filet/core/widgets/joueur_glisse.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_tap_target.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/storage/profile_photo_urls.dart';
import 'package:petit_filet/core/widgets/kit_portrait.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/widgets/match_contribution_icons.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/football_pitch.dart';
import 'package:flutter/material.dart';

class CompositionPitch extends StatefulWidget {
  const CompositionPitch({
    super.key,
    required this.entries,
    this.editable = false,
    this.onMoved,
    this.onPlayerTap,
  });

  final List<MatchCompositionEntry> entries;
  final bool editable;
  final void Function(
    MatchCompositionEntry entry,
    MatchCompositionZone zone,
    Offset? normalizedPosition,
  )? onMoved;
  final ValueChanged<MatchCompositionEntry>? onPlayerTap;

  /// Case d'un joueur sur le terrain. Publiques pour que la vidéo de la
  /// composition pose chaque photo exactement à la même place.
  static const double markerWidth = 64;
  static const double markerHeight = 92;

  @override
  State<CompositionPitch> createState() => _CompositionPitchState();
}

class _CompositionPitchState extends State<CompositionPitch> {
  final _fieldKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: AspectRatio(
        aspectRatio: 0.68,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return DragTarget<MatchCompositionEntry>(
              onWillAcceptWithDetails: (details) =>
                  widget.editable && details.data.canBeSelected,
              onAcceptWithDetails: _acceptOnField,
              builder: (context, candidates, rejected) {
                final highlighted = candidates.isNotEmpty;
                return AnimatedContainer(
                  key: _fieldKey,
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(
                    color: const Color(0xFF124529),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: highlighted
                          ? AppTheme.accent
                          : const Color(0xFF6DAD8B),
                      width: highlighted ? 3 : 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 18,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: FootballPitchPainter(
                              highlighted: highlighted,
                            ),
                          ),
                        ),
                        for (final entry in widget.entries)
                          _positionedPlayer(
                            context,
                            entry,
                            constraints.biggest,
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _positionedPlayer(
    BuildContext context,
    MatchCompositionEntry entry,
    Size size,
  ) {
    const markerWidth = CompositionPitch.markerWidth;
    const markerHeight = CompositionPitch.markerHeight;
    final x = (entry.x ?? 0.5).clamp(0.08, 0.92).toDouble();
    final y = (entry.y ?? 0.5).clamp(0.06, 0.94).toDouble();
    final left = (x * size.width - markerWidth / 2)
        .clamp(0.0, size.width - markerWidth)
        .toDouble();
    final top = (y * size.height - markerHeight / 2)
        .clamp(0.0, size.height - markerHeight)
        .toDouble();

    final marker = CompositionPlayerTile(
      entry: entry,
      onTap:
          widget.onPlayerTap == null ? null : () => widget.onPlayerTap!(entry),
    );

    return Positioned(
      left: left,
      top: top,
      width: markerWidth,
      height: markerHeight,
      child: widget.editable && entry.canBeSelected
          ? JoueurGlisse<MatchCompositionEntry>(
              data: entry,
              feedback: Material(
                type: MaterialType.transparency,
                child: SizedBox(
                  width: markerWidth,
                  height: markerHeight,
                  child: marker,
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.28, child: marker),
              child: marker,
            )
          : marker,
    );
  }

  void _acceptOnField(DragTargetDetails<MatchCompositionEntry> details) {
    final renderObject = _fieldKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final local = renderObject.globalToLocal(details.offset);
    final normalized = Offset(
      (local.dx / renderObject.size.width).clamp(0.08, 0.92).toDouble(),
      (local.dy / renderObject.size.height).clamp(0.06, 0.94).toDouble(),
    );
    widget.onMoved?.call(details.data, MatchCompositionZone.field, normalized);
  }
}

/// Nombre de colonnes du banc compact.
///
/// Le terrain garde exactement la même largeur quel que soit le nombre de
/// remplaçants : seule l'organisation interne de la zone de gauche change.
int compositionBenchColumnCount(int count) {
  if (count <= 0) return 0;
  if (count <= 6) return 1;
  if (count <= 12) return 2;
  return 3;
}

/// Terrain publié avec banc à gauche.
///
/// Le rendu part d'un gabarit de référence identique à celui historiquement
/// utilisé sur les matchs terminés (terrain 340 px + vignettes 60 px), puis
/// réduit l'ensemble d'un seul bloc si l'écran est plus étroit. Les joueurs
/// du terrain rétrécissent donc avec le terrain au lieu de conserver une taille
/// fixe qui finit par les faire se chevaucher.
///
/// Le banc reste compact : une colonne jusqu'à 6 remplaçants, deux jusqu'à 12,
/// trois au-delà. Avec peu de remplaçants, aucune grande zone vide n'est
/// réservée à gauche ; avec 15 joueurs, le groupe entier se réduit proprement.
class CompositionPitchWithBench extends StatelessWidget {
  const CompositionPitchWithBench({
    super.key,
    required this.field,
    required this.bench,
    this.maxWidth = 520,
    this.pitchKey,
    this.showBenchTitle = true,
  });

  /// Titre « Banc (n) » au-dessus des remplaçants. Sans lui, la colonne de
  /// gauche ne disait pas qu'il s'agit du banc. Retiré dans la présentation
  /// vidéo, qui a sa propre mise en scène.
  final bool showBenchTitle;

  final List<MatchCompositionEntry> field;
  final List<MatchCompositionEntry> bench;
  final double maxWidth;

  /// Clé posée sur le terrain lui-même, pour en mesurer l'emplacement exact
  /// (la vidéo de la composition se pose dessus).
  final Key? pitchKey;

  static const double _pitchWidth = 340;
  static const double _pitchHeight = _pitchWidth / .68;
  static const double _benchCellWidth = 62;
  static const double _benchColumnGap = 4;
  static const double _benchRowGap = 10;
  static const double _pitchGap = 4;

  double _benchWidth(int columns) =>
      columns * _benchCellWidth + (columns - 1) * _benchColumnGap;

  @override
  Widget build(BuildContext context) {
    if (bench.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: CompositionPitch(key: pitchKey, entries: field),
        ),
      );
    }

    final columns = compositionBenchColumnCount(bench.length);
    final benchWidth = _benchWidth(columns);
    final referenceWidth = benchWidth + _pitchGap + _pitchWidth;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: referenceWidth,
            height: _pitchHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: benchWidth,
                  height: _pitchHeight,
                  child: _CompositionBench(
                    entries: bench,
                    columns: columns,
                    showTitle: showBenchTitle,
                  ),
                ),
                const SizedBox(width: _pitchGap),
                SizedBox(
                  width: _pitchWidth,
                  child: CompositionPitch(key: pitchKey, entries: field),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompositionBench extends StatelessWidget {
  const _CompositionBench({
    required this.entries,
    required this.columns,
    required this.showTitle,
  });

  final List<MatchCompositionEntry> entries;
  final int columns;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final rows = (entries.length + columns - 1) ~/ columns;

    return Align(
      alignment: Alignment.topCenter,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: columns * CompositionPitchWithBench._benchCellWidth +
              (columns - 1) * CompositionPitchWithBench._benchColumnGap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showTitle) ...[
                Text(
                  'Banc (${entries.length})',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              for (var row = 0; row < rows; row++) ...[
                if (row > 0)
                  const SizedBox(
                    height: CompositionPitchWithBench._benchRowGap,
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var column = 0; column < columns; column++) ...[
                      if (column > 0)
                        const SizedBox(
                          width: CompositionPitchWithBench._benchColumnGap,
                        ),
                      SizedBox(
                        width: CompositionPitchWithBench._benchCellWidth,
                        child: Builder(
                          builder: (context) {
                            final index = row * columns + column;
                            if (index >= entries.length) {
                              return const SizedBox(
                                width:
                                    CompositionPitchWithBench._benchCellWidth,
                                height: 92,
                              );
                            }
                            return CompositionPlayerTile(entry: entries[index]);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CompositionPlayerChip extends StatelessWidget {
  const CompositionPlayerChip({
    super.key,
    required this.entry,
    this.editable = false,
    this.onTap,
  });

  final MatchCompositionEntry entry;
  final bool editable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final chip = ActionChip(
      avatar: PlayerAvatar(
        photoUrl: entry.photoUrl,
        name: entry.displayName,
        lastName: entry.lastInitial,
        isGoalkeeper: entry.wearsGoalkeeperKit,
        size: 24,
      ),
      label: Text(entry.displayName),
      onPressed: onTap,
    );
    if (!editable || !entry.canBeSelected) return chip;
    return JoueurGlisse<MatchCompositionEntry>(
      data: entry,
      feedback: Material(type: MaterialType.transparency, child: chip),
      childWhenDragging: Opacity(opacity: 0.3, child: chip),
      child: chip,
    );
  }
}

class CompositionDropZone extends StatelessWidget {
  const CompositionDropZone({
    super.key,
    required this.title,
    required this.icon,
    required this.entries,
    required this.targetZone,
    required this.onMoved,
    required this.onPlayerTap,
    this.subtitle,
    this.acceptDrops = true,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final List<MatchCompositionEntry> entries;
  final MatchCompositionZone targetZone;
  final void Function(
    MatchCompositionEntry entry,
    MatchCompositionZone zone,
    Offset? normalizedPosition,
  ) onMoved;
  final ValueChanged<MatchCompositionEntry> onPlayerTap;
  final bool acceptDrops;

  @override
  Widget build(BuildContext context) {
    return DragTarget<MatchCompositionEntry>(
      onWillAcceptWithDetails: (details) =>
          acceptDrops && details.data.canBeSelected,
      onAcceptWithDetails: (details) => onMoved(details.data, targetZone, null),
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: highlighted ? AppTheme.surfaceHigh : AppTheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: highlighted ? AppTheme.accent : AppTheme.outline,
              width: highlighted ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$title (${entries.length})',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w400),
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 10),
              if (entries.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in entries)
                      CompositionPlayerChip(
                        entry: entry,
                        editable: acceptDrops,
                        onTap: () => onPlayerTap(entry),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class CompositionPlayerTile extends StatelessWidget {
  const CompositionPlayerTile({
    super.key,
    required this.entry,
    this.onTap,
    this.cornerBadge,
  });

  final MatchCompositionEntry entry;
  final VoidCallback? onTap;

  /// Repère posé sur le coin haut-droit de la photo, au même endroit que sur
  /// le terrain (nombre de débuts de match sur le banc, par exemple).
  final Widget? cornerBadge;

  /// Côté de la photo : limité par les joueurs les plus proches des
  /// dispositifs à 3 ou 5 (68 px d'écart sur le terrain de référence), en
  /// gardant la place des ballons et des crampons entre deux photos.
  static const double photoSize = 58;

  @override
  Widget build(BuildContext context) {
    if (entry.isVacant) return const VacantSlotMarker();
    final label = entry.displayName.trim();
    return PfTapTarget(
      onTap: onTap,
      semanticLabel: label.isEmpty ? 'Joueur' : label,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 62,
            height: photoSize + 12,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Align(
                  alignment: Alignment.bottomCenter,
                  child: PlayerAvatar(
                    photoUrl: entry.photoUrl,
                    name: entry.displayName,
                    lastName: entry.lastInitial,
                    isGoalkeeper: entry.wearsGoalkeeperKit,
                    size: photoSize,
                  ),
                ),
                if (entry.isMotm)
                  Positioned(
                    // La photo commence à 12 du haut de la case.
                    top: 12 + PhotoCrown.topOffset(photoSize),
                    left: 0,
                    right: 0,
                    child: const Center(
                      child: PhotoCrown(photoSize: photoSize),
                    ),
                  ),
                if (entry.goals > 0)
                  Positioned(
                    left: -9,
                    top: 22,
                    child: GoalBadge(goals: entry.goals),
                  ),
                if (entry.assists > 0)
                  Positioned(
                    left: -9,
                    top: 46,
                    child: AssistBadge(assists: entry.assists),
                  ),
                // La photo (58) est centrée en bas d'une case de 62 × 70 :
                // son coin haut-droit est à 2 du bord droit et 12 du haut.
                if (cornerBadge != null)
                  Positioned(right: 0, top: 10, child: cornerBadge!),
              ],
            ),
          ),
          const SizedBox(height: 2),
          CompositionTileName(label),
        ],
      ),
    );
  }
}

/// Prénom sous la photo. Texte agrandi : il reste dans la case du joueur, sinon
/// il passe sous la suite et se fait couper en bas du terrain.
class CompositionTileName extends StatelessWidget {
  const CompositionTileName(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxHeight: CompositionPitch.markerHeight -
            CompositionPlayerTile.photoSize -
            14,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: PitchPlayerName(label: label),
      ),
    );
  }
}

/// Emplacement du terrain dont le joueur est inconnu, sur une composition
/// reconstruite depuis les archives du club : une case grise barrée d'un
/// tiret, sans photo, sans initiales et sans nom, pour qu'on lise « on ne
/// sait pas qui jouait là » au lieu d'un joueur qui n'a jamais existé.
class VacantSlotMarker extends StatelessWidget {
  const VacantSlotMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Poste sans joueur connu dans l’archive',
      child: ExcludeSemantics(
        child: SizedBox(
          width: 62,
          height: CompositionPlayerTile.photoSize + 12,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0x33000000),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white38, width: 2),
              ),
              child: const Center(
                child: Text(
                  '\u2014',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w400,
                    fontSize: 18,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ballon « but » posé sur le côté de la photo d'un joueur, sur le modèle
/// des feuilles de match Flashscore : un unique ⚽ (peu importe le nombre
/// de buts), sans pastille ni contour, avec un petit chiffre en
/// surimpression au coin supérieur quand le joueur a inscrit plus d'un
/// but. Partagé par la composition Live et la fiche d'un match archivé
/// pour que les deux affichages restent visuellement identiques.
class GoalBadge extends StatelessWidget {
  const GoalBadge({super.key, required this.goals});

  final int goals;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const GoalIcon(size: 22),
        if (goals > 1)
          Positioned(
            // Sur le coin bas-droit de l'icône, côté gauche de la photo :
            // le chiffre ne cache plus les initiales du joueur.
            top: 11,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF2E3A59),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: Colors.white70, width: 0.5),
              ),
              child: Text(
                '$goals',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                  height: 1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Crampon « passe décisive » placé juste sous le ballon. Le comportement est
/// volontairement identique à [GoalBadge] : une seule icône, puis un petit
/// compteur en surimpression uniquement à partir de deux passes décisives.
class AssistBadge extends StatelessWidget {
  const AssistBadge({super.key, required this.assists});

  final int assists;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const AssistBootIcon(size: 22),
        if (assists > 1)
          Positioned(
            // Sur le coin bas-droit de l'icône, côté gauche de la photo :
            // le chiffre ne cache plus les initiales du joueur.
            top: 11,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF2E3A59),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: Colors.white70, width: 0.5),
              ),
              child: Text(
                '$assists',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                  height: 1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class SubstituteHistoryBadge extends StatelessWidget {
  const SubstituteHistoryBadge({
    super.key,
    required this.count,
    this.label,
    this.color,
    this.benchedLastTime = false,
  });

  final int count;

  /// Texte affiché à la place du compteur, par exemple « 2.1 » en direct.
  final String? label;

  /// Couleur du contour, en direct (couleur de la salve de la dernière
  /// sortie). Le repère est alors blanc sur fond noir, pour rester lisible
  /// quelle que soit la couleur. Sans elle, la pastille reste neutre.
  final Color? color;

  /// Vrai pour un joueur qui a commencé remplaçant la dernière fois qu'il a
  /// joué : la pastille passe au bleu royal du club, pour repérer d'un coup
  /// d'œil ceux dont c'est le tour de commencer.
  final bool benchedLastTime;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    const base = Color(0xFF2E3A59);
    final accent = color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: accent != null
            ? Colors.black
            : benchedLastTime
                ? AppTheme.primary
                : base,
        borderRadius: BorderRadius.circular(6),
        border: accent == null
            ? Border.all(color: Colors.white70, width: .8)
            : Border.all(color: accent, width: 1.8),
      ),
      child: Text(
        label ?? '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w400,
          height: 1,
        ),
      ),
    );
  }
}

class PlayerAvatar extends StatefulWidget {
  const PlayerAvatar({
    super.key,
    required this.photoUrl,
    required this.name,
    this.lastName,
    this.isGoalkeeper = false,
    this.kit,
    this.size = 52,
    this.fallbackScale = .84,
  });

  final String? photoUrl;
  final String name;

  /// Nom de famille, ou son initiale. Il n'entre plus dans les initiales,
  /// calculées sur le seul nom affiché pour être les mêmes sur tous les
  /// écrans (voir [avatarInitials]).
  final String? lastName;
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
  static const _avatarPalette = <List<Color>>[
    [Color(0xFF7C4DFF), Color(0xFF5E35B1)],
    [Color(0xFF2E86DE), Color(0xFF1B4F91)],
    [Color(0xFF17A589), Color(0xFF0E6B57)],
    [Color(0xFFE84393), Color(0xFFB61E74)],
    [Color(0xFF00A8E8), Color(0xFF006C93)],
    [Color(0xFF27AE60), Color(0xFF1E7A45)],
    [Color(0xFFE74C3C), Color(0xFF992D22)],
    [Color(0xFF00B2A9), Color(0xFF00807A)],
    [Color(0xFF8E44AD), Color(0xFF5E2C72)],
    [Color(0xFF546E7A), Color(0xFF37474F)],
  ];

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

  List<Color> get _avatarColors {
    final seed = widget.name.trim().toLowerCase();
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _avatarPalette[hash % _avatarPalette.length];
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
    final fallbackScale = widget.fallbackScale.clamp(.5, 1).toDouble();
    final fallbackSize = size * fallbackScale;
    // Type joueur : un visage unique habillé selon la tenue. Autre : la photo
    // reste entière. La couronne est gérée séparément par les écrans.
    // En contexte de match, la tenue choisie (ou son snapshot) prime ; dans
    // les autres écrans, afficher la première tenue activée du club.
    final original = widget.photoUrl?.trim();
    final hasPhoto = original != null && original.isNotEmpty;
    final url = _resolvedPhotoUrl;
    final showPhoto = hasPhoto && url != null;
    final visualSize = showPhoto || NouveauDesign.actif ? size : fallbackSize;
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
    if (NouveauDesign.actif) return const NuitSilhouette();
    final initials = avatarInitials(widget.name);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _avatarColors,
        ),
      ),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w400,
            fontSize: visualSize * 0.32,
            shadows: const [Shadow(color: Colors.black26, blurRadius: 2)],
          ),
        ),
      ),
    );
  }

  Widget _photo(String url, {required ClubKit kit}) {
    final image = _image(url, kit: kit);
    return NouveauDesign.actif &&
            PlayerPhotoMode.fromPhotoUrl(widget.photoUrl) ==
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
