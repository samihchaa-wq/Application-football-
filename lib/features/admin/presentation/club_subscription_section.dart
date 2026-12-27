import 'package:url_launcher/url_launcher.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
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
  const ClubSubscriptionSection({this.paiementRecu = false, super.key});

  /// Nouveau design : la carte vient d'être débitée, l'abonnement n'est pas
  /// encore à jour. On ne repropose pas de payer.
  final bool paiementRecu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscription = ref.watch(clubSubscriptionProvider);
    if (NouveauDesign.actif) {
      return subscription.when(
        skipLoadingOnRefresh: true,
        loading: () => const PfDelayedReveal(child: NuitSeule.attend()),
        // La page entière dit déjà la panne.
        error: (_, __) => const SizedBox.shrink(),
        data: (value) => value == null
            ? const SizedBox.shrink()
            : _SubscriptionCard(
                subscription: value,
                paiementRecu: paiementRecu,
              ),
      );
    }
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

/// Nouveau design : l'espace photos, à part.
class ClubStorageCard extends ConsumerWidget {
  const ClubStorageCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.watch(clubStorageUsageProvider);
    final plein = (storage.valueOrNull?.ratio ?? 0) >= .9;
    return NuitBulle(
      titre: 'Espace photos',
      teinte: plein ? NuitTeinte.or : NuitTeinte.ardoise,
      interieur: NuitBulle.dans,
      child: storage.when(
        skipLoadingOnRefresh: true,
        loading: () => const Center(child: PfProgressIndicator()),
        error: (_, __) => Text('Espace indisponible pour le moment.',
            style: NuitTexte.texte.enGris),
        data: (value) => value == null
            ? Text('Espace indisponible pour le moment.',
                style: NuitTexte.texte.enGris)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(
                    key: const Key('club-storage-usage'),
                    value: value.ratio,
                    minHeight: 8,
                    color: plein ? NuitCouleurs.ambre : NuitCouleurs.encre,
                    backgroundColor: NuitCouleurs.sol,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    '${formatBytes(value.usedBytes)} utilisés sur '
                    '${formatBytes(value.quotaBytes)}.'
                    '${plein ? ' C’est presque plein\u00A0: au-delà, les '
                        'nouvelles photos seront refusées.' : ''}',
                    style: NuitTexte.texte.enGris,
                  ),
                ],
              ),
      ),
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({
    required this.subscription,
    this.paiementRecu = false,
  });

  final bool paiementRecu;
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

  bool get _renewalDue => subscription.renewalDueBy(ServerClock.now());

  bool get _expired => subscription.expiredBy(ServerClock.now());

  /// Rappel de la suspension automatique, seulement quand elle approche.
  String? get _suspensionWarning {
    final date = subscription.suspensionOn;
    if (date == null) return null;
    final attention = subscription.state.needsAttention || _renewalDue;
    if (!attention) return null;
    return 'Sans paiement, l’accès du club sera suspendu à partir du '
        '${formatDay(date)}. Les données sont conservées.';
  }

  static String _jour(DateTime d) => nuitJourEnMots(d.toClub(), annee: true);

  /// Ce qui va se passer, dans l'ordre. Une date passée n'y est plus.
  List<(DateTime, String)> get _suite {
    final maintenant = ServerClock.now();
    final essai = subscription.trialEndsAt;
    final enEssai = subscription.state == ClubSubscriptionState.trial ||
        subscription.state == ClubSubscriptionState.trialEnding;
    final fin = subscription.currentPeriodEnd;
    final coupe = subscription.suspensionOn;
    return [
      if (enEssai && essai != null) ...[
        if (essai.subtract(const Duration(days: 10)).isAfter(maintenant))
          (
            essai.subtract(const Duration(days: 10)),
            'Un rappel par e-mail.',
          ),
        (
          essai,
          'Fin de l’essai. Si tu as déjà payé, l’abonnement dure 12 mois à '
              'partir de ce jour.',
        ),
      ],
      if (subscription.state == ClubSubscriptionState.active &&
          _renewalDue &&
          !_expired &&
          fin != null)
        (fin, 'Fin de l’année payée.'),
      if (coupe != null && _canPay)
        (
          coupe,
          'Sans paiement, l’accès du club est suspendu. Les données sont '
              'conservées.',
        ),
    ];
  }

  Widget _nuit() {
    final fin = subscription.currentPeriodEnd;
    final jours = subscription.trialDaysLeft;
    final prix = formatEuros(subscription.yearlyAmountCents);
    final reste =
        jours <= 1 ? 'C’est le dernier jour.' : 'Encore $jours jours.';
    final payer = _canPay && !paiementRecu;
    final alerte = subscription.state.needsAttention || _renewalDue;
    final (titre, dit) = paiementRecu
        ? ('Paiement reçu', 'L’abonnement du club s’active tout seul.')
        : switch (subscription.state) {
            ClubSubscriptionState.trial => ('Essai gratuit', reste),
            ClubSubscriptionState.trialEnding => (
                'Essai gratuit',
                '$reste Pour continuer après l’essai, règle l’abonnement du '
                    'club.',
              ),
            ClubSubscriptionState.toPay => (
                'Essai gratuit terminé',
                'Règle l’abonnement du club pour garder l’accès.',
              ),
            ClubSubscriptionState.active when _expired => (
                'Abonnement terminé',
                'Il était payé jusqu’au ${_jour(fin!)}. Règle une nouvelle '
                    'année pour garder l’accès.',
              ),
            ClubSubscriptionState.active => (
                'Abonnement actif',
                fin == null
                    ? null
                    : 'Payé jusqu’au ${_jour(fin)}.'
                        '${_renewalDue ? ' Pense à le renouveler.' : ''}',
              ),
            ClubSubscriptionState.pastDue => (
                'Paiement en attente',
                'Un paiement reste à régulariser.',
              ),
            ClubSubscriptionState.canceled => (
                'Abonnement arrêté',
                'Pour le reprendre, écris-nous.',
              ),
          };
    final suite = paiementRecu ? const <(DateTime, String)>[] : _suite;
    return NuitBulle(
      key: const Key('club-subscription-card'),
      titre: 'Abonnement',
      teinte: paiementRecu
          ? NuitTeinte.vert
          : alerte
              ? NuitTeinte.or
              : subscription.state == ClubSubscriptionState.active
                  ? NuitTeinte.vert
                  : NuitTeinte.ardoise,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: NuitBulle.dans,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(titre, style: NuitTexte.grand),
                ),
                if (dit != null) ...[
                  const SizedBox(height: 4),
                  Text(dit, style: NuitTexte.texte.enGris),
                ],
                const SizedBox(height: 12),
                MergeSemantics(
                  child: Row(
                    key: const Key('club-subscription-total'),
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(prix, style: NuitTexte.grand.enFort.enGris),
                      const SizedBox(width: 8),
                      Text('par an', style: NuitTexte.texte.enGris),
                    ],
                  ),
                ),
                Text(
                  'Le même prix, quel que soit le nombre de joueurs.',
                  style: NuitTexte.petit.enGris,
                ),
                if (suite.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 14),
                  for (final (i, (jour, quoi)) in suite.indexed)
                    _Etape(
                      jour: _jour(jour),
                      quoi: quoi,
                      derniere: i == suite.length - 1,
                    ),
                ],
                if (payer) ...[
                  const SizedBox(height: 14),
                  CardPaymentButton(
                    amountCents: subscription.yearlyAmountCents,
                  ),
                ],
              ],
            ),
          ),
          if (payer || subscription.state == ClubSubscriptionState.canceled)
            NuitLigne(
              key: const Key('support-contact-button'),
              icone: NuitIcones.mail,
              nom: payer ? 'Payer par virement ou par chèque' : 'Nous écrire',
              dit: AppConfig.supportEmail,
              onTap: () => launchUrl(
                SupportContact.mailtoUri('Abonnement Petit Filet'),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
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

/// Une date et ce qui se passe ce jour-là, reliée à la suivante.
class _Etape extends StatelessWidget {
  const _Etape({
    required this.jour,
    required this.quoi,
    required this.derniere,
  });

  final String jour;
  final String quoi;
  final bool derniere;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Stack(
          children: [
            if (!derniere)
              const Positioned(
                left: 5,
                top: 21,
                bottom: 0,
                width: 2,
                child: ColoredBox(color: Color(0x4DFFFFFF)),
              ),
            Positioned(
              left: 0,
              top: 5,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: NuitCouleurs.encre, width: 2),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 0, derniere ? 2 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(jour, style: NuitTexte.texte),
                  Text(quoi, style: NuitTexte.petit.enGris),
                ],
              ),
            ),
          ],
        ),
      );
}
