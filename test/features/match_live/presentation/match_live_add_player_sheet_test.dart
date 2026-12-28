import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_add_player_sheet.dart';

import '../../../core/nuit/gestes_nuit.dart';

void main() {
  testWidgets('ajoute un joueur de l’effectif sur le banc', (tester) async {
    final repo = _FakeRepo();
    await _open(tester, repo);

    await tester.tap(find.text('Alex'));
    await tester.pump();
    expect(find.text('Ajouter au banc'), findsOneWidget);
    await tester.tap(find.text('Ajouter au banc'));
    await tester.pumpAndSettle();

    expect(repo.sent, ['roster:sp-1']);
    expect(find.text('Joueur ajouté directement sur le banc.'), findsOneWidget);
    expect(find.text('Ajouter un joueur'), findsNothing);
  });

  testWidgets('rien de sélectionné : message, rien n’est envoyé', (
    tester,
  ) async {
    final repo = _FakeRepo();
    await _open(tester, repo);

    await tester.tap(find.text('Ajouter au banc'));
    await tester.pump();

    expect(find.text('Sélectionne au moins un joueur de l’effectif.'),
        findsOneWidget);
    expect(repo.sent, isEmpty);
  });

  testWidgets('nouvel invité : prénom obligatoire puis envoyé', (
    tester,
  ) async {
    final repo = _FakeRepo();
    await _open(tester, repo);

    await tester.tap(find.text('Invité'));
    await tester.pump();
    await tester.tap(find.text('Ajouter au banc'));
    await tester.pump();
    expect(find.text('Sélectionne un invité ou renseigne son prénom.'),
        findsOneWidget);

    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Max');
    await tester.pump();
    await tester.tap(find.text('Ajouter au banc'));
    await tester.pumpAndSettle();

    expect(repo.sent, ['new_guest:Max']);
    expect(find.text('Joueur ajouté directement sur le banc.'), findsOneWidget);
  });

  testWidgets(
      'échec réseau à l’ajout : la fenêtre reste ouverte et réutilisable', (
    tester,
  ) async {
    final repo = _FakeRepo()..failAdd = true;
    await _open(tester, repo);

    await tester.tap(find.text('Alex'));
    await tester.pump();
    await tester.tap(find.text('Ajouter au banc'));
    await tester.pumpAndSettle();

    expect(find.text('Ajouter un joueur'), findsOneWidget);
    expect(find.text('Joueur ajouté directement sur le banc.'), findsNothing);
    // La fenêtre peut être refermée : le bouton redevient actif.
    expect(repond(tester, bouton('Ajouter au banc')), isTrue);
  });

  testWidgets('lecture des joueurs impossible : bouton Réessayer', (
    tester,
  ) async {
    final repo = _FakeRepo()..failOptions = true;
    await _open(tester, repo);
    expect(find.text('Réessayer'), findsOneWidget);

    repo.failOptions = false;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Alex'), findsOneWidget);
  });
}

Future<void> _open(WidgetTester tester, _FakeRepo repo) async {
  tester.view
    ..physicalSize = const Size(1170, 2532)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [matchLiveRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) {
              // Garde l'état du Live en vie, comme l'onglet Live réel.
              ref.watch(matchLiveStateProvider('m1'));
              return TextButton(
                onPressed: () =>
                    showMatchLiveAddPlayerSheet(context, ref, matchId: 'm1'),
                child: const Text('ouvrir'),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
}

class _FakeRepo implements MatchLiveRepository {
  final sent = <String>[];
  bool failAdd = false;
  bool failOptions = false;

  @override
  Future<MatchLiveStateBundle> fetchLiveState(String matchId) async =>
      MatchLiveStateBundle.fromRpc({
        'match_id': matchId,
        'session_exists': true,
        'state': 'running',
        'entries': const [],
        'events': const [],
      });

  @override
  Stream<void> watchChanges(String matchId) => const Stream<void>.empty();

  @override
  Future<MatchLiveAddPlayerOptions> fetchAddPlayerOptions(
    String matchId, {
    Map<String, String> sheetNames = const {},
  }) async {
    if (failOptions) throw Exception('réseau coupé');
    return MatchLiveAddPlayerOptions.fromRpc({
      'match_id': matchId,
      'session_state': 'running',
      'roster': [
        {'season_player_id': 'sp-1', 'display_name': 'Alex'},
      ],
      'guests': const [],
    });
  }

  @override
  Future<MatchLiveStateBundle> addLivePlayers({
    required String matchId,
    required List<MatchLiveAddPlayerRequest> players,
    String? reason,
  }) async {
    if (failAdd) throw Exception('réseau coupé');
    for (final p in players) {
      sent.add(
          '${p.kind}:${p.seasonPlayerId ?? p.guestPlayerId ?? p.firstName}');
    }
    return fetchLiveState(matchId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
