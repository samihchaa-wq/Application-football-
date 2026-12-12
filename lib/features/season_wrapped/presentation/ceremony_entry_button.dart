import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';

/// Entrée vers la cérémonie Ballon d'or, à gauche du bouton du récap. Elle
/// n'existe que si le club a activé la cérémonie et créé au moins une
/// catégorie.
class CeremonyEntryButton extends ConsumerWidget {
  const CeremonyEntryButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ceremony = ref.watch(ceremonyStateProvider).valueOrNull;
    if (ceremony == null || !ceremony.enabled || ceremony.categories.isEmpty) {
      return const SizedBox.shrink();
    }
    return IconButton(
      key: const ValueKey('ceremony-button'),
      tooltip: ceremony.isClosed ? 'Résultats de la cérémonie' : 'Cérémonie',
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(4),
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      style: IconButton.styleFrom(
        foregroundColor: AppTheme.accent,
        backgroundColor: AppTheme.accent.withValues(alpha: .08),
        side: BorderSide(color: AppTheme.accent.withValues(alpha: .18)),
      ),
      icon: const Icon(Icons.military_tech_outlined, size: 24),
      onPressed: () => context.push('/wrapped/ceremony'),
    );
  }
}
