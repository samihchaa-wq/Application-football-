import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';

/// Le club rouvre (abonnement réglé) : tout ce que le serveur a refusé pendant
/// la suspension est relu. Sinon l'appli resterait à moitié vide jusqu'au
/// prochain lancement.
final clubAccessSyncProvider = Provider<void>((ref) {
  if (ref.watch(clubSessionIdentityProvider) == null) return;
  ref.listen<AsyncValue<ClubAccess>>(myClubAccessProvider, (previous, next) {
    if (previous?.valueOrNull?.suspended != true) return;
    if (next.isLoading || next.valueOrNull?.suspended != false) return;
    ref.invalidate(featureFlagsControllerProvider);
    ref.read(featureFlagsConfigurationRefreshProvider)();
  });
});
