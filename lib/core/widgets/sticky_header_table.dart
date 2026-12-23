import 'dart:math' as math;

import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

const pfTableMinWidth = 620.0;

/// Largeur de la colonne figée « Joueur ». Assez large pour un nom lisible
/// à côté de deux emblèmes : c'est elle qui décale d'autant la première
/// colonne de statistiques.
const pfTablePinnedWidth = 216.0;

const pfTableHeaderFontSize = 11.5;
const pfTableCellFontSize = 13.5;
const pfTableRankFontSize = 12.5;
const pfTablePinnedHeaderPadding = EdgeInsets.fromLTRB(6, 12, 4, 12);
const pfTableScrollableHeaderPadding = EdgeInsets.fromLTRB(8, 12, 16, 12);

/// Marge verticale réduite côté colonne figée : la hauteur des lignes reste
/// donnée par les cellules de stats, mais un emblème peut occuper toute la
/// hauteur au lieu d'être bridé par 17 px de vide en haut et en bas.
///
/// À gauche, 2 px seulement : le rang colle au bord du tableau, et la place
/// gagnée revient aux emblèmes.
const pfTablePinnedRowPadding = EdgeInsets.fromLTRB(2, 8, 4, 8);

const pfTableScrollableRowPadding = EdgeInsets.fromLTRB(8, 17, 16, 17);
const pfTableRankWidth = 18.0;
const pfTableRankGap = 6.0;

TextStyle pfTableHeaderTextStyle(BuildContext context, {Color? color}) {
  return TextStyle(
    color: color ?? AppTheme.textPrimary,
    fontSize: pfTableHeaderFontSize,
    fontWeight: FontWeight.w400,
    letterSpacing: .55,
    height: 1,
  );
}

TextStyle pfTableCellTextStyle(
  BuildContext context, {
  Color? color,
  FontWeight fontWeight = FontWeight.w400,
}) {
  return TextStyle(
    color: color ?? Theme.of(context).colorScheme.onSurface,
    fontSize: pfTableCellFontSize,
    fontWeight: fontWeight,
    height: 1.15,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

TextStyle pfTableRankTextStyle(BuildContext context, {Color? color}) {
  return TextStyle(
    color: color ?? AppTheme.textFaint,
    fontSize: pfTableRankFontSize,
    fontWeight: FontWeight.w400,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// Nombre maximal de caractères d'un nom pris en compte pour la largeur de la
/// colonne « Joueur » : au-delà, le nom est coupé avec « … ».
const pfTableMaxNameChars = 14;

String _clipName(String name, int maxChars) {
  final chars = name.characters;
  if (chars.length <= maxChars) return name;
  return '${chars.take(maxChars - 1)}…';
}

/// Calcule la largeur minimale de la colonne figée pour garder le nom le plus
/// large entièrement visible, avec son éventuel élément placé à droite.
///
/// Le calcul reprend exactement les marges de la ligne et la place du rang.
/// Il tient aussi compte de la typographie réellement héritée par [Text]
/// (famille de police, letter-spacing, fallback), du facteur d'échelle de
/// texte de l'appareil, puis arrondit au pixel supérieur pour éviter une
/// ellipse due aux sous-pixels.
double pfTablePinnedWidthForNames(
  BuildContext context,
  Iterable<String> names, {
  double trailingWidth = 0,
  double trailingGap = 0,
  int maxNameChars = pfTableMaxNameChars,
}) {
  assert(trailingWidth >= 0);
  assert(trailingGap >= 0);

  // Un Text(style: ...) fusionne implicitement son style avec le
  // DefaultTextStyle du contexte. Le TextPainter utilisé pour mesurer la
  // colonne doit faire exactement la même chose, sinon la largeur peut être
  // sous-estimée sur iOS/Web (notamment à cause de la police/letter-spacing).
  final style = DefaultTextStyle.of(context).style.merge(
        pfTableCellTextStyle(
          context,
          fontWeight: FontWeight.w400,
        ),
      );
  final textDirection = Directionality.of(context);
  final textScaler = MediaQuery.textScalerOf(context);
  final locale = Localizations.maybeLocaleOf(context);
  var widestName = 0.0;

  for (final name in names) {
    final painter = TextPainter(
      text: TextSpan(text: _clipName(name, maxNameChars), style: style),
      maxLines: 1,
      textDirection: textDirection,
      textScaler: textScaler,
      locale: locale,
    )..layout();
    widestName = math.max(widestName, painter.width);
  }

  final trailing = trailingWidth == 0 ? 0.0 : trailingGap + trailingWidth;
  final required = pfTablePinnedRowPadding.left +
      pfTableRankWidth +
      pfTableRankGap +
      widestName +
      trailing +
      pfTablePinnedRowPadding.right;
  return required.ceilToDouble();
}

/// Le rang d'une ligne, calé à droite dans une case juste assez large pour
/// deux chiffres, puis un écart franc avant le nom. Si le texte est agrandi
/// par l'appareil, le nombre rétrécit plutôt que de passer à la ligne.
///
/// Aligné à gauche, un rang à un chiffre laissait derrière lui un trou aussi
/// large que le chiffre manquant, et le nom ne démarrait jamais au même
/// endroit d'une ligne à l'autre.
class PfTableRankCell extends StatelessWidget {
  const PfTableRankCell({required this.rank, this.color, super.key});

  /// `null` : pas de rang (valeur à zéro), affiché « – ».
  final int? rank;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: pfTableRankGap),
      child: SizedBox(
        width: pfTableRankWidth,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            '${rank ?? '–'}',
            maxLines: 1,
            textAlign: TextAlign.end,
            style: pfTableRankTextStyle(context, color: color),
          ),
        ),
      ),
    );
  }
}

/// Une ligne du tableau, scindée entre la cellule figée (rang + nom), qui
/// reste toujours visible à gauche, et les cellules de stats qui défilent
/// horizontalement avec l'en-tête.
class StickyTableRow {
  const StickyTableRow({required this.pinned, required this.scrollable});

  final Widget pinned;
  final Widget scrollable;
}

/// Synchronise plusieurs [ScrollController] horizontaux entre eux : glisser
/// l'un d'eux fait défiler tous les autres du même mouvement. Nécessaire ici
/// car l'en-tête et chaque ligne ont leur propre zone de défilement (pour
/// que la colonne figée n'en fasse pas partie), mais doivent bouger ensemble.
class _ScrollLinkGroup {
  double _offset = 0;
  final Set<ScrollController> _controllers = {};
  bool _isSyncing = false;

  ScrollController createController() {
    final controller = ScrollController(initialScrollOffset: _offset);
    controller.addListener(() => _handleScroll(controller));
    _controllers.add(controller);
    return controller;
  }

  void disposeController(ScrollController controller) {
    _controllers.remove(controller);
    controller.dispose();
  }

  void _handleScroll(ScrollController source) {
    if (_isSyncing || !source.hasClients) return;
    _offset = source.offset;
    _isSyncing = true;
    for (final controller in _controllers) {
      if (controller != source &&
          controller.hasClients &&
          controller.offset != _offset) {
        controller.jumpTo(_offset);
      }
    }
    _isSyncing = false;
  }
}

/// Cartouche de tableau dont la ligne d'en-tête reste fixe en haut pendant que
/// les lignes défilent en dessous, et dont la colonne "Joueur" reste figée à
/// gauche pendant que les colonnes de stats défilent horizontalement.
/// Occupe toute la hauteur disponible : à placer dans un parent à hauteur
/// bornée (Expanded, SizedBox…).
class StickyHeaderTableCard extends StatefulWidget {
  const StickyHeaderTableCard({
    required this.pinnedHeader,
    required this.scrollableHeader,
    required this.rows,
    this.onRefresh,
    this.minWidth = pfTableMinWidth,
    this.pinnedWidth = pfTablePinnedWidth,
    this.controller,
    super.key,
  });

  final Widget pinnedHeader;
  final Widget scrollableHeader;
  final List<StickyTableRow> rows;
  final Future<void> Function()? onRefresh;

  /// Défilement vertical des lignes, pour amener une ligne précise à l'écran.
  final ScrollController? controller;
  final double minWidth;
  final double pinnedWidth;

  @override
  State<StickyHeaderTableCard> createState() => _StickyHeaderTableCardState();
}

class _StickyHeaderTableCardState extends State<StickyHeaderTableCard> {
  final _ScrollLinkGroup _group = _ScrollLinkGroup();
  late final ScrollController _headerController = _group.createController();

  @override
  void dispose() {
    _group.disposeController(_headerController);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: AppTheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        side: BorderSide(color: AppTheme.outline.withValues(alpha: .24)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth = math.max(
            0.0,
            math.max(constraints.maxWidth, widget.minWidth) -
                widget.pinnedWidth,
          );

          Widget list = ListView.builder(
            controller: widget.controller,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 6),
            itemCount: widget.rows.length,
            itemBuilder: (context, index) {
              final row = widget.rows[index];
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: index.isEven
                      ? Colors.transparent
                      : AppTheme.surfaceHigh.withValues(alpha: .40),
                  border: Border(
                    bottom: BorderSide(
                      color: AppTheme.outline.withValues(alpha: .16),
                    ),
                  ),
                ),
                child: _PinnedScrollableRow(
                  pinnedWidth: widget.pinnedWidth,
                  contentWidth: contentWidth,
                  group: _group,
                  pinned: row.pinned,
                  scrollable: row.scrollable,
                ),
              );
            },
          );
          if (widget.onRefresh != null) {
            list = RefreshIndicator(onRefresh: widget.onRefresh!, child: list);
          }

          final overflowsSideways =
              widget.pinnedWidth + contentWidth > constraints.maxWidth + 1;
          final table = SizedBox(
            height: constraints.maxHeight,
            child: Column(
              children: [
                ColoredBox(
                  color: AppTheme.surfaceHigh,
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: widget.pinnedWidth,
                          child: widget.pinnedHeader,
                        ),
                        Container(
                          width: 1,
                          color: AppTheme.outline.withValues(alpha: .22),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            controller: _headerController,
                            physics: const ClampingScrollPhysics(),
                            child: SizedBox(
                              width: contentWidth,
                              child: widget.scrollableHeader,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  color: AppTheme.outline.withValues(alpha: .22),
                ),
                Expanded(child: list),
              ],
            ),
          );

          // Colonnes cachées à droite : un dégradé + une flèche au bord le
          // disent, tant qu'il reste quelque chose à découvrir en glissant.
          // Le tableau reste toujours au même endroit dans l'arbre : s'il
          // changeait de place au passage large ↔ étroit, l'en-tête serait
          // branché deux fois sur son défilement et l'écran plantait.
          return Stack(
            children: [
              table,
              if (overflowsSideways)
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: 34,
                  child: ListenableBuilder(
                    listenable: _headerController,
                    builder: (context, _) {
                      final position = _headerController.hasClients
                          ? _headerController.position
                          : null;
                      // Avant la première mise en page, la longueur du défilement
                      // n'est pas connue : on affiche l'indice par défaut.
                      final more = position == null ||
                          !position.hasContentDimensions ||
                          position.pixels < position.maxScrollExtent - 1;
                      return IgnorePointer(
                        child: AnimatedOpacity(
                          key: const ValueKey('table-scroll-hint'),
                          duration: const Duration(milliseconds: 160),
                          opacity: more ? 1 : 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  AppTheme.surface.withValues(alpha: 0),
                                  AppTheme.surface.withValues(alpha: .92),
                                ],
                              ),
                            ),
                            child: const Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: EdgeInsets.only(right: 2),
                                child: Icon(
                                  Icons.chevron_right,
                                  size: 20,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PinnedScrollableRow extends StatefulWidget {
  const _PinnedScrollableRow({
    required this.pinnedWidth,
    required this.contentWidth,
    required this.group,
    required this.pinned,
    required this.scrollable,
  });

  final double pinnedWidth;
  final double contentWidth;
  final _ScrollLinkGroup group;
  final Widget pinned;
  final Widget scrollable;

  @override
  State<_PinnedScrollableRow> createState() => _PinnedScrollableRowState();
}

class _PinnedScrollableRowState extends State<_PinnedScrollableRow> {
  late final ScrollController _controller = widget.group.createController();

  @override
  void dispose() {
    widget.group.disposeController(_controller);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: widget.pinnedWidth, child: widget.pinned),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              controller: _controller,
              physics: const ClampingScrollPhysics(),
              child: SizedBox(
                width: widget.contentWidth,
                // Une seule ligne : la hauteur se calcule sur la largeur
                // visible, plus étroite, où « 352 » passait à la ligne et
                // rendait la rangée plus haute que les autres.
                child: DefaultTextStyle.merge(
                  maxLines: 1,
                  softWrap: false,
                  child: widget.scrollable,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cellule d'en-tête cliquable : un appui trie le tableau selon cette colonne
/// (et inverse le sens si la colonne est déjà active). La colonne triée est
/// signalée par la couleur de son libellé, sans flèche ; le sens de tri reste
/// annoncé aux lecteurs d'écran. Sans [flex], la cellule prend toute
/// la place de son parent (utile pour la colonne figée, hors d'un Row à
/// flex) ; avec [flex], elle se comporte comme un `Expanded` classique.
class SortableHeaderCell extends StatelessWidget {
  const SortableHeaderCell({
    required this.label,
    required this.active,
    required this.descending,
    required this.onTap,
    this.flex,
    this.align = TextAlign.center,
    this.style,
    this.tooltip,
    super.key,
  });

  final String label;

  /// Nom complet d'une colonne abrégée (« J » → « Matchs joués ») : affiché
  /// au survol ou à l'appui long, et lu par les lecteurs d'écran.
  final String? tooltip;
  final int? flex;
  final bool active;
  final bool descending;
  final VoidCallback onTap;
  final TextAlign align;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final mainAxis = switch (align) {
      TextAlign.start || TextAlign.left => MainAxisAlignment.start,
      TextAlign.end || TextAlign.right => MainAxisAlignment.end,
      _ => MainAxisAlignment.center,
    };

    final content = Row(
      mainAxisAlignment: mainAxis,
      children: [
        Flexible(
          // Petit écran : le titre rétrécit au lieu d'être coupé (« Pro… »).
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: style?.copyWith(
                // Colonne triée : le rouge de l'appli (comme les onglets), plus l'orange.
                color: active ? AppTheme.primaryBright : style?.color,
              ),
              textAlign: align,
            ),
          ),
        ),
      ],
    );

    // Les en-têtes de tri sont l'interaction principale de l'écran
    // Statistiques : avec 4 px de marge verticale ils ne faisaient que 21 px
    // de haut, loin des 44 px minimum d'une cible tactile.
    final cell = Semantics(
      value: active ? (descending ? 'tri décroissant' : 'tri croissant') : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Center(widthFactor: 1, child: content),
          ),
        ),
      ),
    );

    final message = tooltip;
    final described =
        message == null ? cell : Tooltip(message: message, child: cell);

    final flexValue = flex;
    if (flexValue == null) return described;
    return Expanded(flex: flexValue, child: described);
  }
}
