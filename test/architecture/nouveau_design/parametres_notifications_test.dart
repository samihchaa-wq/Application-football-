// Paramètres (joueur, responsable, notifications coupées) et Notifications
// (cloche, ménage, vide, panne), avec les données de la maquette.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/more/presentation/calendar_subscription_tile.dart';
import 'package:petit_filet/features/more/presentation/more_page.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/notifications_page.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/unavailability/data/player_unavailability_repository.dart';
import 'package:petit_filet/features/unavailability/domain/player_unavailability.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'accueil_outils.dart' show ListeDesMatchs, onEst;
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
        {bool lu = true, String? match, String url = 'matches/m'}) =>
    NotificationHistoryEntry(
      id: id,
      kind: kind,
      title: titre,
      body: texte,
      createdAt: ClubTime.fromWallClock(d),
      url: url,
      readAt: lu ? d : null,
      matchId: match,
    );

/// Les cinq messages de la maquette, tels que le serveur les écrit.
final _messages = [
  _n(
    1,
    'availability_open',
    'Disponibilité',
    'Es-tu disponible pour le match du 10/01 contre AS Montcornu à 10h00\u00A0?',
    DateTime(2027, 1, 8, 18, 38),
    match: 'm',
  ),
  _n(
    2,
    'composition',
    'Les compositions sont en ligne',
    'Les compositions du match entre nous du 13/01 sont prêtes.',
    DateTime(2027, 1, 8, 16, 7),
  ),
  _n(
    3,
    'custom',
    'Galette du club',
    'Rendez-vous au club-house à 19h30.',
    DateTime(2027, 1, 8, 15, 57),
    lu: false,
    url: '.',
  ),
  _n(
    4,
    'motm',
    'Fin du match',
    'Étoile Sportive de Valbrume-Tilleuls 3 - 1 Racing Corvenoire\n'
        'Pense à voter pour l’Homme du match.',
    DateTime(2026, 12, 20, 15, 44),
  ),
  _n(
    5,
    'convocation',
    'Tu es convoqué',
    'Ta place est confirmée pour le match du 20/12 contre Racing Corvenoire.',
    DateTime(2026, 12, 19, 15, 23),
  ),
];

class _Matchs extends ListeDesMatchs {
  _Matchs() : super([]) {
    state = const MatchesState(
      seasons: [
        {'id': 's', 'name': '2026-2027', 'status': 'open'},
      ],
    );
  }
}

List<Override> _r(AuthRole role, {bool coupees = false, bool absent = false}) =>
    [
      pushStatusProvider.overrideWith(
        (ref) async => (supported: true, subscribed: !coupees),
      ),
      myUnavailabilitiesProvider.overrideWith(
        (ref) async => [
          if (absent)
            PlayerUnavailability(
              id: 'u',
              startsOn: DateTime(2027, 1, 8),
              endsOn: DateTime(2027, 1, 14),
              createdAt: DateTime(2027),
              isPast: false,
              isCurrent: true,
            ),
        ],
      ),
      authControllerProvider.overrideWith((ref) => _Etat(role)),
      sportsManagementEnabledProvider.overrideWithValue(true),
      onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
      matchesControllerProvider.overrideWith((ref) => _Matchs()),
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

Future<void> _parametres(
  WidgetTester t, {
  AuthRole role = AuthRole.pronostiqueur,
  bool coupees = false,
  bool absent = false,
  double hauteur = 845,
}) async {
  telephone(t, hauteur);
  onEst(ClubTime.fromWallClock(DateTime(2027, 1, 9, 20)));
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    appli(
      const MorePage(),
      onglet: 0,
      reglages: _r(role, coupees: coupees, absent: absent),
    ),
  );
  await attends(t);
}

void main() {
  photographie('parametres', (t) async {
    await _parametres(t, absent: true, hauteur: 1300);
    if (nouveau) expect(find.text('Du 8 au 14 janvier'), findsOneWidget);
    await photo(t, 'parametres');
    await _parametres(t, coupees: true, hauteur: 1300);
    if (nouveau) expect(find.text('Coupées'), findsOneWidget);
    await photo(t, 'parametres-coupees');
    await _parametres(t);
    await t.tap(find.text('Synchroniser mon calendrier'));
    await attends(t);
    await photo(t, 'calendrier-feuille');
    await _parametres(t);
    await t.tap(find.text('Installer l’appli sur mon téléphone'));
    await attends(t);
    await photo(t, 'installer');
    await _parametres(t, role: AuthRole.admin, hauteur: 1500);
    if (nouveau) expect(find.text('2026-2027'), findsOneWidget);
    await photo(t, 'parametres-admin');
  });

  photographie('notifications', (t) async {
    telephone(t, 1200);
    Future<void> prend(String nom, _Boite b) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        appli(
          const NotificationsPage(),
          onglet: 0,
          reglages: [
            ..._r(AuthRole.pronostiqueur),
            notificationInboxRepositoryProvider.overrideWithValue(b),
            unreadNotificationCountProvider.overrideWith((ref) async => 0),
            myMatchAvailabilityProvider.overrideWith(
              (ref, id) async => MatchAvailability(
                matchId: id,
                participantId: 'p',
                seasonPlayerId: 's',
                isEligible: true,
                status: MatchAvailabilityStatus.noResponse,
                privateComment: null,
                updatedAt: null,
                availabilityState: 'open',
                opensAt: DateTime.now().subtract(const Duration(days: 1)),
                kickoffAt: DateTime.now().add(const Duration(days: 2)),
                canRespond: true,
                compositionState: 'draft',
              ),
            ),
          ],
        ),
      );
      await attends(t);
      if (nom != 'notifications-menage') await photo(t, nom);
    }

    await prend('notifications', _Boite(_messages));
    if (nouveau) {
      expect(
        find.textContaining('match du 10\u00A0janvier contre AS Montcornu'),
        findsOneWidget,
      );
      // Le score du dernier match ne se coupe pas en deux.
      expect(
        find.textContaining('3\u00A0–\u00A01 Racing Corvenoire.\nPense'),
        findsOneWidget,
      );
      await prend('notifications-menage', _Boite(_messages));
      await t.tap(find.bySemanticsLabel('Supprimer des notifications'));
      await attends(t);
      await photo(t, 'notifications-menage');
    }
    telephone(t);
    await prend('notifications-vide', _Boite([]));
    await prend('notifications-panne', _Boite([], panne: true));
    await prend(
      'notifications-effacer',
      _Boite([
        _n(
          1,
          'badge',
          'Badge débloqué',
          'Tu as débloqué « Série de 5 ».',
          DateTime(2026, 12, 20, 22, 10),
        ),
      ]),
    );
    if (nouveau) {
      await t.tap(find.bySemanticsLabel('Supprimer des notifications'));
      await attends(t);
    }
    await t.tap(find.text('Effacer toutes'));
    await attends(t);
    await photo(t, 'notifications-effacer');
  });
}
