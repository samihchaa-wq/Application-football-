import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Cloche de l'en-tête, à côté du trophée : ouvre l'historique des
/// notifications. Un petit chiffre indique combien n'ont pas été lues.
class NotificationInboxButton extends ConsumerWidget {
  const NotificationInboxButton({super.key});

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

    void open() => context.push('/notifications');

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
