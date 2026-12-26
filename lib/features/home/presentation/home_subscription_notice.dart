import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';

/// Rappel aux administrateurs : l'essai ou l'abonnement du club arrive au
/// bout. Un e-mail part aussi, mais seulement vers une adresse confirmée :
/// sans ce rappel, un club pouvait découvrir la suspension un jour de match.
class HomeSubscriptionNotice extends ConsumerWidget {
  const HomeSubscriptionNotice({super.key});

  /// Le message à afficher, ou null si rien ne presse.
  static String? messageFor(ClubSubscription subscription, DateTime now) {
    final end = subscription.currentPeriodEnd;
    final days = subscription.trialDaysLeft;
    final situation = switch (subscription.state) {
      ClubSubscriptionState.trialEnding when days <= 1 =>
        'Dernier jour d’essai gratuit.',
      ClubSubscriptionState.trialEnding =>
        'Essai gratuit : encore $days jours.',
      ClubSubscriptionState.toPay => 'L’essai gratuit est terminé.',
      ClubSubscriptionState.pastDue => 'Un paiement reste à régulariser.',
      _ when end != null && subscription.expiredBy(now) =>
        'L’abonnement est terminé depuis le ${formatDay(end)}.',
      // Comme l'e-mail de rappel : dix jours avant l'échéance.
      ClubSubscriptionState.active
          when end != null && end.difference(now).inDays < 10 =>
        'L’abonnement se termine le ${formatDay(end)}.',
      _ => null,
    };
    if (situation == null) return null;
    final suspension = subscription.suspensionOn;
    if (suspension == null) return situation;
    return '$situation Sans paiement, l’accès du club sera suspendu à partir '
        'du ${formatDay(suspension)}.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isAdminViewProvider)) return const SizedBox.shrink();
    final subscription = ref.watch(clubSubscriptionProvider).valueOrNull;
    final message =
        subscription == null ? null : messageFor(subscription, ClubTime.now());
    if (message == null) return const SizedBox.shrink();
    if (NouveauDesign.actif) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Semantics(
          button: true,
          child: NuitAppui(
            key: const Key('home-subscription-notice'),
            onTap: () => context.push('/admin/abonnement'),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.fromLTRB(14, 8, 11, 8),
              decoration: BoxDecoration(
                color: NuitTeinte.or.fond,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Abonnement  ',
                            style: NuitTexte.texte.enFort
                                .copyWith(color: NuitCouleurs.ambre),
                          ),
                          TextSpan(text: message),
                        ],
                      ),
                      style: NuitTexte.texte,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    NuitIcones.suiv,
                    size: 22,
                    color: NuitCouleurs.gris,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: PfBubble(
        key: const Key('home-subscription-notice'),
        surface: CalendarCardPalette.eventSurface,
        border: AppTheme.warning,
        title: 'ABONNEMENT',
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        onTap: () => context.push('/admin/abonnement'),
        child: Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }
}
