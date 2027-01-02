import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('les montants sont écrits à la française', () {
    expect(formatEuros(1000), '10 €');
    expect(formatEuros(125000), '1 250 €');
    expect(formatEuros(1250), '12,50 €');
    expect(formatEuros(0), '0 €');
  });

  test('les tailles de fichiers sont lisibles', () {
    expect(formatBytes(0), '0 Mo');
    expect(formatBytes(200 * 1024 * 1024), '200 Mo');
    expect(formatBytes(1536 * 1024 * 1024), '1,5 Go');
  });

  test('l’abonnement est lu depuis la réponse du serveur', () {
    final subscription = ClubSubscription.fromJson({
      'state': 'to_pay',
      'trial_ends_at': '2026-12-11T10:00:00Z',
      'trial_days_left': 0,
      'billable_players': 18,
      'base_price_cents': 5000,
      'yearly_amount_cents': 5000,
    });
    expect(subscription.state, ClubSubscriptionState.toPay);
    expect(subscription.state.needsAttention, isTrue);
    expect(subscription.billablePlayers, 18);
    expect(subscription.yearlyAmountCents, 5000);
    expect(subscription.trialEndsAt, isNotNull);
  });

  test('seul le paiement rapproché par le serveur est confirmé', () {
    final active = ClubSubscription.fromJson({
      'state': 'active',
      'last_paid_checkout_id': 'achat-a',
    });
    expect(active.confirmsCheckout('achat-a'), isTrue);
    expect(active.confirmsCheckout('achat-b'), isFalse);
    expect(active.confirmsCheckout(null), isFalse);
    expect(active.confirmsCheckout(''), isFalse);
    expect(ClubSubscription.fromJson({}).confirmsCheckout(null), isFalse);
  });

  test('un état inconnu est traité comme un essai', () {
    expect(ClubSubscriptionState.parse('nouveau'), ClubSubscriptionState.trial);
    expect(ClubSubscriptionState.active.needsAttention, isFalse);
  });

  test('la jauge d’espace reste entre 0 et 1', () {
    expect(
      const ClubStorageUsage(usedBytes: 300, quotaBytes: 100).ratio,
      1,
    );
    expect(const ClubStorageUsage(usedBytes: 0, quotaBytes: 0).ratio, 1);
    expect(
      const ClubStorageUsage(usedBytes: 50, quotaBytes: 200).ratio,
      0.25,
    );
  });

  test('l’accès du club est relu quand un autre compte se connecte', () async {
    final account = StateProvider<String?>((ref) => 'compte-suspendu');
    late final ProviderContainer container;
    final fake = _FakeAccessRepository({
      'compte-suspendu': const ClubAccess(suspended: true, unpaid: true),
      'compte-ouvert': const ClubAccess(),
    }, () => container.read(account));
    container = ProviderContainer(
      overrides: [
        clubSessionIdentityProvider.overrideWith((ref) => ref.watch(account)),
        clubSubscriptionRepositoryProvider.overrideWithValue(fake),
      ],
    );
    addTearDown(container.dispose);

    expect(
        (await container.read(myClubAccessProvider.future)).suspended, isTrue);
    container.read(account.notifier).state = 'compte-ouvert';
    expect(
        (await container.read(myClubAccessProvider.future)).suspended, isFalse);
  });

  test('un club fermé à la main n’est pas présenté comme impayé', () {
    ClubAccess read(Map<String, dynamic> json) => ClubAccess.fromJson(json);
    expect(read({'status': 'active', 'reason': null}).suspended, isFalse);
    final unpaid = read({'status': 'suspended', 'reason': 'unpaid'});
    expect((unpaid.suspended, unpaid.unpaid), (true, true));
    final closed = read({'status': 'suspended', 'reason': null});
    expect((closed.suspended, closed.unpaid), (true, false));
  });
}

class _FakeAccessRepository implements ClubSubscriptionRepository {
  _FakeAccessRepository(this._byAccount, this._current);

  final Map<String, ClubAccess> _byAccount;
  final String? Function() _current;

  @override
  Future<ClubAccess> fetchMyClubAccess() async =>
      _byAccount[_current()] ?? const ClubAccess();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
