import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';

void main() {
  Future<RecordedRefund> request(Map<String, dynamic> response) {
    final repository = PlatformBillingRepository(
      (name, args) async => fail('Aucun appel manuel attendu'),
      invoke: (name, body) async {
        expect(name, 'stripe-refund');
        expect(body['request_id'], 'demande');
        return response;
      },
    );
    return repository.refundCard(
      paymentId: 'paiement',
      amountCents: 7900,
      requestId: 'demande',
    );
  }

  for (final status in [
    'pending',
    'requires_action',
    'failed',
    'canceled',
    null,
  ]) {
    test('aucun succès ni retrait d’accès avec le statut $status', () async {
      // Même une ancienne fonction qui répond refunded=true ne suffit pas.
      await expectLater(
        request({'stripe_status': status, 'refunded': true, 'recorded': true}),
        throwsA(isA<UserFacingError>()),
      );
    });
  }

  test('demande en attente : ne pas la relancer', () async {
    await expectLater(
      request({'stripe_status': 'pending', 'refunded': false}),
      throwsA(
        isA<UserFacingError>().having(
          (e) => e.message,
          'message',
          contains('Ne le relance pas'),
        ),
      ),
    );
  });

  test('succès confirmé avec avoir ou enregistrement différé', () async {
    for (final recorded in [true, false]) {
      final result = await request({
        'stripe_status': 'succeeded',
        'refunded': true,
        'recorded': recorded,
        if (recorded) 'result': {'credit_note_number': 'AV-1'},
      });
      expect(result.recorded, recorded);
      expect(result.creditNoteNumber, recorded ? 'AV-1' : null);
    }
  });
}
