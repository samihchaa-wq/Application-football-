import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/features/club/data/club_identity_cache.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/presentation/club_identity_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Le nouveau design est celui de tout le monde : visiteur, nouveau compte,
/// nouveau club. Un club éteint exprès garde l'ancien.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ClubIdentityCache.restoredUserId = null;
    NouveauDesign.regle(actif: false);
  });
  tearDown(() => NouveauDesign.regle(actif: false));

  Future<void> synchronise(Club? club) async {
    final container = ProviderContainer(
      overrides: [
        clubSessionIdentityProvider.overrideWith((ref) => null),
        myClubProvider.overrideWith(
            (ref) async => club ?? (throw StateError('sans club'))),
      ],
    );
    addTearDown(container.dispose);
    container.listen(clubIdentitySyncProvider, (_, __) {});
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('au départ, avant toute réponse du serveur : le nouveau', () {
    expect(NouveauDesign.auDepart, isTrue);
  });

  test('un visiteur ou un compte sans club a le nouveau', () async {
    await synchronise(null);
    expect(NouveauDesign.actif, isTrue);
  });

  test('une copie de l’appareil sans cette information : le nouveau', () async {
    SharedPreferences.setMockInitialValues({
      'club_identity_v1_u1': '{"name":"FC Test","short":"FCT","logo":null}',
    });
    await ClubIdentityCache.restore('u1');
    expect(NouveauDesign.actif, isTrue);
  });

  test('un club éteint exprès garde l’ancien, copie comprise', () async {
    await ClubIdentityCache.save('u1', name: 'FC Test', shortName: 'FCT');
    NouveauDesign.regle(actif: true);
    await ClubIdentityCache.restore('u1');
    expect(NouveauDesign.actif, isFalse);
  });
}
