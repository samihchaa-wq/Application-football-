import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/players/presentation/players_registry_page.dart';

import '../../../core/nuit/gestes_nuit.dart';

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
    expect(
      find.text('Gardien · Aucun compte lié · Retiré de l’effectif'),
      findsOneWidget,
    );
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
    await tester.tap(bouton('Ajouter le joueur'));
    await tester.pumpAndSettle();

    expect(repo.added, ['Robin|gardien=true|coach=false']);
    expect(
        find.text('Pour un joueur qui n’utilise pas l’appli.'), findsNothing);
  });

  testWidgets('ajout d’un prénom déjà présent : prévenu, rien d’ajouté', (
    tester,
  ) async {
    final repo = _FakeRoster(players: [_player('p1', 'Alex')]);
    await _pump(tester, repo);
    await tester.tap(find.text('Ajouter un joueur sans compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' alex ');
    await tester.tap(bouton('Ajouter le joueur'));
    await tester.pumpAndSettle();

    expect(repo.added, isEmpty);
    expect(find.textContaining('existe déjà'), findsOneWidget);
    expect(
        find.text('Pour un joueur qui n’utilise pas l’appli.'), findsOneWidget);
  });

  testWidgets('ajout refusé : l’erreur reste dans la fenêtre, rien d’ajouté', (
    tester,
  ) async {
    final repo = _FakeRoster(players: const [])..failAdd = true;
    await _pump(tester, repo);
    await tester.tap(find.text('Ajouter un joueur sans compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Robin');
    await tester.tap(bouton('Ajouter le joueur'));
    await tester.pumpAndSettle();

    expect(
        find.text('Pour un joueur qui n’utilise pas l’appli.'), findsOneWidget);
    expect(repond(tester, bouton('Ajouter le joueur')), isTrue);
    expect(repo.added, isEmpty);
  });

  testWidgets('« Supprimer » conseille un bouton qui existe dans le menu', (
    tester,
  ) async {
    await _pump(tester, _FakeRoster(players: [_player('p1', 'Alex')]));
    await tester.tap(find.byTooltip('Actions pour Alex'));
    await tester.pumpAndSettle();
    expect(find.text('Retirer de l’effectif'), findsOneWidget);
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('retire-le alors de l’effectif'),
      findsOneWidget,
    );
  });

  // Toucher à côté ferme la fenêtre même pendant l'enregistrement. Si le
  // serveur répond pendant qu'elle disparaît, la page doit rester ouverte.
  testWidgets('fenêtre fermée à la main pendant l’ajout : la page reste', (
    tester,
  ) async {
    final answer = Completer<void>();
    final repo = _FakeRoster(players: const [])..addAnswer = answer.future;
    await _pump(tester, repo, behind: true);
    await tester.tap(find.text('Ajouter un joueur sans compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Robin');
    await tester.tap(bouton('Ajouter le joueur'));
    await tester.pump();

    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    answer.complete();
    await tester.pumpAndSettle();

    expect(repo.added, hasLength(1));
    expect(
        find.text('Pour un joueur qui n’utilise pas l’appli.'), findsNothing);
    expect(find.byType(PlayersRegistryPage), findsOneWidget);
  });

  testWidgets('fenêtre fermée à la main pendant la liaison : la page reste', (
    tester,
  ) async {
    final answer = Completer<void>();
    final repo = _FakeRoster(players: [_player('p1', 'Alex')])
      ..linkAnswer = answer.future;
    await _pump(tester, repo, behind: true);
    await tester.tap(find.byTooltip('Actions pour Alex'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Relier à un compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Identifiant : alexm'));
    await tester.pump();

    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    answer.complete();
    await tester.pumpAndSettle();

    expect(find.text('Choisis le compte de Alex.'), findsNothing);
    expect(find.byType(PlayersRegistryPage), findsOneWidget);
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

Future<void> _pump(
  WidgetTester tester,
  _FakeRoster repo, {
  bool behind = false,
}) async {
  tester.view
    ..physicalSize = const Size(1200, 2600)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [rosterRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        home: behind ? const _PageBehind() : const PlayersRegistryPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (!behind) return;
  await tester.tap(find.text('Ouvrir'));
  await tester.pumpAndSettle();
}

class _PageBehind extends StatelessWidget {
  const _PageBehind();

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const PlayersRegistryPage()),
        ),
        child: const Text('Ouvrir'),
      );
}

class _FakeRoster implements RosterRepository {
  _FakeRoster({this.seasonId = 's1', this.players = const []});

  final String? seasonId;
  final List<RosterPlayer> players;
  final added = <String>[];
  bool failAdd = false;
  Future<void>? addAnswer;
  Future<void>? linkAnswer;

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
    await addAnswer;
  }

  @override
  Future<List<LinkableProfile>> fetchLinkableProfiles() async => const [
        LinkableProfile(
          id: 'c1',
          firstName: 'Alex',
          lastName: 'Martin',
          surnom: '',
          username: 'alexm',
        ),
      ];

  @override
  Future<void> setProfileLink({
    required String seasonPlayerId,
    String? profileId,
  }) async {
    await linkAnswer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
