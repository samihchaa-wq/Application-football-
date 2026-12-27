"""Photos des écrans d'aujourd'hui (effectif et matchs), avec les fausses données des essais de l'appli.
bash docs/refonte/avant/preparer.sh, puis : python3 docs/refonte/ecrans/matchs/photos/faire.py
Écrit test/photos/lot_*_test.dart dans la copie /tmp/refonte/appli ; le dépôt ne change pas. Puis, dans la copie : flutter test --no-pub test/photos/lot_*"""
import pathlib, re
A = pathlib.Path('/tmp/refonte/appli/test')
# sans nom de police, l'essai écrit des blocs blancs à la place des choix : on nomme celle du téléphone, dans la copie seulement
T = A.parent / 'lib/core/theme/app_theme.dart'
t = T.read_text()
if 'PHOTO' not in t:
    T.write_text(re.sub(r'(chipTheme: ChipThemeData\(.*?labelStyle: const TextStyle\()', r"\1 /* PHOTO */ fontFamily: 'Roboto', ", t, count=1, flags=re.S))
T = A.parent / 'lib/features/matches/presentation/widgets/match_form_fields.dart'
T.write_text(T.read_text().replace("const TextStyle(fontWeight: FontWeight.w400)", "const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w400)"))
F = 'package:petit_filet/features/'


def ecrit(nom, source, imports, corps):
    s = (A / 'features' / source).read_text()
    assert 'void main() {' in s
    s = s.replace('void main() {', 'void essais() {', 1).replace("'Grinta'", "'Test'")
    s = re.sub(r"firstName: 'Sam\w+',(\s+)lastName: 'Test'", r"firstName: 'Franck',\1lastName: 'Test'", s)
    plus = [f"import '{i}';" for i in imports + ['photo_outils.dart']]
    deja = re.findall(r"^import '([^']+)'", s, re.M)
    t = '\n'.join(p for p in plus if p.split("'")[1] not in deja)
    (A / 'photos' / f'lot_{nom}_test.dart').write_text('// ignore_for_file: unused_element, unused_import\n' + t + '\n' + s + '\n' + corps)


NOMS = ['Adam', 'Aurélien', 'Baptiste', 'Corentin', 'Driss', 'Franck', 'Gaël', 'Hugo', 'Karim', 'Margaux', 'Pierre-Emmanuel', 'Rayan', 'Samba', 'Théo', 'Thomas Pe.', 'Thomas Ra.', 'Tiago', 'Yanis']
ecrit('effectif', 'players/presentation/club_roster_page_test.dart', [], """
void main() {
  for (final admin in [false, true]) {
    photographie('effectif $admin', (t) async {
      telephone(t);
      const noms = %s;
      await t.pumpWidget(appli(const ClubRosterPage(), onglet: 0, reglages: [
        isAdminViewProvider.overrideWithValue(admin),
        openSeasonIdProvider.overrideWith((ref) async => 'season-1'),
        rosterProvider('season-1').overrideWith((ref) async => [for (final n in noms) RosterPlayer(id: n, firstName: n, lastName: '', isGoalkeeper: n == 'Yanis', isCoach: n == 'Franck', isActive: true, linkedProfileId: n == 'Samba' ? null : n, linkedProfileName: null, linkedProfileUsername: null)]),
        clubMemberContactsProvider.overrideWith((ref) async => admin ? {'Karim': PrivateDetails(phone: '06 00 00 00 01'), 'Adam': PrivateDetails(phone: '06 00 00 00 02'), 'Baptiste': PrivateDetails(phone: '06 00 00 00 03')} : {}),
      ]));
      await attends(t);
      await photo(t, admin ? 'effectif-admin' : 'effectif');
    });
  }
}
""" % str(NOMS))
ecrit('attente', 'sports_management/presentation/admin_waitlist_page_test.dart', [], """
void main() {
  for (final admin in [true, false]) {
    photographie('attente $admin', (t) async {
      telephone(t);
      final r = _FakeSportWaitlistRepository();
      var i = 0;
      r._currentWaitlist = SportWaitlist(seasonId: 'season', seasonName: '2026-2027', entries: [
        for (final (n, p, a) in [('Théo', 14, 0), ('Driss', 19, 0), ('Margaux', 25, 0), ('Samba', 0, 0), ('Pierre-Emmanuel', 21, 1), ('Hugo', 24, 1), ('Karim', 27, 2), ('Baptiste', 18, 3)])
          SportWaitlistEntry(seasonPlayerId: n, firstName: n, lastName: '', position: ++i, previousSeasonAttendanceCount: p, previousSeasonMatchCount: n == 'Samba' ? 0 : 28, currentSeasonWaitlistCount: a, source: 'previous_season_attendance'),
      ]);
      await t.pumpWidget(appli(AdminWaitlistPage(editable: admin), onglet: 0, reglages: [
        sportWaitlistRepositoryProvider.overrideWithValue(r),
        openSeasonIdProvider.overrideWith((ref) async => 'season'),
      ]));
      await attends(t);
      await photo(t, admin ? 'attente-admin' : 'attente');
    });
  }
}
""")
ecrit('invites', 'sports_management/presentation/admin_guests_page_test.dart', [], """
void main() {
  photographie('invites', (t) async {
    telephone(t);
    final g = _FakeGuests();
    await g.addExistingGuest(matchId: 'm1', guestPlayerId: 'g1');
    await t.pumpWidget(appli(const AdminGuestsPage(), onglet: 1, reglages: [
      sportWaitlistRepositoryProvider.overrideWithValue(_FakeWaitlist([AdminSportMatch(id: 'm1', opponentName: 'AS Montcornu', kickoffAt: DateTime(2027, 1, 10, 10))])),
      guestPlayersRepositoryProvider.overrideWithValue(g),
    ]));
    await attends(t);
    await photo(t, 'invites');
    await t.tap(find.text('Créer un invité'));
    await attends(t);
    await photo(t, 'invite-creer');
  });
}
""")
ecrit('membres', 'admin/presentation/admin_page_test.dart', [F + 'auth/presentation/auth_loading_page.dart'], """
class _Attente extends AuthController {
  _Attente(super.repository) {
    state = const AuthState(isLoading: false, isAuthenticated: false, hasSession: true, profile: AuthProfile(id: 'p', firstName: 'Lucas', lastName: 'Perrin', role: AuthRole.pronostiqueur, isGoalkeeper: false, isActive: false, mustChangePassword: false, status: 'pending'));
  }
}

void main() {
  Future<void> ouvre(WidgetTester t, {required bool attente}) async {
    telephone(t);
    final r = _FakeAdminRepository()
      ..profiles = [
        if (attente) _profile('p-2', 'Lucas', status: 'pending', lastName: 'Perrin'),
        if (attente) _profile('p-3', 'Mathis', status: 'pending', lastName: 'Roy'),
        for (final n in ['Adam', 'Baptiste', 'Hugo', 'Karim', 'Margaux']) _profile(n, n, status: 'active', role: n == 'Karim' ? 'admin' : 'pronostiqueur'),
      ]
      ..seasons = const [];
    final e = _FakeRosterRepository()
      ..seasonId = 's'
      ..players = [for (final n in ['Adam', 'Baptiste', 'Hugo', 'Karim', 'Margaux', 'Samba']) RosterPlayer(id: n, firstName: n, lastName: '', isGoalkeeper: false, isCoach: false, isActive: true, linkedProfileId: n == 'Samba' ? null : n, linkedProfileName: null, linkedProfileUsername: null)];
    await t.pumpWidget(appli(const AdminPage(), onglet: 0, reglages: [
      authControllerProvider.overrideWith((ref) => _SignedInAdminController(_FakeAuthRepository())),
      adminRepositoryProvider.overrideWithValue(r),
      clubRepositoryProvider.overrideWithValue(_FakeClubRepository()),
      rosterRepositoryProvider.overrideWithValue(e),
      memberContactsRepositoryProvider.overrideWithValue(_FakeMemberContacts()),
      notificationInboxRepositoryProvider.overrideWithValue(_FakeInbox()),
    ]));
    await attends(t);
  }

  photographie('demandes', (t) async {
    await ouvre(t, attente: true);
    await photo(t, 'membres-attente');
    await t.tap(find.text('Valider ce compte').first);
    await attends(t);
    await photo(t, 'membres-valider');
  });
  photographie('validés', (t) async {
    await ouvre(t, attente: false);
    await photo(t, 'membres');
    await t.tap(find.text('Baptiste').first);
    await attends(t);
    await photo(t, 'membre');
  });
  photographie('compte en attente', (t) async {
    telephone(t);
    await t.pumpWidget(appli(const AuthLoadingPage(), reglages: [authControllerProvider.overrideWith((ref) => _Attente(_FakeAuthRepository()))]));
    await attends(t);
    await photo(t, 'compte-attente');
  });
}
""")
ecrit('stades', 'admin/presentation/club_teams_stadiums_page_test.dart', [], """
class _Equipes extends _FakeOpponents {
  @override
  Future<List<OpponentStadium>> fetchAll() async => const [
        OpponentStadium(id: '1', name: 'AS Montcornu', stadiumName: 'Stade municipal', address: '3 rue des Écoles, Montcornu'),
        OpponentStadium(id: '2', name: 'FC Pont-Merlan', stadiumName: 'Stade du Moulin', address: '12 route du Moulin, Pont-Merlan'),
        OpponentStadium(id: '3', name: 'Olympique de Saint-Aubin-les-Tilleuls', stadiumName: 'Stade municipal', address: '12 chemin des Peupliers'),
        OpponentStadium(id: '4', name: 'US Brèvecombe'),
      ];
}

void main() {
  for (final o in TeamsStadiumsTab.values) {
    photographie('$o', (t) async {
      telephone(t);
      await t.pumpWidget(appli(ClubTeamsStadiumsPage(initialTab: o), onglet: 0, reglages: [
        opponentStadiumRepositoryProvider.overrideWithValue(_Equipes()),
        matchesRepositoryProvider.overrideWithValue(_FakeMatches()),
      ]));
      await attends(t);
      await photo(t, o == TeamsStadiumsTab.teams ? 'equipes' : 'stades');
      if (o == TeamsStadiumsTab.teams) {
        await t.tap(find.text('AS Montcornu'));
        await attends(t);
        await photo(t, 'equipe-modifier');
      }
    });
  }
}
""")
ecrit('passes', 'matches/presentation/history_entry_page_test.dart', [F + 'matches/presentation/history_import_page.dart'], """
void main() {
  photographie('passé', (t) async {
    telephone(t, 1900);
    await t.pumpWidget(appli(const HistoryEntryPage(), onglet: 0, reglages: [historyEntryRepositoryProvider.overrideWithValue(_FakeHistoryRepository())]));
    await attends(t);
    await photo(t, 'passe');
  });
  photographie('import', (t) async {
    telephone(t);
    await t.pumpWidget(appli(const HistoryImportPage(), onglet: 0, reglages: [historyEntryRepositoryProvider.overrideWithValue(_FakeHistoryRepository())]));
    await attends(t);
    await photo(t, 'import');
  });
}
""")
ecrit('creer', 'matches/presentation/calendar_entry_form_page_test.dart', [F + 'matches/domain/club_event.dart'], """
void main() {
  Future<void> ouvre(WidgetTester t, Widget page) async {
    telephone(t, 1500);
    await t.pumpWidget(appli(page, onglet: 1, reglages: [
      authControllerProvider.overrideWith((ref) => _SignedInController()),
      matchesRepositoryProvider.overrideWithValue(_FakeMatchesRepository()),
      matchesControllerProvider.overrideWith((ref) => _StaticMatchesController(ref, const [], const [{'id': 'o1', 'name': 'AS Montcornu', 'address': '3 rue des Écoles'}])),
      featureFlagsControllerProvider.overrideWith(_PendingFlags.new),
      sportsManagementEnabledProvider.overrideWithValue(true),
    ]));
    await attends(t);
  }

  photographie('match', (t) async {
    await ouvre(t, const CalendarEntryFormPage());
    await photo(t, 'match-creer');
    await t.tap(find.text('Événement'));
    await attends(t);
    await photo(t, 'evenement-creer');
  });
  photographie('evenement', (t) async {
    await ouvre(t, CalendarEntryFormPage(event: ClubEvent(id: 'e', seasonId: 's1', title: 'Repas du club', startsAt: DateTime(2027, 1, 30, 19), location: 'Salle des fêtes, 2 place de la Mairie', createdBy: 'p')));
    await photo(t, 'evenement-modifier');
  });
}
""")
ecrit('modifier', 'matches/presentation/match_form_page_test.dart', [], """
void main() {
  photographie('modifier', (t) async {
    telephone(t, 1500);
    await t.pumpWidget(appli(MatchFormPage(match: _match('championnat', updatedAt: DateTime.utc(2026, 9, 20))), onglet: 1, reglages: [
      authControllerProvider.overrideWith((ref) => _SignedInController(admin: true)),
      matchesRepositoryProvider.overrideWithValue(_FakeMatchesRepository()),
      matchesControllerProvider.overrideWith((ref) => _StaticMatchesController(ref)),
      matchEditScheduleRepositoryProvider.overrideWithValue(_RecordingScheduleRepository()),
      featureFlagsControllerProvider.overrideWith(_PendingFlags.new),
      sportsManagementEnabledProvider.overrideWithValue(false),
    ]));
    await attends(t);
    await photo(t, 'match-modifier');
  });
}
""")
