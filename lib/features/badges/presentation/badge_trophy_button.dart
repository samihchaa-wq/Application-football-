import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/badges/data/badge_inbox_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class BadgeTrophyButton extends ConsumerWidget {
  const BadgeTrophyButton({super.key});

  Future<void> _markSeen(ProviderContainer container) async {
    try {
      await container.read(badgeInboxRepositoryProvider).markSeen();
      container.invalidate(hasUnseenBadgeProvider);
    } catch (_) {
      // Au pire, la pastille reste jusqu'à la prochaine visite.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Le club peut avoir désactivé les badges : le bouton disparaît alors.
    if (!ref.watch(clubModuleEnabledProvider(ClubModule.badges))) {
      return const SizedBox.shrink();
    }
    final hasUnseen = ref.watch(hasUnseenBadgeProvider).valueOrNull ?? false;

    // L'armoire s'ouvre tout de suite : attendre le serveur laissait le
    // bouton sans effet plusieurs secondes sur un réseau lent.
    void open() {
      unawaited(_markSeen(ProviderScope.containerOf(context, listen: false)));
      context.push('/armoire');
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        NuitIcone(
          NuitIcones.workspacePremium,
          nom: hasUnseen ? 'Badges, un nouveau' : 'Badges',
          onTap: open,
        ),
        if (hasUnseen)
          Positioned(
            top: 6,
            right: 6,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey('badge-unseen-indicator'),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: NuitCouleurs.rouge,
                  shape: BoxShape.circle,
                  border: Border.all(color: NuitCouleurs.sol, width: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
