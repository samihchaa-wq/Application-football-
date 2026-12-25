// Les photos d'aujourd'hui : Paramètres (joueur, responsable) et Notifications (cloche).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/more/presentation/calendar_subscription_tile.dart';
import 'package:petit_filet/features/more/presentation/more_page.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/notifications_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'photo_outils.dart';

class _Compte implements AuthRepository {
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  bool get hasSession => true;
  @override
  bool get currentUserHasNoClub => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Etat extends AuthController {
  _Etat(AuthRole role) : super(_Compte()) {
    state = AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'm',
        username: 'karim.benali',
        firstName: 'Karim',
        lastName: 'Benali',
        role: role,
        isGoalkeeper: false,
        isActive: true,
        mustChangePassword: false,
      ),
    );
  }
}

class _Boite implements NotificationInboxRepository {
  _Boite(this.l, {this.panne = false});
  final List<NotificationHistoryEntry> l;
  final bool panne;
  @override
  Future<List<NotificationHistoryEntry>> fetchHistory() async =>
      panne ? throw TimeoutException('réseau') : l;
  @override
  Future<int> unreadCount() async => 0;
  @override
  Future<int> markAllRead() async => 0;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

NotificationHistoryEntry _n(
        int id, String kind, String titre, String texte, DateTime d,
        {bool lu = true}) =>
    NotificationHistoryEntry(
      id: id,
      kind: kind,
      title: titre,
      body: texte,
      createdAt: d,
      url: '.',
      readAt: lu ? d : null,
    );

List<Override> _r(AuthRole role) => [
      authControllerProvider.overrideWith((ref) => _Etat(role)),
      sportsManagementEnabledProvider.overrideWithValue(true),
      supabaseClientProvider.overrideWithValue(
        supabase.SupabaseClient('https://exemple.supabase.co', 'x',
            authOptions:
                const supabase.AuthClientOptions(autoRefreshToken: false)),
      ),
      clubSubscriptionProvider.overrideWith(
        (ref) async => ClubSubscription.fromJson(const {'state': 'active'}),
      ),
      calendarSubscriptionLinkProvider
          .overrideWithValue(() async => Uri.parse('https://example.com/x')),
    ];

void main() {
  photographie('parametres', (t) async {
    telephone(t, 1300);
    await t.pumpWidget(appli(const MorePage(),
        onglet: 0, reglages: _r(AuthRole.pronostiqueur)));
    await attends(t);
    await photo(t, 'parametres');
    telephone(t);
    await t.pumpWidget(appli(const MorePage(),
        onglet: 0, reglages: _r(AuthRole.pronostiqueur)));
    await attends(t);
    await t.tap(find.text('Synchroniser mon calendrier'));
    await attends(t);
    await photo(t, 'calendrier-feuille');
    await t.pumpWidget(appli(const MorePage(),
        onglet: 0, reglages: _r(AuthRole.pronostiqueur)));
    await attends(t);
    await t.tap(find.text('Installer l’appli sur mon téléphone'));
    await attends(t);
    await photo(t, 'installer');
    telephone(t, 1500);
    await t.pumpWidget(
        appli(const MorePage(), onglet: 0, reglages: _r(AuthRole.admin)));
    await attends(t);
    await photo(t, 'parametres-admin');
  });

  photographie('notifications', (t) async {
    telephone(t);
    Future<void> prend(String nom, _Boite b) async {
      await t.pumpWidget(appli(const NotificationsPage(), onglet: 0, reglages: [
        ..._r(AuthRole.pronostiqueur),
        notificationInboxRepositoryProvider.overrideWithValue(b),
        unreadNotificationCountProvider.overrideWith((ref) async => 0),
      ]));
      await attends(t);
      await photo(t, nom);
    }

    // Les cinq messages de la capture de l'audit. L'appli lit ces heures comme de l'UTC : une de moins ici.
    await prend(
        'notifications',
        _Boite([
          _n(
              1,
              'availability_open',
              'Disponibilité',
              'Es-tu disponible pour le match du 10/01 contre AS Montcornu à 10h00 ?',
              DateTime(2027, 1, 8, 17, 38)),
          _n(
              2,
              'composition',
              'Les compositions sont en ligne',
              'Les compositions du match entre nous du 13/01 sont prêtes.',
              DateTime(2027, 1, 8, 15, 7)),
          _n(
              3,
              'custom',
              'Galette du club',
              'Rendez-vous au club-house à 19h30.',
              DateTime(2027, 1, 8, 14, 57),
              lu: false),
          _n(
              4,
              'motm',
              'Fin du match',
              'Étoile Sportive de Valbrume-Tilleuls 3 - 1 Racing Corvenoire\n'
                  'Pense à voter pour l’Homme du match.',
              DateTime(2026, 12, 20, 14, 44)),
          _n(
              5,
              'convocation',
              'Tu es convoqué',
              'Ta place est confirmée pour le match du 20/12 contre Racing Corvenoire.',
              DateTime(2026, 12, 19, 14, 23)),
        ]));
    await prend('notifications-vide', _Boite([]));
    await prend('notifications-panne', _Boite([], panne: true));
    await prend(
        'notifications-effacer',
        _Boite([
          _n(1, 'badge', 'Badge débloqué', 'Tu as débloqué « Série de 5 ».',
              DateTime(2026, 12, 20, 21, 10)),
        ]));
    if (nouveau) {
      await t.tap(find.bySemanticsLabel('Supprimer des notifications'));
      await attends(t);
    }
    await t.tap(find.text('Effacer toutes'));
    await attends(t);
    await photo(t, 'notifications-effacer');
  });
}
