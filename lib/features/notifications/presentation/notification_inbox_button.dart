import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_labeled_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Cloche de l'en-tête, à côté du trophée : ouvre l'historique des
/// notifications. Un petit chiffre indique combien n'ont pas été lues.
class NotificationInboxButton extends ConsumerWidget {
  const NotificationInboxButton({
    this.showLabel = false,
    this.compact = false,
    super.key,
  });

  /// Bulle réduite (38 px), à la taille des boutons nommés voisins.
  final bool compact;

  /// Écrit « Notifications » sous l'icône.
  final bool showLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationCountProvider).valueOrNull ?? 0;
    // Le bandeau d'avertissement ne s'affiche que sur le Calendrier : ailleurs,
    // un point sur la cloche dit que cet appareil ne reçoit pas les
    // notifications.
    final deviceAlert = ref.watch(pushDeviceAlertProvider).valueOrNull;
    final deviceIsSilent =
        deviceAlert != null && deviceAlert != PushDeviceAlert.none;
    final label = unread > 0
        ? 'Notifications, $unread non ${unread > 1 ? 'lues' : 'lue'}'
        : deviceIsSilent
            ? 'Notifications, désactivées sur cet appareil'
            : 'Notifications';

    final iconWidget = SizedBox(
      width: 30,
      height: 30,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.notifications_outlined,
            size: 26,
            color: AppTheme.primaryBright,
          ),
          if (unread > 0)
            Positioned(
              top: -6,
              right: -7,
              child: _UnreadPill(count: unread),
            )
          else if (deviceIsSilent)
            const Positioned(
              top: -3,
              right: -3,
              child: _SilentDeviceDot(),
            ),
        ],
      ),
    );
    void open() => context.push('/notifications');

    if (NouveauDesign.actif && !showLabel) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          NuitIcone(
            key: const ValueKey('notification-inbox-button'),
            NuitIcones.notifications,
            nom: unread > 0 ? 'Notifications' : label,
            nombre: unread,
            onTap: open,
          ),
          if (unread == 0 && deviceIsSilent)
            const Positioned(
              top: 6,
              right: 6,
              child: IgnorePointer(child: _SilentDeviceDot()),
            ),
        ],
      );
    }

    // Pas de Semantics(excludeSemantics) autour du bouton : il retirait
    // l'appui et le focus de l'arbre d'accessibilité, et la touche Tab
    // sautait la cloche. Le libellé détaillé passe par le bouton lui-même.
    return showLabel
        ? PfLabeledButton(
            label: 'Notifications',
            semanticLabel: label,
            color: AppTheme.primaryBright,
            icon: iconWidget,
            onTap: open,
          )
        : Tooltip(
            // Bulle pour la souris seulement : le nom lu est celui de l'icône.
            message: 'Notifications',
            excludeFromSemantics: true,
            child: IconButton(
              key: const ValueKey('notification-inbox-button'),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
              style: IconButton.styleFrom(
                foregroundColor: AppTheme.primaryBright,
                backgroundColor: AppTheme.primaryBright.withValues(alpha: .08),
                side: BorderSide(
                  color: AppTheme.primaryBright.withValues(alpha: .18),
                ),
              ),
              // Libellé détaillé (non lues, appareil muet) pour le lecteur
              // d'écran, posé sur le nœud même du bouton.
              icon: Semantics(label: label, child: iconWidget),
              onPressed: open,
            ),
          );
  }
}

/// Point d'avertissement : cet appareil ne recevra pas les notifications.
class _SilentDeviceDot extends StatelessWidget {
  const _SilentDeviceDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('notification-device-silent-dot'),
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: AppTheme.warning,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.background, width: 2),
      ),
    );
  }
}

class _UnreadPill extends StatelessWidget {
  const _UnreadPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('notification-unread-pill'),
      constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // Texte sombre sur rouge : le blanc y serait trop peu lisible.
        color: AppTheme.error,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.background, width: 2),
      ),
      child: Text(
        count > 9 ? '9+' : '$count',
        // La pastille garde sa taille quel que soit le réglage de texte.
        textScaler: TextScaler.noScaling,
        style: const TextStyle(
          color: AppTheme.background,
          fontSize: 12,
          height: 1.1,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }
}
