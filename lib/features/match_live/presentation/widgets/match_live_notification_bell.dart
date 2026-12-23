import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/match_live/data/match_live_notification_repository.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_notice_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MatchLiveNotificationBell extends ConsumerStatefulWidget {
  const MatchLiveNotificationBell({
    super.key,
    required this.matchId,
    required this.subscribed,
  });

  final String matchId;
  final bool subscribed;

  @override
  ConsumerState<MatchLiveNotificationBell> createState() =>
      _MatchLiveNotificationBellState();
}

class _MatchLiveNotificationBellState
    extends ConsumerState<MatchLiveNotificationBell> {
  bool _busy = false;

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);

    final enable = !widget.subscribed;
    final matchId = widget.matchId;
    // La fiche du match a pu être quittée avant la réponse : l'alerte
    // demandée s'enregistre quand même.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      if (enable) {
        // L'abonnement au match est lié au compte, mais cet appareil doit
        // aussi posséder un abonnement Web Push valide pour recevoir l'alerte.
        // enable() réenregistre l'endpoint côté serveur de façon idempotente.
        final pushReady =
            await container.read(pushSubscriptionsRepositoryProvider).enable();
        if (!pushReady) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Autorise les notifications sur cet appareil pour activer la cloche.',
              ),
            ),
          );
          return;
        }
        container.invalidate(pushStatusProvider);
      }

      await container.read(matchLiveNotificationRepositoryProvider).setEnabled(
            matchId: matchId,
            enabled: enable,
          );
      container.invalidate(matchLiveNotificationStatusProvider(matchId));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enable
                ? 'Alertes du direct activées pour ce match.'
                : 'Alertes du direct désactivées pour ce match.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        liveNoticeSnackBar(humanizeError(error)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(clubModuleEnabledProvider(ClubModule.liveMode))) {
      return const SizedBox.shrink();
    }
    final subscribed = widget.subscribed;
    return NotificationBellButton(
      active: subscribed,
      busy: _busy,
      onPressed: _toggle,
      label: subscribed
          ? 'Désactiver les alertes du direct'
          : 'Activer les alertes du direct',
    );
  }
}

/// Cloche de notification partagée : verte quand active, grise sinon.
/// Utilisée sur les cartes de match et dans la page Notifications pour
/// garder exactement le même rendu partout.
class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({
    super.key,
    required this.active,
    required this.busy,
    required this.onPressed,
    required this.label,
  });

  final bool active;
  final bool busy;
  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppTheme.success : AppTheme.textFaint;

    // Fusionnés : sinon « interrupteur » se collait à toute la carte du match,
    // et la cloche ne disait pas si elle est active.
    return MergeSemantics(
      child: Semantics(
        toggled: active,
        child: IconButton(
          tooltip: label,
          onPressed: busy ? null : onPressed,
          icon: busy
              ? SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              : Icon(
                  active
                      ? Icons.notifications_outlined
                      : Icons.notifications_none_outlined,
                  color: color,
                ),
        ),
      ),
    );
  }
}
