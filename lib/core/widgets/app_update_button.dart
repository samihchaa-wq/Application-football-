import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/push/push_client.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_labeled_button.dart';

/// Une nouvelle version attend-elle d'être appliquée ? Relu toutes les 5 s
/// (simple lecture locale, aucun appel réseau).
final appUpdateReadyProvider = StreamProvider.autoDispose<bool>((ref) async* {
  yield appUpdateReady();
  yield* Stream.periodic(const Duration(seconds: 5), (_) => appUpdateReady())
      .distinct();
});

/// Bouton rond « Mise à jour » de la barre du haut. Toujours là ; un point
/// accent s'allume quand une nouvelle version est prête.
class AppUpdateButton extends ConsumerWidget {
  const AppUpdateButton({this.showLabel = false, super.key});

  final bool showLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(appUpdateReadyProvider).valueOrNull ?? false;
    final color = ready ? AppTheme.accent : AppTheme.textSecondary;

    Future<void> apply() async {
      final messenger = ScaffoldMessenger.maybeOf(context);
      final result = await appUpdateApplyNow();
      if (result == 'applying') return; // la page se recharge
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            result == 'offline'
                ? 'Impossible de vérifier : pas de connexion.'
                : 'Tu as déjà la dernière version.',
          ),
        ),
      );
    }

    final icon = SizedBox(
      width: 30,
      height: 30,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Icon(Icons.sync, size: 24, color: color),
          if (ready)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                key: const ValueKey('update-ready-indicator'),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: AppTheme.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.background, width: 2),
                ),
              ),
            ),
        ],
      ),
    );

    if (showLabel) {
      return PfLabeledButton(
        label: 'Mise à jour',
        color: color,
        icon: icon,
        onTap: apply,
      );
    }
    return IconButton(
      tooltip: ready ? 'Mettre à jour (nouvelle version prête)' : 'Mise à jour',
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(4),
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      style: IconButton.styleFrom(
        foregroundColor: color,
        backgroundColor: color.withValues(alpha: .08),
        side: BorderSide(color: color.withValues(alpha: .18)),
      ),
      icon: icon,
      onPressed: apply,
    );
  }
}
