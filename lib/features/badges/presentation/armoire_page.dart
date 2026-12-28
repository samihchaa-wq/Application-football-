import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/domain/badge_admin_access.dart';
import 'package:petit_filet/features/badges/data/featured_badges_repository.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/badge_detail_sheet.dart';
import 'package:petit_filet/features/badges/presentation/badge_nuit.dart';
import 'package:flutter/material.dart';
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
      if (context.mounted) {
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
}

void _markSeen(WidgetRef ref, ArmoireBadge badge) {
  final uid = ref.read(supabaseClientProvider).auth.currentUser?.id;
  if (uid == null) return;
  ref.read(badgeRepositoryProvider).markBadgeSeen(uid, badge.def.code);
  ref.invalidate(myArmoireProvider);
}
