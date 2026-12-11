import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_motion.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';

/// Les petits graphiques du récap : chaque statistique a sa forme, plutôt
/// qu'un chiffre seul sur fond vide.

/// Le fond translucide qui porte un graphique.
class WrappedPanel extends StatelessWidget {
  const WrappedPanel({super.key, required this.skin, required this.child});

  final WrappedSkin skin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: skin.text.withValues(alpha: .05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: skin.text.withValues(alpha: .10)),
      ),
      child: child,
    );
  }
}

/// Une rangée de pastilles : une par unité, jusqu'à [cap]. Au-delà, un « + »
/// le dit, plutôt qu'une rangée illisible.
class WrappedDots extends StatelessWidget {
  const WrappedDots({
    super.key,
    required this.count,
    required this.skin,
    this.icon,
    this.cap = 24,
    this.size = 26,
  });

  final int count;
  final WrappedSkin skin;
  final IconData? icon;
  final int cap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = math.min(count, cap);
    final reduced = wrappedReducedMotion(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < shown; i += 1)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduced ? 1 : 0, end: 1),
            duration:
                reduced ? Duration.zero : Duration(milliseconds: 260 + i * 35),
            curve: Curves.easeOutBack,
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(scale: t, child: child),
            ),
            child: icon == null
                ? Container(
                    width: size * .6,
                    height: size * .6,
                    margin: EdgeInsets.all(size * .2),
                    decoration: BoxDecoration(
                      color: skin.figure,
                      shape: BoxShape.circle,
                    ),
                  )
                : Icon(icon, size: size, color: skin.figure),
          ),
        if (count > cap)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              '+${count - cap}',
              style: WrappedType.title(skin.muted, size: size * .9),
            ),
          ),
      ],
    );
  }
}

/// La barre des résultats : victoires, nuls, défaites, à l'échelle.
class WrappedResultBar extends StatelessWidget {
  const WrappedResultBar({
    super.key,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.skin,
  });

  final int wins;
  final int draws;
  final int losses;
  final WrappedSkin skin;

  @override
  Widget build(BuildContext context) {
    final total = wins + draws + losses;
    if (total == 0) return const SizedBox.shrink();
    final reduced = wrappedReducedMotion(context);
    final parts = <(int, Color)>[
      (wins, skin.figure),
      (draws, skin.muted),
      (losses, skin.text.withValues(alpha: .22)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 3.0;
        final shown = parts.where((p) => p.$1 > 0).toList();
        final room = constraints.maxWidth - gap * (shown.length - 1);
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: reduced ? 1 : 0, end: 1),
          duration: reduced ? Duration.zero : const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => Row(
            children: [
              for (var i = 0; i < shown.length; i += 1) ...[
                if (i > 0) const SizedBox(width: gap),
                Container(
                  width: room * shown[i].$1 / total * t,
                  height: 18,
                  decoration: BoxDecoration(
                    color: shown[i].$2,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Un anneau qui se remplit : part de victoires, bons pronostics…
class WrappedRing extends StatelessWidget {
  const WrappedRing({
    super.key,
    required this.fraction,
    required this.skin,
    required this.label,
    this.caption,
    this.size = 150,
  });

  final double fraction;
  final WrappedSkin skin;
  final String label;
  final String? caption;
  final double size;

  @override
  Widget build(BuildContext context) {
    final reduced = wrappedReducedMotion(context);
    final ring = TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 1200),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
            fraction: fraction.clamp(0.0, 1.0) * t,
            track: skin.text.withValues(alpha: .12),
            color: skin.figure,
          ),
          child: Center(
            child: Text(
              label,
              style: WrappedType.title(skin.text, size: size * .27),
            ),
          ),
        ),
      ),
    );
    if (caption == null) return ring;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ring,
        const SizedBox(height: 10),
        Text(
          caption!.toUpperCase(),
          style: WrappedType.label(skin.muted, size: 13),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fraction,
    required this.track,
    required this.color,
  });

  final double fraction;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .09;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    if (fraction > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        base..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}

/// Ta place dans le groupe : un point par joueur, le tien en grand.
class WrappedRankTrack extends StatelessWidget {
  const WrappedRankTrack({
    super.key,
    required this.rank,
    required this.total,
    required this.skin,
  });

  final int rank;
  final int total;
  final WrappedSkin skin;

  @override
  Widget build(BuildContext context) {
    final count = total.clamp(2, 40);
    final mine = rank.clamp(1, count);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 1; i <= count; i += 1)
          Expanded(
            child: Center(
              child: Container(
                width: i == mine ? 14 : 6,
                height: i == mine ? 14 : 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == mine
                      ? skin.figure
                      : skin.text.withValues(alpha: i < mine ? .5 : .16),
                  boxShadow: i == mine
                      ? [
                          BoxShadow(
                            color: skin.figure.withValues(alpha: .6),
                            blurRadius: 10,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Un joueur représenté par ses initiales dans un cercle.
class WrappedAvatar extends StatelessWidget {
  const WrappedAvatar({
    super.key,
    required this.name,
    required this.skin,
    this.size = 84,
    this.filled = false,
  });

  final String name;
  final WrappedSkin skin;
  final double size;
  final bool filled;

  static String initials(String name) {
    final parts =
        name.split(RegExp(r'[\s.]+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? skin.figure : skin.text.withValues(alpha: .08),
        border: Border.all(color: skin.figure, width: 2),
      ),
      child: Text(
        initials(name),
        style: WrappedType.title(
          filled ? skin.badgeText : skin.text,
          size: size * .38,
        ),
      ),
    );
  }
}
