import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'dart:async';

import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/club/data/club_identity_cache.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Étend la garde d'identité multiclub déjà présente dans Petit Filet, avec
/// le provider du club : les changements distants peuvent aussi la relancer.
final clubIdentitySyncProvider = Provider<void>((ref) {
  final sessionIdentity = ref.watch(clubSessionIdentityProvider);
  var disposed = false;
  var generation = 0;
  ref.onDispose(() => disposed = true);

  /// L'habillage restauré au lancement appartient au compte de la session
  /// restaurée : tant que le serveur n'a pas répondu, on le garde au lieu de
  /// repasser par les couleurs par défaut (flash au démarrage).
  bool keepsRestoredIdentity() {
    final restored = ClubIdentityCache.restoredUserId;
    if (restored == null) return false;
    if (sessionIdentity == restored) return true;
    if (sessionIdentity != null) return false;
    try {
      return Supabase.instance.client.auth.currentUser?.id == restored;
    } catch (_) {
      return false;
    }
  }

  void reset({bool force = false}) {
    if (!force && keepsRestoredIdentity()) return;
    ClubIdentityCache.restoredUserId = null;
    ClubIdentity.reset();
    AppTheme.resetClubColors();
    ClubKits.reset();
    ClubTime.reset();
  }

  // Le changement de session efface l'identité précédente avant le prochain
  // rendu. Les réponses de l'ancien provider ne sont plus écoutées.
  unawaited(
    Future<void>.microtask(() {
      if (disposed) return;
      KitPhotos.reset();
      reset();
    }),
  );

  // Une panne garde les photos déjà connues ; sans elles, tout le monde a sa
  // photo habituelle.
  ref.listen<AsyncValue<Object?>>(kitPhotosProvider, (_, next) {
    if (next.isLoading || next.hasError) return;
    unawaited(
      Future<void>.microtask(() {
        if (!disposed) KitPhotos.setFromJson(next.value);
      }),
    );
  }, fireImmediately: true);

  ref.listen<AsyncValue<Club>>(myClubProvider, (_, next) {
    final currentGeneration = ++generation;
    if (next.isLoading) return;
    unawaited(
      Future<void>.microtask(() {
        if (disposed || currentGeneration != generation) return;
        final club = next.valueOrNull;
        if (next.hasError) {
          // Panne passagère : l'habillage restauré reste affiché.
          reset();
          return;
        }
        if (club == null) {
          // Le serveur a répondu : pas de club, la copie n'a plus lieu d'être.
          reset(force: true);
          return;
        }
        ClubIdentityCache.restoredUserId = null;
        unawaited(
          ClubIdentityCache.save(
            sessionIdentity,
            name: club.name,
            shortName: club.shortName,
            logoUrl: ref.read(clubRepositoryProvider).logoUrl(club),
          ),
        );
        ClubIdentity.set(name: club.name, shortName: club.shortName);
        applyClubColors(club);
        ClubKits.setFromJson(club.kits);
        ClubTime.use(club.timezone);
        unawaited(ServerClock.sync(() => ref.read(supabaseClientProvider)));
        ClubIdentity.setLogoUrl(ref.read(clubRepositoryProvider).logoUrl(club));
      }),
    );
  }, fireImmediately: true);
});

/// Tous les clubs partagent les mêmes couleurs : celles de Petit Filet.
/// Les couleurs enregistrées en base ne sont plus appliquées.
void applyClubColors(Club club) {
  AppTheme.resetClubColors();
  ClubKits.setClubColors();
}
