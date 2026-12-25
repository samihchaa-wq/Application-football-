import 'dart:math' as math;

import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/equal_height_column.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/domain/badge_admin_access.dart';
import 'package:petit_filet/features/badges/data/featured_badges_repository.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/badge_detail_sheet.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem_body.dart';
import 'package:petit_filet/features/badges/presentation/badge_nuit.dart';
import 'package:petit_filet/features/badges/presentation/locked_badge_emblem.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'armoire_nuit.dart';

/// Armoire à badges : Validés · En cours · À débloquer.
class ArmoirePage extends ConsumerWidget {
  const ArmoirePage({super.key});

  Future<void> _toggleFeatured(
    BuildContext context,
    WidgetRef ref,
    String code,
    bool nowFeatured,
  ) async {
    try {
      await ref
          .read(featuredBadgesRepositoryProvider)
          .setFeatured(code, nowFeatured);
      ref.invalidate(myFeaturedCodesProvider);
      ref.invalidate(featuredBadgesProvider);
      // Badges affichés à côté des prénoms (classements, statistiques).
      ref.invalidate(statisticsBadgeEmblemsProvider);
      if (NouveauDesign.actif && context.mounted) {
        nuitMot(
          context,
          nowFeatured
              ? 'Ce badge est affiché à côté de ton nom.'
              : 'Ce badge n’est plus affiché à côté de ton nom.',
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(humanizeError(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final armoireAsync = ref.watch(myArmoireProvider);
    final featured = ref
        .watch(myFeaturedCodesProvider)
        .maybeWhen(data: (codes) => codes, orElse: () => const <String>{});
    final hasBadgeAdminAccess = ref.watch(canManageBadgesProvider);
    Future<void> refresh() async {
      ref.invalidate(badgeHoldersProvider);
      ref.invalidate(myArmoireProvider);
      ref.invalidate(myFeaturedCodesProvider);
      await ref.read(myArmoireProvider.future);
    }

    if (NouveauDesign.actif) {
      return NotificationSeenMarker(
        kinds: const ['badge_unlocked'],
        child: _ArmoireNuit(
          armoire: armoireAsync,
          portes: featured,
          responsable: hasBadgeAdminAccess,
          surPorte: (code, nowFeatured) =>
              _toggleFeatured(context, ref, code, nowFeatured),
          surVu: (badge) => _markSeen(ref, badge),
          relit: refresh,
        ),
      );
    }

    return NotificationSeenMarker(
      kinds: const ['badge_unlocked'],
      child: Scaffold(
        appBar: PfAppBar(
          title: const Text('Armoire à badges'),
          actions: [
            if (hasBadgeAdminAccess)
              IconButton(
                tooltip: 'Gérer les badges',
                icon: const Icon(Icons.admin_panel_settings_outlined),
                onPressed: () => context.push('/admin/badges'),
              ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: refresh,
          child: armoireAsync.when(
            loading: () => const Center(child: PfProgressIndicator()),
            error: (e, _) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: PfEmptyState(
                    icon: Icons.error_outlined,
                    title: 'Collection indisponible',
                    message: humanizeError(e),
                  ),
                ),
              ],
            ),
            data: (armoire) {
              final unlocked = armoire.unlocked;
              final ballonDor = armoire.ballonDor;
              final toDiscover = armoire.toDiscover;
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  if (armoire.validated.isEmpty &&
                      armoire.inProgress.isEmpty &&
                      armoire.locked.isEmpty)
                    const Card(
                      child: PfEmptyState(
                        icon: Icons.emoji_events_outlined,
                        title: 'Ta collection est vide',
                        message: 'Joue des matchs pour en décrocher.',
                      ),
                    ),
                  if (unlocked.isNotEmpty) ...[
                    _SectionTitle(
                      title: 'Débloqués',
                      count: unlocked.length,
                    ),
                    const SizedBox(height: 14),
                    _BadgeGrid(
                      badges: unlocked,
                      featuredCodes: featured,
                      onToggleFeatured: (code, nowFeatured) =>
                          _toggleFeatured(context, ref, code, nowFeatured),
                    ),
                    const SizedBox(height: 28),
                  ],
                  if (ballonDor.isNotEmpty) ...[
                    _SectionTitle(
                      title: 'Ballon d’or',
                      count: ballonDor.length,
                    ),
                    const SizedBox(height: 14),
                    _BadgeGrid(
                      badges: ballonDor,
                      featuredCodes: featured,
                      onToggleFeatured: (code, nowFeatured) =>
                          _toggleFeatured(context, ref, code, nowFeatured),
                    ),
                    const SizedBox(height: 28),
                  ],
                  if (armoire.inProgress.isNotEmpty) ...[
                    _SectionTitle(
                      title: 'En progression',
                      count: armoire.inProgress.length,
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final emblemSize = _inProgressEmblemSize(
                          context,
                          armoire.inProgress,
                          constraints.maxWidth,
                        );
                        return EqualHeightColumn(
                          spacing: 10,
                          children: [
                            for (final b in armoire.inProgress)
                              _InProgressTile(badge: b, emblemSize: emblemSize),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 30),
                  ],
                  if (toDiscover.isNotEmpty) ...[
                    _SectionTitle(
                      title: 'Badges mystères',
                      count: toDiscover.length,
                    ),
                    const SizedBox(height: 14),
                    _BadgeGrid(
                      badges: toDiscover,
                      discover: true,
                      featuredCodes: featured,
                      onToggleFeatured: (code, nowFeatured) =>
                          _toggleFeatured(context, ref, code, nowFeatured),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.count,
  });

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w400),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppTheme.surfaceHigh,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppTheme.outline.withValues(alpha: .46)),
          ),
          child: Text(
            '$count',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w400,
                  color: AppTheme.textSecondary,
                ),
          ),
        ),
      ],
    );
  }
}

class _BadgeGrid extends StatelessWidget {
  const _BadgeGrid({
    required this.badges,
    this.discover = false,
    this.featuredCodes,
    this.onToggleFeatured,
  });

  final List<ArmoireBadge> badges;

  /// Grille « Badges mystères » : les badges que personne n'a encore gagnés
  /// restent masqués, ceux déjà gagnés par un membre du club apparaissent en
  /// noir et blanc, et les mystères gagnés n'affichent que leur emblème, sans
  /// nom.
  final bool discover;
  final Set<String>? featuredCodes;
  final void Function(String code, bool nowFeatured)? onToggleFeatured;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: _gridSpacing,
      runSpacing: 14,
      children: [
        for (final b in badges)
          _BadgeTile(
            badge: b,
            locked: b.state == BadgeState.locked,
            showName: !discover,
            featured: featuredCodes?.contains(b.def.code) ?? false,
            onToggleFeatured: onToggleFeatured,
          ),
      ],
    );
  }
}

/// Cinq badges par ligne dans les grilles de l'armoire.
const _gridColumns = 5;
const _gridSpacing = 8.0;

void _markSeen(WidgetRef ref, ArmoireBadge badge) {
  final uid = ref.read(supabaseClientProvider).auth.currentUser?.id;
  if (uid == null) return;
  ref.read(badgeRepositoryProvider).markBadgeSeen(uid, badge.def.code);
  ref.invalidate(myArmoireProvider);
}

String? badgeValueLabel(ArmoireBadge badge) =>
    baremeLabelFor(badge.def.metric, badge.displayValue);

class _BadgeTile extends ConsumerWidget {
  const _BadgeTile({
    required this.badge,
    this.locked = false,
    this.showName = true,
    this.featured = false,
    this.onToggleFeatured,
  });

  final ArmoireBadge badge;
  final bool locked;
  final bool showName;
  final bool featured;
  final void Function(String code, bool nowFeatured)? onToggleFeatured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tile = (MediaQuery.of(context).size.width -
            32 -
            (_gridColumns - 1) * _gridSpacing) /
        _gridColumns;
    final emblem = tile < 87 ? tile : 87.0;

    if (locked && badge.knownToClub) {
      // Déjà gagné par quelqu'un du club : on le montre, en noir et blanc
      // et sous cadenas, et on peut l'ouvrir pour lire sa condition.
      return SizedBox(
        width: tile,
        child: InkWell(
          onTap: () => showBadgeDetailSheet(
            context,
            badge.def,
            owned: false,
            showLadder: false,
            showHolders: true,
          ),
          child: LockedBadgeEmblem(
            size: emblem,
            emblem: BadgeEmblem(
              emoji: badge.def.emoji,
              imageUrl: badge.def.imageUrl,
              color: badge.def.color,
              baremeLabel: baremeLabelFor(
                badge.def.metric,
                badge.def.threshold,
              ),
              descriptor: badgeDescriptorFor(
                code: badge.def.code,
                metric: badge.def.metric,
                category: badge.def.category,
                name: badge.def.name,
              ),
              showStar: badge.def.hasStar,
              size: emblem,
            ),
          ),
        ),
      );
    }

    if (locked) {
      return SizedBox(
        width: tile,
        child: Column(
          children: [
            // Même silhouette qu'un vrai badge (carte haute aux coins
            // arrondis), pour que les mystères révélés s'alignent dessus.
            Container(
              height: emblem * badgeEmblemHeightRatio(),
              width: emblem,
              decoration: BoxDecoration(
                color: AppTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(emblem * .16),
                border: Border.all(
                  color: AppTheme.outline.withValues(alpha: .38),
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.lock_outlined,
                color: AppTheme.textFaint,
                size: 22,
              ),
            ),
            const SizedBox(height: 7),
            WordSafeText(
              'Mystère',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppTheme.textFaint,
                    fontWeight: FontWeight.w400,
                  ),
            ),
          ],
        ),
      );
    }

    final canFeature = onToggleFeatured != null;
    final valueLabel = badgeValueLabel(badge);
    return SizedBox(
      width: tile,
      child: Column(
        children: [
          InkWell(
            onTap: () {
              if (badge.isNew) _markSeen(ref, badge);
              showBadgeDetailSheet(
                context,
                badge.def,
                wonYear: badge.wonYear,
                isFeatured: featured,
                showLadder: false,
                showHolders: true,
                onToggleFeatured: canFeature
                    ? () => onToggleFeatured!(badge.def.code, !featured)
                    : null,
              );
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                BadgeEmblem(
                  emoji: badge.def.emoji,
                  imageUrl: badge.def.imageUrl,
                  color: badge.def.color,
                  baremeLabel: valueLabel,
                  descriptor: badgeDescriptorFor(
                    code: badge.def.code,
                    metric: badge.def.metric,
                    category: badge.def.category,
                    name: badge.def.name,
                    year: badge.wonYear,
                  ),
                  showStar: badge.def.hasStar,
                  starCount: badge.stars,
                  size: emblem,
                ),
                if (badge.isNew)
                  Positioned(
                    top: -2,
                    left: -2,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: AppTheme.accent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.background,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                if (featured)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppTheme.reward,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.background,
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.star_rounded,
                        size: 12,
                        color: AppTheme.background,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (showName) ...[
            const SizedBox(height: 7),
            // Petit écran : la police rapetisse plutôt que de couper un mot
            // en deux (« Compétite / ur »).
            WordSafeText(
              badge.def.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w400,
                    height: 1.15,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

// Mise en page d'une carte « En progression » : marges intérieures, espace
// entre l'emblème et le texte, puis place du chevron à droite.
const _tilePadding = 14.0;
const _tileBorder = 1.0;
const _emblemGap = 14.0;
const _chevronSpace = 8.0 + 24.0;
const _nameGap = 3.0;
const _progressGap = 10.0;

/// Au-delà, l'emblème prenait la place du texte, qui devenait plus haut, ce
/// qui agrandissait encore l'emblème : il finissait par remplir la carte.
const _maxInProgressEmblem = 88.0;

/// Une description très longue est coupée ici ; elle se lit en entier en
/// ouvrant le badge.
const _maxDescriptionLines = 6;

TextStyle? _tileNameStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w400,
        );

TextStyle? _tileDescriptionStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppTheme.textFaint,
        );

TextStyle? _tileCountStyle(BuildContext context) =>
    Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppTheme.textSecondary,
          fontWeight: FontWeight.w400,
        );

double _textHeight(
  BuildContext context,
  String text,
  TextStyle? style,
  double maxWidth, {
  int? maxLines,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: maxLines,
  )..layout(maxWidth: maxWidth);
  final height = painter.height;
  painter.dispose();
  return height;
}

/// Taille commune des emblèmes « En progression » : la plus petite qui
/// atteint la hauteur du plus grand bloc nom + description + jauge de la
/// liste. Les cartes n'ont ainsi pas de vide créé par l'emblème.
///
/// La largeur laissée au texte dépend de celle de l'emblème, et inversement :
/// quelques passes suffisent à stabiliser le résultat.
double _inProgressEmblemSize(
  BuildContext context,
  List<ArmoireBadge> badges,
  double availableWidth,
) {
  final anyStar = badges.any((b) => b.def.hasStar);
  final ratio = badgeEmblemHeightRatio(hasStar: anyStar);
  final nameStyle = _tileNameStyle(context);
  final descriptionStyle = _tileDescriptionStyle(context);
  final countStyle = _tileCountStyle(context);
  var emblem = 60.0;
  for (var pass = 0; pass < 4; pass++) {
    final textWidth = availableWidth -
        2 * (_tilePadding + _tileBorder) -
        emblem -
        _emblemGap -
        _chevronSpace;
    if (textWidth <= 0) return emblem;
    var tallest = 0.0;
    for (final b in badges) {
      var height = _textHeight(context, b.def.name, nameStyle, textWidth);
      if (b.def.description.isNotEmpty) {
        height += _nameGap +
            _textHeight(
              context,
              b.def.description,
              descriptionStyle,
              textWidth,
              maxLines: _maxDescriptionLines,
            );
      }
      if (b.target != null) {
        height += _progressGap +
            _textHeight(
                context, '${b.current}/${b.target}', countStyle, textWidth);
      }
      tallest = height > tallest ? height : tallest;
    }
    emblem = math.min(tallest / ratio, _maxInProgressEmblem);
  }
  return emblem;
}

class _InProgressTile extends StatelessWidget {
  const _InProgressTile({required this.badge, required this.emblemSize});

  final ArmoireBadge badge;
  final double emblemSize;

  @override
  Widget build(BuildContext context) {
    final showProgress = badge.target != null;
    return InkWell(
      onTap: () => showBadgeDetailSheet(
        context,
        badge.def,
        wonYear: badge.wonYear,
      ),
      child: Container(
        padding: const EdgeInsets.all(_tilePadding),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: AppTheme.outline.withValues(alpha: .52)),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: BadgeEmblem(
                emoji: badge.def.emoji,
                imageUrl: badge.def.imageUrl,
                color: badge.def.color,
                baremeLabel: badgeValueLabel(badge),
                descriptor: badgeDescriptorFor(
                  code: badge.def.code,
                  metric: badge.def.metric,
                  category: badge.def.category,
                  name: badge.def.name,
                  year: badge.wonYear,
                ),
                showStar: badge.def.hasStar,
                starCount: badge.stars,
                size: emblemSize,
              ),
            ),
            const SizedBox(width: _emblemGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(badge.def.name, style: _tileNameStyle(context)),
                  if (badge.def.description.isNotEmpty) ...[
                    const SizedBox(height: _nameGap),
                    Text(
                      badge.def.description,
                      maxLines: _maxDescriptionLines,
                      overflow: TextOverflow.ellipsis,
                      style: _tileDescriptionStyle(context),
                    ),
                  ],
                  if (showProgress) ...[
                    const SizedBox(height: _progressGap),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: PfLinearProgressIndicator(
                              value: badge.progress ?? 0,
                              minHeight: 6,
                              backgroundColor: AppTheme.surfaceHigh,
                              valueColor: AlwaysStoppedAnimation(
                                AppTheme.reward,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${badge.current}/${badge.target}',
                          style: _tileCountStyle(context),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_outlined, color: AppTheme.textFaint),
          ],
        ),
      ),
    );
  }
}
