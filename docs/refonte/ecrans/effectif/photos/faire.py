"""Plus de photos de l'effectif : les pages d'un membre et leurs feuilles.
bash docs/refonte/avant/preparer.sh, puis python3 docs/refonte/ecrans/effectif/photos/faire.py (il lance aussi celui de matchs).
Dans la copie : NOUVEAU=1 SORTIE=/tmp/refonte/neuf flutter test --no-pub test/photos/lot_*"""
import pathlib, runpy
m = runpy.run_path(str(pathlib.Path(__file__).parents[2] / 'matchs/photos/faire.py'))
m['ecrit']('membre_plus', 'admin/presentation/admin_page_test.dart', [], """
void main() {
  Future<void> ouvre(WidgetTester t, {bool seul = false}) async {
    telephone(t);
    final r = _FakeAdminRepository()
      ..profiles = [
        _profile('admin-1', 'Franck', status: 'active', role: 'admin'),
        if (!seul) for (final n in ['Adam', 'Pierre-Emmanuel']) _profile(n, n, status: n == 'Adam' ? 'active' : 'archived'),
      ]
      ..seasons = const [];
    final e = _FakeRosterRepository()
      ..seasonId = 's'
      ..players = [for (final n in ['admin-1', if (!seul) 'Adam', if (!seul) 'Samba']) RosterPlayer(id: n, firstName: n == 'admin-1' ? 'Franck' : n, lastName: '', isGoalkeeper: false, isCoach: n == 'admin-1', isActive: true, linkedProfileId: n == 'Samba' ? null : n, linkedProfileName: null, linkedProfileUsername: null)];
    await t.pumpWidget(appli(const AdminPage(), onglet: 0, reglages: [
      authControllerProvider.overrideWith((ref) => _SignedInAdminController(_FakeAuthRepository())),
      adminRepositoryProvider.overrideWithValue(r),
      clubRepositoryProvider.overrideWithValue(_FakeClubRepository()),
      rosterRepositoryProvider.overrideWithValue(e),
      memberContactsRepositoryProvider.overrideWithValue(_FakeMemberContacts()..byProfile['Adam'] = const PrivateDetails(phone: '06 00 00 00 02')),
      notificationInboxRepositoryProvider.overrideWithValue(_FakeInbox()),
    ]));
    await attends(t);
  }

  Future<void> touche(WidgetTester t, String mot) async {
    final f = find.text(mot).last;
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await attends(t);
  }

  photographie('membres', (t) async {
    await ouvre(t);
    await photo(t, 'm-liste');
    await touche(t, 'Ajouter un joueur sans compte');
    await photo(t, 'm-ajout');
    await touche(t, 'Annuler');
    await touche(t, 'Adam');
    await photo(t, 'm-adam');
    for (final (mot, nom) in [('Prénom', 'm-prenom'), ('Téléphone', 'm-tel'), ('Historique du club', 'm-hist'), ('Supprimer le compte', 'm-supprime')]) {
      await touche(t, mot);
      await photo(t, nom);
      await touche(t, mot == 'Historique du club' ? 'Fermer' : 'Annuler');
    }
  });
  photographie('sans compte', (t) async {
    await ouvre(t);
    await touche(t, 'Samba');
    await photo(t, 'm-samba');
  });
  photographie('seul', (t) async {
    await ouvre(t, seul: true);
    await photo(t, 'm-seul');
    await touche(t, 'Franck');
    await photo(t, 'm-moi');
  });
}
""")
m['ecrit']('invites_plus', 'sports_management/presentation/admin_guests_page_test.dart', [], """
class _Venus extends _FakeGuests {
  @override
  Future<GuestCatalog> fetchCatalog({bool includeArchived = false}) async => const GuestCatalog(guests: [
        GuestPlayer(id: 'g1', firstName: 'Léo', lastName: 'Martel', displayName: 'Léo Martel', isGoalkeeper: false, isReusable: true),
        GuestPlayer(id: 'g2', firstName: 'Sacha', lastName: 'Morin', displayName: 'Sacha Morin', isGoalkeeper: true, isReusable: true),
        GuestPlayer(id: 'g3', firstName: 'Pierre-Emmanuel', lastName: 'Vidal', displayName: 'Pierre-Emmanuel Vidal', isGoalkeeper: false, isReusable: true),
        GuestPlayer(id: 'g4', firstName: 'Noé', lastName: 'Castel', displayName: 'Noé Castel', isGoalkeeper: false, isReusable: false),
      ]);
}

void main() {
  photographie('invites', (t) async {
    telephone(t);
    final g = _Venus();
    await g.addExistingGuest(matchId: 'm1', guestPlayerId: 'g1');
    await t.pumpWidget(appli(const AdminGuestsPage(), onglet: 1, reglages: [
      sportWaitlistRepositoryProvider.overrideWithValue(_FakeWaitlist([for (final (i, n, j) in [('m1', 'AS Montcornu', 10), ('m2', 'Olympique de Saint-Aubin-les-Tilleuls', 17)]) AdminSportMatch(id: i, opponentName: n, kickoffAt: DateTime(2027, 1, j, 10))])),
      guestPlayersRepositoryProvider.overrideWithValue(g),
    ]));
    await attends(t);
    await photo(t, 'i-page');
    await t.tap(find.text('AS Montcornu'));
    await attends(t);
    await photo(t, 'i-match');
    await t.tap(find.text('Fermer'));
    await attends(t);
    await t.ensureVisible(find.byIcon(NuitIcones.plusDe).last);
    await attends(t);
    await photo(t, 'i-bas');
    await t.tap(find.byIcon(NuitIcones.plusDe).last);
    await attends(t);
    await photo(t, 'i-options');
    await t.tap(find.text('Fermer'));
    await attends(t);
    await t.tap(find.text('Créer un invité'));
    await attends(t);
    await photo(t, 'i-creer');
  });
}
""")
