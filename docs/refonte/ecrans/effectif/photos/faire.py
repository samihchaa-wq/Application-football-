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
S = 'package:petit_filet/features/sports_management/'
M = 'package:petit_filet/features/matches/'
m['ecrit']('fiche', 'sports_management/presentation/admin_squad_plan_visual_review_test.dart', [
    'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart',
    'package:petit_filet/features/auth/presentation/auth_state.dart',
    'package:petit_filet/features/club/data/club_repository.dart',
    'package:petit_filet/core/club/club_kits.dart',
    M + 'data/match_info_repository.dart',
    'package:petit_filet/features/weather/data/match_weather_repository.dart',
    'package:petit_filet/features/weather/domain/match_weather.dart',
    S + 'domain/match_availability.dart', S + 'domain/match_availability_board.dart',
    S + 'presentation/match_availability_provider.dart',
    S + 'presentation/widgets/match_availability_board_card.dart',
    S + 'presentation/match_lineup_page.dart', S + 'data/match_availability_board_repository.dart',
    'package:go_router/go_router.dart', 'package:flutter/services.dart',
    S + 'data/sport_match_finalization_repository.dart', S + 'domain/sport_match_finalization.dart',
], """
final _j = DateTime.now().toUtc();
final _quand = DateTime.utc(_j.year, _j.month, _j.day + 2, 9);
const _long = 'Olympique de Saint-Aubin-les-Tilleuls';

class _Fin implements SportMatchFinalizationRepository {
  @override
  Future<SportMatchFinalization> fetchAdminContext(String matchId) async => _FinVide();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FinVide implements SportMatchFinalization {
  @override
  bool get isValidated => false;
  @override
  String get matchStatus => 'a_venir';
  @override
  List<SportFinalParticipant> get participants => const [];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Rappels extends _FakeSportWaitlistRepository {
  _Rappels(super.convocations, this.n, this.nous);
  final int n;
  final bool nous;
  @override
  Future<List<AdminSportMatch>> fetchUpcomingMatches() async => [AdminSportMatch(id: _matchId, opponentName: _long, kickoffAt: convocations.kickoffAt, matchType: nous ? 'entre_nous' : 'championnat')];
  @override
  Future<AvailabilityReminderSummary> fetchReminderSummary(String matchId) async => AvailabilityReminderSummary(
        matchId: _matchId, availabilityState: 'open', noResponseCount: n, openSentCount: 1, j3SentCount: 0, j1SentCount: 0, canRemind: true,
        players: [for (final (id, k) in [('Yanis', 2), ('Baptiste', 1)]) AvailabilityReminderPlayer(seasonPlayerId: id, manualReminderCount: k)],
      );
}

const _conv = ['Adam', 'Corentin', 'Driss', 'Gaël', 'Hugo', 'Karim', 'Margaux', 'Pierre-Emmanuel', 'Rayan', 'Samba', 'Théo', 'Thomas Pe.'];

MatchConvocations _toutes({int limite = 14, bool vide = false, bool verrou = false, bool nous = false}) {
  ConvocationPlayer j(String n, ConvocationStatus s, [String d = 'available', bool g = false, bool c = false, bool i = false]) => ConvocationPlayer(participantId: n, seasonPlayerId: n, firstName: n, lastName: '', availabilityStatus: d, convocationStatus: s, publishedConvocationStatus: s, manualOverride: true, waitlistPosition: null, recommendedNotConvoked: false, turnShouldConsume: false, turnState: WaitlistTurnState.waived, promotedAfterWithdrawalAt: null, isCoach: c, isGoalkeeper: g, isGuest: i);
  final p = [
    if (!vide) j('Franck', ConvocationStatus.convoked, 'available', false, true),
    if (!vide) for (final n in _conv) j(n, ConvocationStatus.convoked, 'available', n == 'Adam'),
    if (!vide) j('Léo', ConvocationStatus.convoked, 'available', false, false, true),
    if (!nous && !vide) for (final n in ['Tiago', 'Thomas Ra.']) j(n, ConvocationStatus.notConvoked),
    if (!vide) j('Aurélien', ConvocationStatus.notApplicable, 'absent'),
    for (final n in ['Yanis', 'Baptiste', if (vide) ..._conv]) j(n, ConvocationStatus.notApplicable, 'no_response'),
  ];
  return MatchConvocations(matchId: _matchId, opponentName: _long, kickoffAt: verrou ? DateTime.now().subtract(const Duration(minutes: 30)) : _quand, seasonId: 's', squadSizeLimit: limite, publishedSquadSizeLimit: limite, convocationState: 'published', convocationVersion: 2, hasUnpublishedChanges: false, lateWithdrawalCutoffAt: null, availableCount: 0, convokedCount: 0, notConvokedCount: 0, players: p);
}

MatchAvailability _dispo({String s = 'no_response', bool peut = true, DateTime? fin}) => MatchAvailability(matchId: _matchId, participantId: 'p', seasonPlayerId: 's', isEligible: true, status: MatchAvailabilityStatus.values.firstWhere((v) => v.name == s, orElse: () => MatchAvailabilityStatus.noResponse), privateComment: null, updatedAt: null, availabilityState: 'open', opensAt: DateTime.now().subtract(const Duration(days: 3)), kickoffAt: _quand, canRespond: peut && fin == null, compositionState: 'draft', unavailabilityEndsOn: fin, unavailabilityReason: fin == null ? null : 'Vacances');

void main() {
  Future<void> ouvre(WidgetTester t, {bool admin = true, String onglet = 'info', MatchConvocations? c, String type = 'championnat', bool chezNous = true, DateTime? quand, bool panne = false, bool rencontres = true, String? maillot = 'france', MatchAvailability? moi, double? h}) async {
    telephone(t, h ?? 852);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/connectivity'), (_) async => ['wifi']);
    t.binding.defaultBinaryMessenger.setMockStreamHandler(const EventChannel('dev.fluttercommunity.plus/connectivity_status'), MockStreamHandler.inline(onListen: (_, e) {}));
    final quoi = quand ?? _quand;
    final info = MatchInfo(kickoffAt: quoi, address: '12 chemin des Peupliers, Saint-Aubin', matchType: type, championshipRound: type == 'championnat' ? 9 : null, jerseyNote: maillot, lastEncounters: [
      if (rencontres) for (final (a, b, d) in [(3, 1, DateTime.utc(2026, 9, 20, 10)), (1, 1, DateTime.utc(2026, 3, 8, 10)), (0, 2, DateTime.utc(2025, 10, 12, 10))]) MatchEncounter(ownScore: a, opponentScore: b, date: d, id: '$a$b', ownIsHome: true),
    ]);
    c ??= _toutes(nous: type == 'entre_nous');
    await t.pumpWidget(appli(admin ? AdminSquadPlanPage(initialMatchId: _matchId, initialStep: onglet, showPredictionStep: true) : const MatchLineupPage(matchId: _matchId), reglages: [
      sportWaitlistRepositoryProvider.overrideWithValue(_Rappels(c, c.players.where((p) => p.availabilityStatus == 'no_response').length, type == 'entre_nous')),
      matchCompositionRepositoryProvider.overrideWithValue(_FakeMatchCompositionRepository()),
      sportMatchFinalizationRepositoryProvider.overrideWithValue(_Fin()),
      sportsManagementEnabledProvider.overrideWithValue(true),
      isAdminViewProvider.overrideWithValue(admin),
      clubModulesProvider.overrideWith((ref) async => const ClubModules.allEnabled()),
      matchInfoProvider(_matchId).overrideWith((ref) async => info),
      matchDetailedInfoProvider(_matchId).overrideWith((ref) async => panne ? throw StateError('réseau') : info),
      upcomingMatchFixtureProvider(_matchId).overrideWith((ref) async => UpcomingMatchFixtureData(status: 'a_venir', location: chezNous ? 'domicile' : 'exterieur', opponentName: _long, kickoffAt: quoi, address: info.address, matchType: type, championshipRound: info.championshipRound)),
      myMatchAvailabilityProvider(_matchId).overrideWith((ref) async => moi ?? _dispo()),
      matchWeatherProvider(_matchId).overrideWith((ref) => Stream.value(MatchWeather(matchId: _matchId, forecastFor: quoi, latitude: 0, longitude: 0, geocodedAddress: '', hourlyForecast: const [], fetchedAt: DateTime.now(), temperature: 8, apparentTemperature: 6, precipitationProbability: 20, weatherCode: 3, windSpeed: 14, windGusts: 28, humidity: 76))),
      matchAvailabilityBoardProvider(_matchId).overrideWith((ref) async => MatchAvailabilityBoard(matchId: _matchId, kickoffAt: quoi, opensAt: DateTime.now(), state: 'open', compositionPublished: false, squadSizeLimit: c!.squadSizeLimit, convocationState: 'published', players: [
        for (final p in c.players) MatchAvailabilityBoardPlayer(participantId: p.participantId, firstName: p.firstName, lastName: '', status: p.isConvoked || p.isNotConvoked ? MatchAvailabilityBoardStatus.present : p.availabilityStatus == 'absent' ? MatchAvailabilityBoardStatus.absent : MatchAvailabilityBoardStatus.noResponse, convocationStatus: p.isConvoked ? 'convoked' : p.isNotConvoked ? 'not_convoked' : 'not_applicable', isGuest: p.isGuest, isCoach: p.isCoach, isGoalkeeper: p.isGoalkeeper),
      ])),
    ]));
    await attends(t);
    if (!admin) {
      GoRouter.of(t.element(find.byType(MatchLineupPage))).go('/avant/page?section=$onglet');
      await attends(t);
    }
  }

  photographie('info', (t) async {
    await ouvre(t, admin: false);
    await photo(t, 'f-info');
    await t.tap(find.textContaining('Peupliers'));
    await attends(t);
    await photo(t, 'f-adresse');
    await t.tap(find.text('Choisir le GPS'));
    await attends(t);
    await photo(t, 'f-gps');
  });
  photographie('info bas', (t) async {
    await ouvre(t, admin: false, h: 1250);
    await photo(t, 'f-info-bas');
  });
  photographie('exterieur', (t) async {
    await ouvre(t, admin: false, type: 'amical', chezNous: false, maillot: null, rencontres: false, moi: _dispo(fin: _quand));
    await photo(t, 'f-amical');
  });
  photographie('loin', (t) async {
    await ouvre(t, admin: false, quand: _quand.add(const Duration(days: 20)), moi: MatchAvailability(matchId: _matchId, participantId: 'p', seasonPlayerId: 's', isEligible: true, status: MatchAvailabilityStatus.noResponse, privateComment: null, updatedAt: null, availabilityState: 'scheduled', opensAt: _quand.add(const Duration(days: 14, hours: 2)), kickoffAt: _quand, canRespond: false, compositionState: 'draft'));
    await photo(t, 'f-loin');
  });
  photographie('panne', (t) async {
    await ouvre(t, admin: false, panne: true);
    await photo(t, 'f-panne');
  });
  photographie('effectif joueur', (t) async {
    await ouvre(t, admin: false, onglet: 'effectif', h: 1300);
    await photo(t, 'f-joueur');
  });
  photographie('effectif', (t) async {
    await ouvre(t, onglet: 'effectif', h: 1300);
    await photo(t, 'f-effectif');
    await t.tap(find.text('Hugo'));
    await attends(t);
    await photo(t, 'f-choisi');
    await t.tap(find.bySemanticsLabel(RegExp('Placer le joueur.*Absents')).first);
    await attends(t);
    await photo(t, 'f-absent');
  });
  photographie('trop', (t) async {
    await ouvre(t, onglet: 'effectif', c: _toutes(limite: 12));
    await photo(t, 'f-trop');
  });
  photographie('vide', (t) async {
    await ouvre(t, onglet: 'effectif', c: _toutes(vide: true), h: 1100);
    await photo(t, 'f-vide');
  });
  photographie('verrou', (t) async {
    await ouvre(t, onglet: 'effectif', c: _toutes(verrou: true));
    await photo(t, 'f-verrou');
  });
  photographie('entre nous', (t) async {
    await ouvre(t, onglet: 'effectif', type: 'entre_nous');
    await photo(t, 'f-nous');
  });
}
""")
