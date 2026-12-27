// L'Effectif, les membres, la liste d'attente et les invités, avec les noms de
// la maquette (docs/refonte/ecrans/effectif).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/admin_page.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_loading_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/players/data/member_contacts_repository.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/players/presentation/club_roster_page.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:petit_filet/features/sports_management/data/guest_players_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/guest_player_models.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:petit_filet/features/sports_management/presentation/admin_guests_page.dart';
import 'package:petit_filet/features/sports_management/presentation/admin_waitlist_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'accueil_outils.dart' show onEst;
import 'photo_outils.dart';

const _noms = [
  'Adam',
  'Aurélien',
  'Baptiste',
  'Corentin',
  'Driss',
  'Franck',
  'Gaël',
  'Hugo',
  'Karim',
  'Margaux',
  'Pierre-Emmanuel',
  'Rayan',
  'Samba',
  'Théo',
  'Thomas Pe.',
  'Thomas Ra.',
  'Tiago',
  'Yanis',
];

final _joueurs = [
  for (final n in _noms)
    RosterPlayer(
      id: n,
      firstName: n,
      lastName: '',
      isGoalkeeper: n == 'Yanis',
      isCoach: n == 'Franck',
      isActive: true,
      // Samba n'a pas de compte.
      linkedProfileId: n == 'Samba' ? null : n,
      linkedProfileName: null,
      linkedProfileUsername: null,
    ),
];

class _Compte implements AuthRepository {
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  bool get hasSession => false;
  @override
  bool get currentUserHasNoClub => false;
  @override
  Future<bool> isPlatformOperator() async => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Etat extends AuthController {
  _Etat({bool attend = false}) : super(_Compte()) {
    state = AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'Franck',
        firstName: 'Franck',
        lastName: '',
        role: attend ? AuthRole.pronostiqueur : AuthRole.admin,
        isGoalkeeper: false,
        isActive: !attend,
        status: attend ? 'pending' : 'active',
        mustChangePassword: false,
      ),
    );
  }
}

class _Admin implements AdminRepository {
  const _Admin({this.seul = false, this.demandes = false});

  final bool seul;
  final bool demandes;

  static AdminProfileItem _p(String n, String u, {bool attend = false}) =>
      AdminProfileItem(
        id: n,
        firstName: n.split(' ').first == 'Thomas' ? n : n.split(' ').first,
        lastName:
            n.startsWith('Thomas') || !n.contains(' ') ? '' : n.split(' ').last,
        surnom: '',
        username: u,
        passwordSet: true,
        role: n == 'Karim' || n == 'Franck' ? 'admin' : 'pronostiqueur',
        status: attend ? 'pending' : 'active',
      );

  @override
  Future<AdminDashboardData> fetchDashboard() async => AdminDashboardData(
        profiles: [
          for (final n in seul ? const ['Franck'] : _noms)
            if (n != 'Samba')
              _p(
                n,
                n
                    .toLowerCase()
                    .replaceAll('é', 'e')
                    .replaceAll('ë', 'e')
                    .replaceAll(RegExp('[^a-z]'), ''),
              ),
          if (demandes) ...[
            _p('Lucas Perrin', 'lucas.perrin', attend: true),
            _p('Mathis Roy', 'mathis.roy', attend: true),
          ],
        ],
        seasons: const [
          AdminSeasonItem(id: 's', name: '2026-2027', status: 'open'),
        ],
        openSeasonId: 's',
      );

  @override
  Future<List<AdminHistoricalPlayer>> fetchHistoricalPlayers() async => const [
        AdminHistoricalPlayer(
          id: 1,
          name: 'Baptiste',
          matchesPlayed: 41,
          goals: 6,
          linkedProfileId: 'Baptiste',
        ),
        AdminHistoricalPlayer(
          id: 2,
          name: 'Karim B.',
          matchesPlayed: 63,
          goals: 28,
          linkedProfileId: null,
        ),
        AdminHistoricalPlayer(
          id: 3,
          name: 'Rayan',
          matchesPlayed: 12,
          goals: 1,
          linkedProfileId: null,
        ),
      ];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Effectif implements RosterRepository {
  const _Effectif(this.joueurs, {this.panne = false});

  final List<RosterPlayer> joueurs;
  final bool panne;

  @override
  Future<String?> openSeasonId() async => 's';
  @override
  Future<List<RosterPlayer>> fetchRoster(String seasonId) async =>
      panne ? throw const SocketException('Failed host lookup') : joueurs;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Club implements ClubRepository {
  @override
  Future<Club> fetchMyClub() async => const Club(
        id: 'club',
        name: 'Étoile Sportive de Valbrume-Tilleuls',
        shortName: 'ES Valbrume',
        inviteCode: 'ABCDEFGH',
      );
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Telephones implements MemberContactsRepository {
  @override
  Future<Map<String, PrivateDetails>> fetchClubContacts() async => const {
        'Adam': PrivateDetails(phone: '06 00 00 00 02'),
        'Baptiste': PrivateDetails(phone: '06 00 00 00 03'),
        'Karim': PrivateDetails(phone: '06 00 00 00 01'),
        'Corentin': PrivateDetails(phone: '06 00 00 00 12'),
      };
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Boite implements NotificationInboxRepository {
  @override
  Future<int> markReadFor(List<String> kinds, {String? matchId}) async => 0;
  @override
  Future<int> unreadCount() async => 0;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _File implements SportWaitlistRepository {
  const _File({this.vide = false, this.sansMatch = false});

  final bool vide;
  final bool sansMatch;

  SportWaitlist get _liste => SportWaitlist(
        seasonId: 's',
        seasonName: '2026-2027',
        coaches: const [
          SportWaitlistCoach(seasonPlayerId: 'f', name: 'Franck')
        ],
        entries: [
          if (!vide)
            for (final (i, (n, p, a)) in const [
              ('Théo', 14, 0),
              ('Driss', 19, 0),
              ('Margaux', 25, 0),
              ('Samba', 0, 0),
              ('Pierre-Emmanuel', 21, 1),
              ('Hugo', 24, 1),
              ('Karim', 27, 2),
              ('Baptiste', 18, 3),
            ].indexed)
              SportWaitlistEntry(
                seasonPlayerId: n,
                firstName: n,
                lastName: '',
                position: i + 1,
                previousSeasonAttendanceCount: p,
                previousSeasonMatchCount: n == 'Samba' ? 0 : 28,
                currentSeasonWaitlistCount: a,
                source: 'previous_season_attendance',
              ),
        ],
      );

  @override
  Future<SportWaitlist> fetchWaitlist({String? seasonId}) async => _liste;
  @override
  Future<SportWaitlist> fetchWaitlistReadOnly({String? seasonId}) async =>
      _liste;
  @override
  Future<List<AdminSportMatch>> fetchUpcomingMatches() async => [
        if (!sansMatch)
          for (final (i, n, d) in [
            ('5', 'AS Montcornu', DateTime(2027, 1, 10, 10)),
            (
              '7',
              'Olympique de Saint-Aubin-les-Tilleuls',
              DateTime(2027, 1, 17, 10),
            ),
            ('9', 'Racing Corvenoire', DateTime(2027, 2, 7, 10)),
          ])
            AdminSportMatch(
              id: i,
              opponentName: n,
              kickoffAt: ClubTime.fromWallClock(d),
            ),
      ];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Invites implements GuestPlayersRepository {
  const _Invites({this.un = false});

  /// Léo est déjà dans le match.
  final bool un;

  @override
  Future<GuestCatalog> fetchCatalog({bool includeArchived = true}) async =>
      GuestCatalog(
        guests: [
          for (final (i, p, n) in const [
            ('l', 'Léo', 'Martel'),
            ('s', 'Sacha', 'Morin'),
            ('e', 'Enzo', 'Vidal'),
            ('n', 'Noé', 'Castel'),
          ])
            GuestPlayer(
              id: i,
              firstName: p,
              lastName: n,
              displayName: '$p $n',
              isGoalkeeper: i == 's',
              isReusable: i != 'n',
            ),
        ],
      );
  @override
  Future<MatchGuests> fetchMatchGuests(String matchId) async => MatchGuests(
        matchId: matchId,
        guests: [
          if (un)
            const MatchGuestParticipant(
              participantId: 'p',
              guestPlayerId: 'l',
              firstName: 'Léo',
              lastName: 'Martel',
              displayName: 'Léo Martel',
              isGoalkeeper: false,
              isReusable: true,
              selectionStatus: 'undecided',
            ),
        ],
      );
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  Future<void> ouvre(
    WidgetTester t,
    Widget page, {
    List<Override> plus = const [],
    int? onglet = 0,
    double hauteur = 845,
    bool attend = false,
  }) async {
    telephone(t, hauteur);
    onEst(ClubTime.fromWallClock(DateTime(2027, 1, 4, 18)));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      appli(
        page,
        onglet: onglet,
        reglages: [
          authControllerProvider.overrideWith((ref) => _Etat(attend: attend)),
          clubRepositoryProvider.overrideWithValue(_Club()),
          memberContactsRepositoryProvider.overrideWithValue(_Telephones()),
          notificationInboxRepositoryProvider.overrideWithValue(_Boite()),
          ...plus,
        ],
      ),
    );
    await attends(t);
  }

  Override effectif(List<RosterPlayer> l, {bool panne = false}) =>
      rosterRepositoryProvider.overrideWithValue(_Effectif(l, panne: panne));

  photographie('effectif, la liste d’un joueur', (t) async {
    if (!nouveau) return;
    await ouvre(t, const ClubRosterPage(), plus: [effectif(_joueurs)]);
    await photo(t, 'effectif');
    await ouvre(t, const ClubRosterPage(), plus: [effectif(const [])]);
    await photo(t, 'effectif-vide');
    await ouvre(
      t,
      const ClubRosterPage(),
      plus: [effectif(const [], panne: true)],
    );
    expect(
      find.text('L’effectif n’a pas pu s’ouvrir. Réessaie.'),
      findsOneWidget,
    );
    await photo(t, 'effectif-panne');
  });

  photographie('effectif, le compte en attente', (t) async {
    if (!nouveau) return;
    await ouvre(
      t,
      const AuthLoadingPage(),
      onglet: null,
      attend: true,
    );
    await photo(t, 'attente-compte');
  });

  photographie('effectif, les membres', (t) async {
    if (!nouveau) return;
    Future<void> membres(String nom, _Admin a, {double hauteur = 845}) async {
      await ouvre(
        t,
        const AdminPage(),
        hauteur: hauteur,
        plus: [
          adminRepositoryProvider.overrideWithValue(a),
          effectif([
            for (final p in _joueurs)
              if (!a.seul || p.id == 'Franck') p,
          ]),
        ],
      );
      await photo(t, nom);
    }

    await membres('demandes', const _Admin(demandes: true));
    await membres('membres', const _Admin(demandes: true));
    await t.tap(find.textContaining('Validés'));
    await attends(t);
    await photo(t, 'membres');
    await membres('membres-seul', const _Admin(seul: true));
    for (final (n, nom) in const [
      ('Baptiste', 'membre'),
      ('Samba', 'membre-sans'),
      ('Franck', 'membre-moi'),
    ]) {
      await membres('membres-seuls', const _Admin(), hauteur: 3000);
      await t.tap(find.text(n));
      await attends(t);
      telephone(t);
      await attends(t);
      await photo(t, nom);
    }
  });

  photographie('effectif, la liste d’attente', (t) async {
    if (!nouveau) return;
    for (final (nom, admin, vide) in const [
      ('file', false, false),
      ('file-admin', true, false),
      ('file-vide', true, true),
    ]) {
      await ouvre(
        t,
        AdminWaitlistPage(editable: admin),
        plus: [
          effectif(_joueurs),
          sportWaitlistRepositoryProvider.overrideWithValue(_File(vide: vide)),
        ],
      );
      await photo(t, nom);
    }
  });

  photographie('effectif, les invités', (t) async {
    if (!nouveau) return;
    for (final (nom, un, sansMatch) in const [
      ('invites', true, false),
      ('invites-aucun', false, false),
      ('invites-sans-match', false, true),
    ]) {
      await ouvre(
        t,
        const AdminGuestsPage(),
        onglet: 1,
        plus: [
          effectif(_joueurs),
          sportWaitlistRepositoryProvider
              .overrideWithValue(_File(sansMatch: sansMatch)),
          guestPlayersRepositoryProvider.overrideWithValue(_Invites(un: un)),
        ],
      );
      await photo(t, nom);
    }
  });
}
