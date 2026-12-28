import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Le badge porté par un joueur, seul. Rien s'il n'en a pas.
class BadgeDuJoueur extends ConsumerWidget {
  const BadgeDuJoueur({
    required this.profileId,
    required this.hauteur,
    super.key,
  });

  final String? profileId;
  final double hauteur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badge = ref
        .watch(statisticsBadgeEmblemsProvider)
        .asData
        ?.value[profileId]
        ?.firstOrNull;
    if (badge == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: _BadgeChip(
        badge: badge,
        size: hauteur / badgeEmblemHeightRatio(hasStar: badge.hasStar),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({required this.badge, required this.size});

  final StatisticsBadgeEmblemData badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    const render = 96.0;
    // La hauteur réservée colle exactement à celle de l'emblème : aucune bande
    // vide au-dessus ou en dessous ne vient rogner sa taille dans la ligne.
    final ratio = badgeEmblemHeightRatio(hasStar: badge.hasStar);
    return SizedBox(
      width: size,
      height: size * ratio,
      child: FittedBox(
        fit: BoxFit.contain,
        clipBehavior: Clip.none,
        child: BadgeEmblem(
          emoji: badge.emoji,
          imageUrl: badge.imageUrl,
          color: badge.color,
          baremeLabel: badge.valueLabel,
          descriptor: badge.descriptor,
          showStar: badge.hasStar,
          starCount: badge.stars,
          size: render,
        ),
      ),
    );
  }
}
