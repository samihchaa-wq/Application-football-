import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/players/presentation/players_registry_page.dart';

void main() {
  testWidgets('aucune saison ouverte : message clair, pas de liste', (
    tester,
  ) async {
    await _pump(tester, _FakeRoster(seasonId: null));
    expect(find.text('Aucune saison ouverte'), findsOneWidget);
    expect(find.text('Ajouter un joueur sans compte'), findsNothing);
  });

  testWidgets('effectif vide : état vide et bouton d’ajout', (tester) async {
    await _pump(tester, _FakeRoster(players: const []));
    expect(find.text('Effectif vide'), findsOneWidget);
    expect(find.text('Ajouter un joueur sans compte'), findsOneWidget);
  });

  testWidgets('liste : joueur sans compte et gardien archivé', (tester) async {
    await _pump(
      tester,
      _FakeRoster(players: [
        _player('p1', 'Alex'),
        _player('p2', 'Sam', goalkeeper: true, active: false)
      ]),
    );
    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Aucun compte lié'), findsOneWidget);
    expect(find.text('Gardien · Aucun compte lié · Archivé'), findsOneWidget);
  });

  testWidgets('ajout sans compte : le prénom est envoyé avec le bon réglage', (
    tester,
  ) async {
    final repo = _FakeRoster(players: const []);
    await _pump(tester, repo);
    await tester.tap(find.text('Ajouter un joueur sans compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Robin');
    await tester.tap(find.text('Gardien'));
    await tester.pump();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.added, ['Robin|gardien=true|coach=false']);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('ajout d’un prénom déjà présent : prévenu, rien d’ajouté', (
    tester,
  ) async {
    final repo = _FakeRoster(players: [_player('p1', 'Alex')]);
    await _pump(tester, repo);
    await tester.tap(find.text('Ajouter un joueur sans compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' alex ');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.added, isEmpty);
    expect(find.textContaining('existe déjà'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('ajout refusé : l’erreur reste dans la fenêtre, rien d’ajouté', (
    tester,
  ) async {
    final repo = _FakeRoster(players: const [])..failAdd = true;
    await _pump(tester, repo);
    await tester.tap(find.text('Ajouter un joueur sans compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Robin');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Enregistrer'), findsOneWidget);
    expect(repo.added, isEmpty);
  });
}

RosterPlayer _player(
  String id,
  String name, {
  bool goalkeeper = false,
  bool active = true,
}) =>
    RosterPlayer(
      id: id,
      firstName: name,
      lastName: '',
      isGoalkeeper: goalkeeper,
      isCoach: false,
      isActive: active,
      linkedProfileId: null,
      linkedProfileName: null,
      linkedProfileUsername: null,
    );

Future<void> _pump(WidgetTester tester, _FakeRoster repo) async {
  tester.view
    ..physicalSize = const Size(1200, 2600)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [rosterRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: PlayersRegistryPage()),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeRoster implements RosterRepository {
  _FakeRoster({this.seasonId = 's1', this.players = const []});

  final String? seasonId;
  final List<RosterPlayer> players;
  final added = <String>[];
  bool failAdd = false;

  @override
  Future<String?> openSeasonId() async => seasonId;

  @override
  Future<List<RosterPlayer>> fetchRoster(String seasonId) async => players;

  @override
  Future<void> addPlayer({
    required String seasonId,
    required String firstName,
    required bool isGoalkeeper,
    bool isCoach = false,
  }) async {
    if (failAdd) throw Exception('réseau coupé');
    added.add('$firstName|gardien=$isGoalkeeper|coach=$isCoach');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
