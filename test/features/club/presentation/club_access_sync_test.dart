import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/club/presentation/club_access_sync.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';

void main() {
  test('tout est relu quand le club rouvre, et seulement à ce moment',
      () async {
    const open = ClubAccess();
    const suspended = ClubAccess(suspended: true, unpaid: true);
    Object answer = open;
    var refreshes = 0;
    final container = ProviderContainer(overrides: [
      clubSessionIdentityProvider.overrideWithValue('compte'),
      myClubAccessProvider.overrideWith((ref) async {
        final value = answer;
        if (value is ClubAccess) return value;
        throw value;
      }),
      featureFlagsConfigurationRefreshProvider
          .overrideWithValue(() => refreshes++),
    ]);
    addTearDown(container.dispose);
    container.listen(clubAccessSyncProvider, (_, __) {});

    Future<void> readAgain(Object value) async {
      answer = value;
      container.invalidate(myClubAccessProvider);
      await container
          .read(myClubAccessProvider.future)
          .then<void>((_) {}, onError: (_) {});
    }

    await container.read(myClubAccessProvider.future);
    await readAgain(open);
    await readAgain(suspended);
    expect(refreshes, 0);

    // Un souci réseau pendant la suspension ne rouvre rien.
    await readAgain(StateError('réseau indisponible'));
    expect(refreshes, 0);
    expect(container.read(myClubAccessProvider).valueOrNull, suspended);

    await readAgain(open);
    expect(refreshes, 1);

    await readAgain(open);
    expect(refreshes, 1);
  });
}
