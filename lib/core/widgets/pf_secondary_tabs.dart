import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Barre de sous-onglets uniforme utilisée dans le module Stats.
///
/// Centralise les dimensions, les espacements et la typographie afin que les
/// sous-familles de Prono, Joueur et Équipe restent parfaitement alignées.
class PfSecondaryTabs<T> extends StatelessWidget {
  const PfSecondaryTabs({
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
    this.padding,
    this.subtle = false,
    super.key,
  });

  /// Second niveau de filtre : sélection en contour teinté plutôt qu'en aplat
  /// plein, pour qu'on distingue les deux rangées d'onglets l'une de l'autre.
  final bool subtle;

  // 44 px : taille minimale conseillée pour un doigt (36 px faisait rater
  // des appuis). Reste plus bas que les onglets principaux.
  static const double height = 44;

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>> onSelectionChanged;

  /// Marges autour de la barre ; par défaut celles des sous-onglets.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return Padding(
        padding: padding ??
            const EdgeInsets.fromLTRB(
              NuitMesures.espace,
              0,
              NuitMesures.espace,
              NuitMesures.espace,
            ),
        child: NuitOnglets<T>.libre(
          choix: [
            for (final s in segments)
              (s.value, s.label ?? s.icon ?? const SizedBox.shrink()),
          ],
          valeur: selected.firstOrNull,
          onChange: (v) => onSelectionChanged({v}),
          dedans: subtle,
        ),
      );
    }
    return Padding(
      padding: padding ??
          const EdgeInsets.fromLTRB(
            AppSpacing.screenGutter,
            2,
            AppSpacing.screenGutter,
            AppSpacing.sectionGap,
          ),
      child: Row(
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.contentGap),
            Expanded(
                child: _Pill(
              segment: segments[i],
              isSelected: selected.contains(segments[i].value),
              subtle: subtle,
              onTap: () => onSelectionChanged({segments[i].value}),
            )),
          ],
        ],
      ),
    );
  }
}

/// Une bulle (forme arrondie) : même style que les boutons du reste de l'appli.
class _Pill<T> extends StatelessWidget {
  const _Pill({
    required this.segment,
    required this.isSelected,
    required this.onTap,
    this.subtle = false,
  });

  final bool subtle;

  final ButtonSegment<T> segment;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Sélection nettement lisible : texte blanc sur rouge plein (comme la barre
    // du bas), au lieu de rose sur bordeaux sombre.
    // L'accent change d'un club à l'autre : si le fond est clair, le texte passe
    // en sombre pour rester lisible.
    final color = subtle && isSelected
        ? AppTheme.primaryBright
        : !isSelected ||
                ThemeData.estimateBrightnessForColor(AppTheme.primary) ==
                    Brightness.dark
            ? AppTheme.textPrimary
            : AppTheme.background;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected
            ? (subtle
                ? AppTheme.primary.withValues(alpha: .16)
                : AppTheme.primary)
            : AppTheme.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: isSelected
                ? AppTheme.primary
                : AppTheme.outline.withValues(alpha: .28),
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: PfSecondaryTabs.height,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: 14,
                  height: 1,
                  fontWeight: FontWeight.w400,
                  color: color,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (segment.icon != null) ...[
                      IconTheme.merge(
                        data: IconThemeData(color: color, size: 18),
                        child: segment.icon!,
                      ),
                      const SizedBox(width: 6),
                    ],
                    // Texte agrandi : le mot rétrécit au lieu d'être coupé.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: segment.label ?? const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
