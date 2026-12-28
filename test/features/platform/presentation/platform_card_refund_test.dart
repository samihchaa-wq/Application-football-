import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_snapshot.dart';
import 'package:petit_filet/features/platform/presentation/platform_billing_panel.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionsHttpException;

void main() {
  Future<dynamic> billingJson(String name) async =>
      name == 'platform_club_billing'
          ? {
              'base_price_cents': 7900,
              'payments': [
                {
                  'id': 'paiement',
                  'amount_cents': 7900,
                  'method': 'carte',
                  'received_on': '2026-10-12',
                  'refundable_by_card': true,
                  'period_end': '2027-10-12',
                },
              ],
            }
          : null;

  Future<void> openRefund(
    WidgetTester tester,
    PlatformBillingRepository billing,
  ) async {
    tester.view.physicalSize = const Size(640, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [platformBillingRepositoryProvider.overrideWithValue(billing)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PlatformClubNuit(
              team: const PlatformTeam(
                id: 'test',
                name: 'FC Exemple',
                status: 'active',
                members: 11,
              ),
              now: DateTime.utc(2026, 12, 1),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    for (final cle in [
      'platform-payment-paiement',
      'platform-refund-paiement'
    ]) {
      final ligne = find.byKey(ValueKey(cle));
      await tester.ensureVisible(ligne);
      await tester.pumpAndSettle();
      await tester.tap(ligne);
      await tester.pumpAndSettle();
    }
  }

  for (final status in ['pending', 'requires_action', 'succeeded']) {
    testWidgets('retrait d’accès demandé avec remboursement $status',
        (tester) async {
      final writes = <String>[];
      final billing = PlatformBillingRepository((name, args) async {
        if (name == 'platform_club_billing') return billingJson(name);
        writes.add(name);
        return null;
      }, invoke: (name, args) async {
        writes.add(name);
        return {
          'refunded': status == 'succeeded',
          'recorded': status == 'succeeded',
          'stripe_status': status,
        };
      });
      await openRefund(tester, billing);
      await tester.tap(find.byKey(const Key('platform-refund-remove-access')));
      await tester.pumpAndSettle();
      final save = find.byKey(const Key('platform-refund-save'));
      await tester.tap(save);
      await tester.pumpAndSettle();
      if (status == 'succeeded') {
        expect(writes, ['stripe-refund', 'platform_set_club_access']);
      } else {
        expect(writes, ['stripe-refund']);
        expect(find.textContaining('Ne le relance pas'), findsOneWidget);
        expect(save, findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('un nouvel essai ne rejoue que ce qui a pu partir',
      (tester) async {
    final ids = <String>[];
    // Réseau coupé, puis refus définitif, puis refus définitif.
    final answers = <Object>[
      TimeoutException('réseau'),
      for (var i = 0; i < 2; i++)
        const FunctionsHttpException(status: 502, details: {
          'error': 'Le remboursement a échoué ou a été annulé sur Stripe.',
          'stripe_status': 'failed',
        }),
    ];
    final billing = PlatformBillingRepository(
      (name, args) => billingJson(name),
      invoke: (name, body) async {
        ids.add(body['request_id'] as String);
        throw answers.removeAt(0);
      },
    );
    await openRefund(tester, billing);
    final save = find.byKey(const Key('platform-refund-save'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(save);
      await tester.pumpAndSettle();
    }
    expect(
      find.text('Le remboursement a échoué ou a été annulé sur Stripe.'),
      findsOneWidget,
    );
    expect(ids, hasLength(3));
    // La demande coupée a pu aboutir : même identifiant, pas de double.
    expect(ids[1], ids[0]);
    // Refus définitif : nouvelle demande, sinon Stripe redonne le même refus.
    expect(ids[2], isNot(ids[1]));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
