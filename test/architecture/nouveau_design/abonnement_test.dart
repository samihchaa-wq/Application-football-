// Les photos d'aujourd'hui : abonnement du club, contrat, espace photos et factures.
import 'package:flutter/material.dart';
import 'package:petit_filet/features/admin/presentation/club_subscription_page.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/billing/domain/invoice.dart';
import 'package:petit_filet/features/club/data/club_contract_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';

import 'photo_outils.dart';

ClubSubscription _a(ClubSubscriptionState s,
        {DateTime? essai, int jours = 0, DateTime? fin, DateTime? coupe}) =>
    ClubSubscription(
      state: s,
      trialEndsAt: essai,
      trialDaysLeft: jours,
      currentPeriodEnd: fin,
      billablePlayers: 24,
      basePriceCents: 7900,
      yearlyAmountCents: 7900,
      suspensionOn: coupe,
    );

void main() {
  photographie('abonnement', (t) async {
    final fin = DateTime.utc(2027, 7, 20, 12);
    final cas = <String, (ClubSubscription, bool, PaymentReturn)>{
      'abonnement-essai': (
        _a(ClubSubscriptionState.trial,
            essai: DateTime.utc(2027, 1, 20, 12), jours: 27),
        true,
        PaymentReturn.none
      ),
      'abonnement-a-payer': (
        _a(ClubSubscriptionState.toPay,
            essai: DateTime.utc(2026, 12, 18, 12),
            coupe: DateTime.utc(2026, 12, 25, 12)),
        false,
        PaymentReturn.none
      ),
      'abonnement-actif': (
        _a(ClubSubscriptionState.active, fin: fin),
        true,
        PaymentReturn.none
      ),
      'abonnement-merci': (
        _a(ClubSubscriptionState.active, fin: fin),
        true,
        PaymentReturn.paid
      ),
    };
    for (final e in cas.entries) {
      final (abo, ok, retour) = e.value;
      telephone(t, 1300);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appli(ClubSubscriptionPage(paymentReturn: retour),
          onglet: 0,
          reglages: [
            clubSubscriptionProvider.overrideWith((ref) async => abo),
            clubContractProvider.overrideWith((ref) async => ok
                ? const ClubContract(acceptedVersion: clubContractVersion)
                : const ClubContract()),
            clubStorageUsageProvider.overrideWith((ref) async =>
                const ClubStorageUsage(
                    usedBytes: 50 * 1024 * 1024,
                    quotaBytes: 200 * 1024 * 1024)),
            clubCreditNotesProvider.overrideWith((ref) async => const []),
            clubInvoicesProvider.overrideWith(
                (ref) async => abo.state == ClubSubscriptionState.active
                    ? [
                        Invoice.fromJson(const {
                          'id': 'f',
                          'status': 'issued',
                          'number': 'F-2026-0012',
                          'issued_on': '2026-07-18',
                          'amount_cents': 7900,
                          'payment_method': 'carte',
                          'received_on': '2026-07-18',
                          'period_start': '2026-07-20',
                          'period_end': '2027-07-19',
                        })
                      ]
                    : const []),
          ]));
      await attends(t);
      await photo(t, e.key);
    }
    await t.pump(const Duration(seconds: 5));
  });
}
