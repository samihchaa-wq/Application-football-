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
