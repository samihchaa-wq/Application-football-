import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_snapshot.dart';
import 'package:petit_filet/features/platform/presentation/platform_billing_panel.dart';

void main() {
  for (final status in ['pending', 'requires_action', 'succeeded']) {
    testWidgets('retrait d’accès demandé avec remboursement $status',
        (tester) async {
      final writes = <String>[];
      final billing = PlatformBillingRepository((name, args) async {
        if (name == 'platform_club_billing') {
          return {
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
          };
        }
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
      tester.view.physicalSize = const Size(640, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          platformBillingRepositoryProvider.overrideWithValue(billing)
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: PlatformBillingPanel(
                team: PlatformTeam(
                    id: 'test',
                    name: 'FC Exemple',
                    status: 'active',
                    members: 11),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final open = find.byKey(const ValueKey('platform-refund-paiement'));
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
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
}
