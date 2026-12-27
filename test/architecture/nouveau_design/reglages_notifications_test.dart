// Paramètres, puis Notifications : les 7 situations de la maquette.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/badge_inbox_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/notifications_page.dart';
import 'package:petit_filet/features/preferences/data/preferences_repository.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';

import 'photo_outils.dart';

class _Boite implements NotificationInboxRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Un téléphone qui bloque les notifications dans ses réglages.
class _Bloque implements PushSubscriptionsRepository {
  @override
  Future<bool> enable() async => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  photographie('reglages-notifications', (t) async {
    for (final (nom, admin, recoit, pause, modules, sait) in [
      ('notifs-joueur', false, true, false, null, true),
      ('notifs-admin', true, true, false, null, true),
      ('notifs-coupees', false, false, false, null, true),
      ('notifs-bloquees', false, false, false, null, true),
      ('notifs-indisponibles', false, false, false, null, false),
      (
        'notifs-moins',
        false,
        true,
        false,
        const ClubModules({'predictions': false, 'badges': false}),
        true,
      ),
      ('notifs-pause', true, true, true, null, true),
    ]) {
      telephone(t, 1000);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        appli(
          const NotificationSettingsPage(),
          onglet: 0,
          reglages: <Override>[
            pushStatusProvider.overrideWith(
              (ref) async => (supported: sait, subscribed: recoit),
            ),
            pushSubscriptionsRepositoryProvider.overrideWithValue(_Bloque()),
            appPreferencesProvider
                .overrideWith((ref) async => const AppPreferences()),
            clubModulesProvider.overrideWith(
              (ref) async => modules ?? const ClubModules.allEnabled(),
            ),
            isAdminViewProvider.overrideWithValue(admin),
            adminAvailabilityChangeNotificationProvider
                .overrideWith((ref) async => true),
            notificationsPausedProvider.overrideWith((ref) async => pause),
            hasUnseenBadgeProvider.overrideWith((ref) async => false),
            seasonWrappedStateProvider.overrideWith(
              (ref) async => const SeasonWrappedState.unavailable(),
            ),
            notificationInboxRepositoryProvider.overrideWithValue(_Boite()),
          ],
        ),
      );
      await attends(t);
      if (nouveau) {
        // Ce que le club n'utilise pas disparaît.
        for (final n in ['Rappel pronostic', 'Badge débloqué']) {
          expect(find.text(n), modules == null ? findsOneWidget : findsNothing);
        }
        if (nom == 'notifs-bloquees') {
          await t.tap(find.text('Recevoir les notifications'));
          await attends(t);
          expect(
            find.textContaining('Notifications bloquées sur ce téléphone'),
            findsOneWidget,
          );
        }
        // Éteints, les mots passent en gris : ils restent bien lisibles.
        final mot = find.text('Composition en ligne');
        expect(
          t.widget<Text>(mot).style!.color,
          recoit && sait ? NuitCouleurs.encre : NuitCouleurs.gris,
        );
      }
      await photo(t, nom);
    }
  });
}
