import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/widgets/support_contact.dart';
import 'package:petit_filet/features/admin/presentation/card_payment_button.dart';
import 'package:petit_filet/features/admin/presentation/club_contract_section.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abonnement et espace de fichiers du club (écran Abonnement).
class ClubSubscriptionSection extends ConsumerWidget {
  const ClubSubscriptionSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscription = ref.watch(clubSubscriptionProvider);
    final storage = ref.watch(clubStorageUsageProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        subscription.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, __) =>
              const Text('Impossible de charger l’abonnement pour le moment.'),
          data: (value) => value == null
              ? const SizedBox.shrink()
              : SizedBox(
                  width: double.infinity,
                  child: _SubscriptionCard(subscription: value),
                ),
        ),
        const SizedBox(height: 20),
        const ClubContractSection(),
        const SizedBox(height: 20),
        PfBubble(
          surface: CalendarCardPalette.matchSurface('championnat'),
          border: CalendarCardPalette.matchBorder('championnat'),
          title: 'ESPACE PHOTOS',
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              storage.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, __) =>
                    const Text('Espace indisponible pour le moment.'),
                data: (value) => value == null
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            key: const Key('club-storage-usage'),
                            value: value.ratio,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${formatBytes(value.usedBytes)} utilisés sur '
                            '${formatBytes(value.quotaBytes)}.',
                          ),
                          if (value.ratio >= 0.9)
                            const Text(
                              'L’espace est presque plein : les nouvelles photos '
                              'seront refusées une fois la limite atteinte.',
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({required this.subscription});

  final ClubSubscription subscription;

  String get _headline {
    final days = subscription.trialDaysLeft;
    return switch (subscription.state) {
      ClubSubscriptionState.trial ||
      ClubSubscriptionState.trialEnding =>
        days <= 1
            ? 'Essai gratuit : dernier jour'
            : 'Essai gratuit : encore $days jours',
      ClubSubscriptionState.toPay => 'Essai gratuit terminé',
      ClubSubscriptionState.active when _expired => 'Abonnement terminé',
      ClubSubscriptionState.active => 'Abonnement actif',
      ClubSubscriptionState.pastDue => 'Paiement en attente',
      ClubSubscriptionState.canceled => 'Abonnement arrêté',
    };
  }

  String? get _advice => switch (subscription.state) {
        ClubSubscriptionState.trialEnding =>
          'Pour continuer après l’essai, règle l’abonnement du club.',
        ClubSubscriptionState.toPay => 'Règle l’abonnement du club.',
        ClubSubscriptionState.pastDue => 'Un paiement reste à régulariser.',
        ClubSubscriptionState.active when _expired =>
          'Règle une nouvelle année pour garder l’accès.',
        ClubSubscriptionState.active when _renewalDue =>
          'L’abonnement arrive à échéance : pense à le renouveler.',
        _ => null,
      };

  /// Dates et règles de l'essai (alignées sur les CGV, articles 2, 4 et 5).
  String? get _trialNote {
    final end = subscription.trialEndsAt;
    final inTrial = subscription.state == ClubSubscriptionState.trial ||
        subscription.state == ClubSubscriptionState.trialEnding;
    if (!inTrial || end == null) return null;
    return 'L’essai se termine le ${formatDay(end)}. Payé avant cette date, '
        'l’abonnement dure 12 mois à partir de la fin de l’essai. '
        'Tu reçois un rappel par e-mail 10 jours avant l’échéance, puis '
        'l’accès reste ouvert 7 jours de plus avant suspension.';
  }

  /// Paiement proposé pendant l'essai, à l'échéance ou en cas d'impayé ;
  /// pas pour un abonnement déjà payé et loin de son échéance.
  bool get _canPay => switch (subscription.state) {
        ClubSubscriptionState.canceled => false,
        ClubSubscriptionState.active => _renewalDue,
        _ => true,
      };

  bool get _renewalDue => subscription.renewalDueBy(DateTime.now());

  bool get _expired => subscription.expiredBy(DateTime.now());

  /// Rappel de la suspension automatique, seulement quand elle approche.
  String? get _suspensionWarning {
    final date = subscription.suspensionOn;
    if (date == null) return null;
    final attention = subscription.state.needsAttention || _renewalDue;
    if (!attention) return null;
    return 'Sans paiement, l’accès du club sera suspendu à partir du '
        '${formatDay(date)}. Les données sont conservées.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final advice = _advice;
    final warning = _suspensionWarning;
    final periodEnd = subscription.currentPeriodEnd;
    // Forfait du club : le nombre de joueurs ne change rien au prix.
    const pricing = 'Forfait club, quel que soit le nombre de joueurs';

    final alert = subscription.state.needsAttention || _renewalDue;
    return Card(
      key: const Key('club-subscription-card'),
      margin: EdgeInsets.zero,
      color: alert ? theme.colorScheme.errorContainer : null,
      // Texte foncé sur le fond d'alerte : le texte clair par défaut y était
      // presque illisible.
      child: DefaultTextStyle.merge(
        style:
            alert ? TextStyle(color: theme.colorScheme.onErrorContainer) : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _headline,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: alert ? theme.colorScheme.onErrorContainer : null,
                ),
              ),
              const SizedBox(height: 8),
              Text(pricing),
              const SizedBox(height: 4),
              Text(
                'Total annuel : ${formatEuros(subscription.yearlyAmountCents)}',
                key: const Key('club-subscription-total'),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: alert ? theme.colorScheme.onErrorContainer : null,
                ),
              ),
              if (subscription.state == ClubSubscriptionState.active &&
                  periodEnd != null) ...[
                const SizedBox(height: 4),
                Text('Payé jusqu’au ${formatDay(periodEnd)}'),
              ],
              if (_trialNote != null) ...[
                const SizedBox(height: 8),
                Text(
                  _trialNote!,
                  key: const Key('club-subscription-trial-note'),
                ),
              ],
              if (advice != null) ...[const SizedBox(height: 8), Text(advice)],
              if (_canPay) ...[
                const SizedBox(height: 12),
                CardPaymentButton(amountCents: subscription.yearlyAmountCents),
                const SizedBox(height: 8),
                const Text(
                  'Tu préfères un virement ou un chèque\u00A0? Écris-nous :',
                ),
                const SizedBox(height: 4),
                const SupportContact(),
              ] else if (advice != null) ...[
                const SizedBox(height: 4),
                const SupportContact(),
              ],
              if (warning != null) ...[
                const SizedBox(height: 8),
                Text(
                  warning,
                  key: const Key('club-subscription-suspension-warning'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
