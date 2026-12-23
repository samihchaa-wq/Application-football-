import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/admin/presentation/card_payment_button.dart';
import 'package:petit_filet/features/admin/presentation/club_subscription_section.dart';
import 'package:petit_filet/features/club/data/club_contract_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeSubscriptionRepository repository;
  late List<Uri> opened;
  // Ce que le serveur répond ; peut changer pendant que l'écran est ouvert.
  late ClubSubscription current;

  setUp(() {
    repository = _FakeSubscriptionRepository();
    opened = [];
  });

  Future<void> pump(WidgetTester tester, ClubSubscription subscription) async {
    current = subscription;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubSubscriptionRepositoryProvider.overrideWithValue(repository),
          openPaymentPageProvider.overrideWithValue((url) async {
            opened.add(url);
            return true;
          }),
          clubSubscriptionProvider.overrideWith((ref) async => current),
          clubStorageUsageProvider.overrideWith((ref) async => null),
          clubContractProvider.overrideWith(
            (ref) async =>
                const ClubContract(acceptedVersion: clubContractVersion),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ClubSubscriptionSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ClubSubscription subscription({
    required ClubSubscriptionState state,
    DateTime? periodEnd,
    DateTime? suspensionOn,
  }) =>
      ClubSubscription(
        state: state,
        trialEndsAt: null,
        trialDaysLeft: 0,
        currentPeriodEnd: periodEnd,
        billablePlayers: 20,
        basePriceCents: 7900,
        yearlyAmountCents: 7900,
        suspensionOn: suspensionOn,
      );

  testWidgets('la carte d’abonnement prend toute la largeur', (tester) async {
    await pump(tester, subscription(state: ClubSubscriptionState.toPay));
    final card = tester.getSize(
      find.byKey(const Key('club-subscription-card')),
    );
    final page = tester.getSize(find.byType(ClubSubscriptionSection));
    expect(card.width, page.width);
  });

  testWidgets('à régler : l’admin paie par carte le montant du serveur', (
    tester,
  ) async {
    await pump(
      tester,
      subscription(state: ClubSubscriptionState.toPay),
    );
    final button = find.byKey(const Key('club-pay-by-card'));
    expect(find.text('Payer 79\u00a0€ par carte'), findsOneWidget);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(repository.cardPayments, 1);
    expect(opened, [Uri.parse('https://checkout.stripe.com/c/test')]);
  });

  testWidgets('paiement indisponible : le message est affiché', (
    tester,
  ) async {
    repository.failCardPayment = true;
    await pump(tester, subscription(state: ClubSubscriptionState.toPay));
    final button = find.byKey(const Key('club-pay-by-card'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(
      find.text('Le paiement par carte est indisponible pour le moment.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'un autre administrateur a payé entre-temps : l’écran se met à jour',
      (tester) async {
    await pump(tester, subscription(state: ClubSubscriptionState.toPay));
    current = subscription(
      state: ClubSubscriptionState.active,
      periodEnd: DateTime.now().add(const Duration(days: 365)),
    );
    repository.failCardPayment = true;
    final button = find.byKey(const Key('club-pay-by-card'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Abonnement actif'), findsOneWidget);
    expect(button, findsNothing);
  });

  testWidgets('abonnement payé loin de l’échéance : pas de bouton de paiement',
      (tester) async {
    await pump(
      tester,
      subscription(
        state: ClubSubscriptionState.active,
        periodEnd: DateTime.now().add(const Duration(days: 300)),
      ),
    );
    expect(find.byKey(const Key('club-pay-by-card')), findsNothing);
  });

  testWidgets('essai terminé : l’admin voit la date de suspension', (
    tester,
  ) async {
    await pump(
      tester,
      subscription(
        state: ClubSubscriptionState.toPay,
        suspensionOn: DateTime(2026, 12, 3, 12),
      ),
    );
    expect(find.text('Essai gratuit terminé'), findsOneWidget);
    expect(
      find.text(
        'Sans paiement, l’accès du club sera suspendu à partir du '
        '03/12/2026. Les données sont conservées.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('abonnement payé loin de l’échéance : aucune alerte', (
    tester,
  ) async {
    final end = DateTime.now().add(const Duration(days: 200));
    await pump(
      tester,
      subscription(
        state: ClubSubscriptionState.active,
        periodEnd: end,
        suspensionOn: end.add(const Duration(days: 15)),
      ),
    );
    expect(find.textContaining('Payé jusqu’au'), findsOneWidget);
    expect(
      find.byKey(const Key('club-subscription-suspension-warning')),
      findsNothing,
    );
  });

  testWidgets('échéance proche : rappel de renouvellement et de suspension', (
    tester,
  ) async {
    final end = DateTime.now().add(const Duration(days: 10));
    await pump(
      tester,
      subscription(
        state: ClubSubscriptionState.active,
        periodEnd: end,
        suspensionOn: end.add(const Duration(days: 15)),
      ),
    );
    expect(
      find.text(
        'L’abonnement arrive à échéance : pense à le renouveler.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('club-subscription-suspension-warning')),
      findsOneWidget,
    );
  });

  testWidgets('année payée finie : jamais « Abonnement actif »', (
    tester,
  ) async {
    final end = DateTime.now().subtract(const Duration(days: 2));
    await pump(
      tester,
      subscription(
        state: ClubSubscriptionState.active,
        periodEnd: end,
        suspensionOn: end.add(const Duration(days: 7)),
      ),
    );
    expect(find.text('Abonnement terminé'), findsOneWidget);
    expect(find.text('Abonnement actif'), findsNothing);
    expect(find.text('Règle une nouvelle année pour garder l’accès.'),
        findsOneWidget);
    expect(find.byType(CardPaymentButton), findsOneWidget);
  });

  testWidgets('à régler : l’admin voit l’adresse où écrire pour payer', (
    tester,
  ) async {
    await pump(
      tester,
      subscription(
        state: ClubSubscriptionState.toPay,
        suspensionOn: DateTime(2026, 12, 3, 12),
      ),
    );
    expect(find.byKey(const Key('support-contact-email')), findsOneWidget);
    expect(find.text('contact@petitfilet.fr'), findsOneWidget);
    expect(find.byKey(const Key('support-contact-button')), findsOneWidget);
  });

  testWidgets('abonnement actif loin de l’échéance : pas d’adresse affichée', (
    tester,
  ) async {
    await pump(
      tester,
      subscription(
        state: ClubSubscriptionState.active,
        periodEnd: DateTime.now().add(const Duration(days: 300)),
        suspensionOn: DateTime.now().add(const Duration(days: 315)),
      ),
    );
    expect(find.byKey(const Key('support-contact-email')), findsNothing);
  });
}

class _FakeSubscriptionRepository implements ClubSubscriptionRepository {
  int cardPayments = 0;
  bool failCardPayment = false;

  @override
  Future<Uri> startCardPayment() async {
    cardPayments += 1;
    if (failCardPayment) {
      throw UserFacingError(
        'Le paiement par carte est indisponible pour le moment.',
      );
    }
    return Uri.parse('https://checkout.stripe.com/c/test');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
