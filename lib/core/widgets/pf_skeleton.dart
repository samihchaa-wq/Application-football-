import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:flutter/material.dart';

/// Squelette de chargement : blocs gris fixes (sans animation) qui reprennent
/// la forme du contenu attendu. Affiché seulement après 400 ms, pour ne pas
/// clignoter quand les données arrivent vite.
class PfSkeleton extends StatelessWidget {
  const PfSkeleton({super.key, required Widget this.child})
      : itemCount = 0,
        itemHeight = 0,
        spacing = 0,
        radius = 0;

  const PfSkeleton.list({
    super.key,
    this.itemCount = 4,
    this.itemHeight = 96,
    this.spacing = 12,
  })  : child = null,
        radius = 16;

  const PfSkeleton.rows({super.key, this.itemCount = 6})
      : child = null,
        itemHeight = 52,
        spacing = 10,
        radius = 12;

  final Widget? child;
  final int itemCount;
  final double itemHeight;
  final double spacing;
  final double radius;

  @override
  Widget build(BuildContext context) => PfDelayedReveal(
        child: Semantics(
          label: 'Chargement en cours',
          liveRegion: true,
          child: ExcludeSemantics(
            child: child ??
                _SkeletonBlocks(
                  itemCount: itemCount,
                  itemHeight: itemHeight,
                  spacing: spacing,
                  radius: radius,
                ),
          ),
        ),
      );
}

class _SkeletonBlocks extends StatelessWidget {
  const _SkeletonBlocks({
    required this.itemCount,
    required this.itemHeight,
    required this.spacing,
    required this.radius,
  });

  final int itemCount;
  final double itemHeight;
  final double spacing;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08);
    // Coupé en bas d'un petit écran au lieu de déborder.
    return SingleChildScrollView(
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < itemCount; i++) ...[
            if (i > 0) SizedBox(height: spacing),
            Container(
              height: itemHeight,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
