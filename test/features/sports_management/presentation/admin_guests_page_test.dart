import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/sports_management/data/guest_players_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/guest_player_models.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:petit_filet/features/sports_management/presentation/admin_guests_page.dart';

void main() {
  // L'année ne s'affiche que si ce n'est pas celle en cours : on se place en
  // décembre 2026, quel que soit le jour où l'essai tourne.
  setUp(() {
    final la = DateTime.now();
    ServerClock.calibrate(
      serverNow: DateTime.utc(2026, 12, 20, 10),
      sentAt: la,
      receivedAt: la,
    );
  });
  tearDown(ServerClock.reset);

  testWidgets('ouvre le catalogue et ajoute un invité au match', (
    tester,
  ) async {
    final guests = _FakeGuests();
    await _pump(tester, guests: guests, matches: [_match]);

    expect(find.text('Invités'), findsOneWidget);
    expect(find.text('Aucun invité ajouté à ce match.'), findsOneWidget);
    expect(find.text('Léa Test'), findsOneWidget);

    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();

    expect(guests.added, ['g1']);
    expect(find.text('Léa Test ajouté au match.'), findsOneWidget);
    expect(find.text('Aucun invité ajouté à ce match.'), findsNothing);
  });

  testWidgets(
      'création d’un invité : envoyé au serveur, fenêtre fermée sans erreur',
      (tester) async {
    final guests = _FakeGuests();
    await _pump(tester, guests: guests, matches: [_match]);

    await tester.tap(find.text('Créer un invité'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer et ajouter'));
    await tester.pump();
    expect(find.text('Le prénom est obligatoire.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Max');
    await tester.tap(find.text('Créer et ajouter'));
    await tester.pumpAndSettle();

    expect(guests.created, ['Max']);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aucun match à venir : message clair', (tester) async {
    await _pump(tester, guests: _FakeGuests(), matches: const []);
    expect(find.text('Aucun match à venir'), findsOneWidget);
  });

  testWidgets('échec de lecture des matchs : erreur et bouton Réessayer', (
    tester,
  ) async {
    await _pump(tester, guests: _FakeGuests(), matches: null);
    expect(find.text('Réessayer'), findsOneWidget);
    expect(find.text('Aucun match à venir'), findsNothing);
  });

  testWidgets('adversaire au nom très long : le choix du match ne déborde pas',
      (tester) async {
    await _pump(
      tester,
      guests: _FakeGuests(),
      matches: [
        AdminSportMatch(
          id: 'm1',
          opponentName: 'Union Sportive de Castelnau-d’Estrétefonds Football',
          kickoffAt: DateTime(2027, 1, 10, 15),
        ),
      ],
      size: const Size(390, 844),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('10 janvier 2027'), findsOneWidget);
  });

  testWidgets('échec de l’ajout : message d’erreur, rien n’est ajouté', (
    tester,
  ) async {
    final guests = _FakeGuests()..failAdd = true;
    await _pump(tester, guests: guests, matches: [_match]);

    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();

    expect(find.text('Aucun invité ajouté à ce match.'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Léa Test ajouté au match.'), findsNothing);
  });

  group('nouveau design', () {
    testWidgets('ajoute un habitué, puis en crée un autre', (tester) async {
      final guests = _FakeGuests();
      await _pump(tester, guests: guests, matches: [_match]);
      expect(find.textContaining('10 janvier 2027, '), findsOneWidget);
      await tester.tap(find.text('Ajouter'));
      await tester.pumpAndSettle();
      expect(guests.added, ['g1']);
      expect(find.text('Ajouter'), findsNothing);
      // Le mot « ajouté » s'efface tout seul.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Créer un invité'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Créer et ajouter'));
      await tester.pump();
      expect(find.text('Le prénom est obligatoire.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Max');
      await tester.tap(find.text('Créer et ajouter'));
      await tester.pumpAndSettle();
      expect(guests.created, ['Max']);
    });

    testWidgets('aucun match à venir', (tester) async {
      await _pump(tester, guests: _FakeGuests(), matches: const []);
      expect(find.text('Aucun match à venir'), findsOneWidget);
      expect(find.text('Créer un invité'), findsNothing);
    });
  });
}

final _match = AdminSportMatch(
  id: 'm1',
  opponentName: 'FC Test',
  kickoffAt: DateTime(2027, 1, 10, 15),
);

Future<void> _pump(
  WidgetTester tester, {
  required _FakeGuests guests,
  required List<AdminSportMatch>? matches,
  Size size = const Size(800, 1066),
}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        guestPlayersRepositoryProvider.overrideWithValue(guests),
        sportWaitlistRepositoryProvider.overrideWithValue(
          _FakeWaitlist(matches),
        ),
      ],
      child: const MaterialApp(home: AdminGuestsPage()),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeWaitlist implements SportWaitlistRepository {
  _FakeWaitlist(this.matches);
  final List<AdminSportMatch>? matches;

  @override
  Future<List<AdminSportMatch>> fetchUpcomingMatches() async =>
      matches ?? (throw Exception('réseau coupé'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGuests implements GuestPlayersRepository {
  final added = <String>[];
  final created = <String>[];
  bool failAdd = false;
  MatchGuests _current = const MatchGuests(matchId: 'm1', guests: []);

  static const _lea = GuestPlayer(
    id: 'g1',
    firstName: 'Léa',
    lastName: 'Test',
    displayName: 'Léa Test',
    isGoalkeeper: false,
    isReusable: true,
  );

  @override
  Future<GuestCatalog> fetchCatalog({bool includeArchived = true}) async =>
      const GuestCatalog(guests: [_lea]);

  @override
  Future<MatchGuests> fetchMatchGuests(String matchId) async => _current;

  @override
  Future<MatchGuests> addExistingGuest({
    required String matchId,
    required String guestPlayerId,
    String? reason,
  }) async {
    if (failAdd) throw Exception('réseau coupé');
    added.add(guestPlayerId);
    _current = MatchGuests(
      matchId: matchId,
      guests: const [
        MatchGuestParticipant(
          participantId: 'p1',
          guestPlayerId: 'g1',
          firstName: 'Léa',
          lastName: 'Test',
          displayName: 'Léa Test',
          isGoalkeeper: false,
          isReusable: true,
          selectionStatus: 'undecided',
        ),
      ],
    );
    return _current;
  }

  @override
  Future<MatchGuests> createAndAddGuest({
    required String matchId,
    required String firstName,
    String? lastName,
    bool isGoalkeeper = false,
    String? reason,
  }) async {
    created.add(firstName);
    return _current;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
