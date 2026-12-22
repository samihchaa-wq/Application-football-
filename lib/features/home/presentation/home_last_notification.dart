import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/notification_history_view.dart';

/// Dernière notification reçue par le compte connecté (`null` : aucune ou pas
/// connecté). Elle se relit avec la cloche : réception d'une notification,
/// retour au premier plan, ouverture de l'historique, nouvelle connexion.
/// Une erreur n'est plus avalée : le bloc la montre et propose de réessayer.
final lastNotificationProvider =
    FutureProvider.autoDispose<NotificationHistoryEntry?>((ref) async {
  final profileId = ref.watch(
    authControllerProvider.select((state) => state.profile?.id),
  );
  ref.watch(unreadNotificationCountProvider);
  if (profileId == null) return null;
  final entries =
      await ref.watch(notificationInboxRepositoryProvider).fetchHistory();
  return entries.isEmpty ? null : entries.first;
});

/// « Dernière notification » : titre, début du message et heure de réception.
/// Un appui ouvre la notification, ou l'historique s'il n'y a rien à ouvrir.
class HomeLastNotification extends ConsumerWidget {
  const HomeLastNotification({super.key});

  static String when(DateTime at, DateTime now) {
    final local = at.toClub();
    // Jours comptés en UTC : pas de journée de 23 h au changement d'heure.
    final day = DateTime.utc(local.year, local.month, local.day);
    final today = DateTime.utc(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    final time = AppFormats.hourMinute(local);
    if (diff == 0) return 'Aujourd’hui · $time';
    if (diff == 1) return 'Hier · $time';
    return '${AppFormats.calendarDateTimeCompact(at, includeTime: false)}'
        ' · $time';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(lastNotificationProvider);
    final entry = async.valueOrNull;
    final failed = async.hasError && entry == null;
    final text = Theme.of(context).textTheme;
    final border = CalendarCardPalette.finishedBorder;
    return PfBubble(
      surface: CalendarCardPalette.finishedSurface,
      border: border,
      title: 'DERNIÈRE NOTIFICATION',
      titleColor: AppTheme.textPrimary,
      trailing: entry == null ? null : when(entry.createdAt, ClubTime.now()),
      onTap: () {
        if (failed) {
          ref.invalidate(lastNotificationProvider);
          return;
        }
        context.push(
          (entry == null ? null : notificationRoute(entry.url)) ??
              '/notifications',
        );
      },
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: entry == null
          ? Text(
              failed
                  ? 'Impossible de charger. Touche pour réessayer.'
                  : async.isLoading
                      ? 'Chargement…'
                      : 'Aucune notification pour le moment.',
              style: text.bodyMedium?.copyWith(color: AppTheme.textSecondary),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
                if (entry.body.trim().isNotEmpty)
                  Text(
                    entry.body.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        text.bodySmall?.copyWith(color: AppTheme.textSecondary),
                  ),
              ],
            ),
    );
  }
}
