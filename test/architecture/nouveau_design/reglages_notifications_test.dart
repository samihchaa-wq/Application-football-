// Les photos d'aujourd'hui : Paramètres, puis Notifications (les réglages).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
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

void main() {
  photographie('reglages-notifications', (t) async {
    for (final (nom, admin, recoit, pause) in [
      ('notifs-joueur', false, true, false),
      ('notifs-admin', true, true, false),
      ('notifs-coupees', false, false, false),
      ('notifs-pause', true, true, true),
    ]) {
      telephone(t);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appli(const NotificationSettingsPage(),
          onglet: 0,
          reglages: <Override>[
            pushStatusProvider.overrideWith(
                (ref) async => (supported: true, subscribed: recoit)),
            appPreferencesProvider
                .overrideWith((ref) async => const AppPreferences()),
            clubModulesProvider
                .overrideWith((ref) async => const ClubModules.allEnabled()),
            isAdminViewProvider.overrideWithValue(admin),
            adminAvailabilityChangeNotificationProvider
                .overrideWith((ref) async => true),
            notificationsPausedProvider.overrideWith((ref) async => pause),
            hasUnseenBadgeProvider.overrideWith((ref) async => false),
            seasonWrappedStateProvider.overrideWith(
                (ref) async => const SeasonWrappedState.unavailable()),
            notificationInboxRepositoryProvider.overrideWithValue(_Boite()),
          ]));
      await attends(t);
      await photo(t, nom);
    }
  });
}
