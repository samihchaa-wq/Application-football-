import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/widgets/sticky_header_table.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/badge_display_scope.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const nameWithBadgesGap = 10.0;
const statisticsBadgeSize = 46.0;
const nameWithBadgesMinimumSize = statisticsBadgeSize;

/// Affiche le nom seul partout, sauf sous une [BadgeDisplayScope] active — le
/// module Statistiques — où les badges arborés sont affichés à droite du nom.
class NameWithBadges extends ConsumerWidget {
  const NameWithBadges({
    super.key,
    required this.profileId,
    required this.name,
    this.style,
    this.badgeSize,
    this.alignBadgesEnd = false,
  });

  final String? profileId;
  final String name;
  final TextStyle? style;
  final double? badgeSize;

  /// Pousse les badges contre le bord droit de l'espace disponible, pour
  /// qu'ils soient alignés en colonne d'une ligne à l'autre.
  final bool alignBadgesEnd;

  TextStyle _resolvedStyle(BuildContext context) {
    final base = pfTableCellTextStyle(
      context,
      fontWeight: FontWeight.w400,
    );
    return style == null ? base : base.merge(style);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolved = _resolvedStyle(context);
    final nameText = Text(
      capitalizePersonName(name),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: resolved,
    );

    if (!BadgeDisplayScope.of(context) || profileId == null) return nameText;

    final asyncBadges = ref.watch(statisticsBadgeEmblemsProvider);
    final badges = asyncBadges.asData?.value[profileId] ??
        const <StatisticsBadgeEmblemData>[];
    if (badges.isEmpty) return nameText;

    final requested =
        badgeSize ?? (resolved.fontSize ?? pfTableCellFontSize) * 1.35;
    final emblemSize = requested < nameWithBadgesMinimumSize
        ? nameWithBadgesMinimumSize
        : requested;

    return Row(
      mainAxisSize: alignBadgesEnd ? MainAxisSize.max : MainAxisSize.min,
      children: [
        alignBadgesEnd ? Expanded(child: nameText) : Flexible(child: nameText),
        for (final badge in badges.take(1)) ...[
          const SizedBox(width: nameWithBadgesGap),
          _BadgeChip(badge: badge, size: emblemSize),
        ],
      ],
    );
  }
}

/// Nouveau design : le badge porté par un joueur, seul. Rien s'il n'en a pas.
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
