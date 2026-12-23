import 'package:petit_filet/features/admin/presentation/club_subscription_page.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Écran Abonnement, ouvert depuis Paramètres (il était avant dans les
/// Réglages du club).
void main() {
  testWidgets('l’admin voit son essai, son forfait annuel et son espace', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionProvider.overrideWith(
            (ref) async => const ClubSubscription(
              state: ClubSubscriptionState.trialEnding,
              trialEndsAt: null,
              trialDaysLeft: 5,
              currentPeriodEnd: null,
              billablePlayers: 24,
              basePriceCents: 7900,
              yearlyAmountCents: 7900,
            ),
          ),
          clubInvoicesProvider.overrideWith((ref) async => const []),
          clubCreditNotesProvider.overrideWith((ref) async => const []),
          clubStorageUsageProvider.overrideWith(
            (ref) async => const ClubStorageUsage(
              usedBytes: 50 * 1024 * 1024,
              quotaBytes: 200 * 1024 * 1024,
            ),
          ),
        ],
        child: const MaterialApp(home: ClubSubscriptionPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Abonnement'), findsWidgets);
    expect(find.text('Essai gratuit : encore 5 jours'), findsOneWidget);
    expect(
      find.text('Forfait club, quel que soit le nombre de joueurs'),
      findsOneWidget,
    );
    expect(find.text('Total annuel : 79 €'), findsOneWidget);
    expect(find.text('50 Mo utilisés sur 200 Mo.'), findsOneWidget);
  });

  testWidgets('pendant l’essai, la date de fin et les délais sont affichés', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionProvider.overrideWith(
            (ref) async => ClubSubscription(
              state: ClubSubscriptionState.trial,
              trialEndsAt: DateTime.utc(2027, 1, 20, 12),
              trialDaysLeft: 30,
              currentPeriodEnd: null,
              billablePlayers: 1,
              basePriceCents: 7900,
              yearlyAmountCents: 7900,
            ),
          ),
          clubInvoicesProvider.overrideWith((ref) async => const []),
          clubCreditNotesProvider.overrideWith((ref) async => const []),
          clubStorageUsageProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(home: ClubSubscriptionPage()),
      ),
    );
    await tester.pumpAndSettle();
    final note = tester.widget<Text>(
      find.byKey(const Key('club-subscription-trial-note')),
    );
    expect(note.data, contains('20/01/2027'));
    expect(note.data, contains('12 mois'));
    expect(note.data, contains('7 jours'));
  });

  testWidgets('retour de Stripe : le message de remerciement s’affiche', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionProvider.overrideWith((ref) async => null),
          clubInvoicesProvider.overrideWith((ref) async => const []),
          clubCreditNotesProvider.overrideWith((ref) async => const []),
          clubStorageUsageProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(
          home: ClubSubscriptionPage(paymentReturn: PaymentReturn.paid),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('club-payment-return')), findsOneWidget);
    expect(find.textContaining('Paiement reçu par Stripe'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('abonnement déjà à jour : on ne fait plus attendre', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionProvider.overrideWith(
            (ref) async => const ClubSubscription(
              state: ClubSubscriptionState.active,
              trialEndsAt: null,
              trialDaysLeft: 0,
              currentPeriodEnd: null,
              billablePlayers: 24,
              basePriceCents: 7900,
              yearlyAmountCents: 7900,
            ),
          ),
          clubInvoicesProvider.overrideWith((ref) async => const []),
          clubCreditNotesProvider.overrideWith((ref) async => const []),
          clubStorageUsageProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(
          home: ClubSubscriptionPage(paymentReturn: PaymentReturn.paid),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Merci ! Ton paiement est reçu.'), findsOneWidget);
    expect(find.textContaining('quelques instants'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  test('lit le retour de la page de paiement', () {
    expect(paymentReturnFrom('merci'), PaymentReturn.paid);
    expect(paymentReturnFrom('annule'), PaymentReturn.canceled);
    expect(paymentReturnFrom(null), PaymentReturn.none);
  });
}
