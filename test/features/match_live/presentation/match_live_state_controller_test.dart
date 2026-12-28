import 'dart:async';

import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  _pendingScoreTests();
  test(
    'réseau coupé : le pilote est prévenu, sa saisie attend puis part au retour',
    () async {
      final repository = _ControlledMatchLiveRepository(_bundle(score: 0));
      final container = ProviderContainer(
        overrides: [matchLiveRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      addTearDown(repository.dispose);

      final provider = matchLiveStateProvider('match-1');
      final subscription =
          container.listen(provider, (_, __) {}, fireImmediately: true);
      addTearDown(subscription.close);
      for (final p in [
        matchLiveConnectionLostSinceProvider('match-1'),
        matchLivePendingScoreCountProvider('match-1'),
        matchLiveActionMessageProvider('match-1'),
      ]) {
        final sub = container.listen(p, (_, __) {}, fireImmediately: true);
        addTearDown(sub.close);
      }
      await container.read(provider.future);
      await _waitUntil(() => repository.pendingFetches.length == 1);
      repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
      await _flush();

      final notifier = container.read(provider.notifier);
      repository.heartbeatErrors.add(TimeoutException('coupure'));
      await notifier.heartbeatPilot();
      expect(
        container.read(matchLiveConnectionLostSinceProvider('match-1')),
        isNotNull,
      );

      await notifier.adjustScore(team: 'us', delta: 1);
      expect(
        container.read(matchLivePendingScoreCountProvider('match-1')),
        1,
      );
      expect(repository.scoreOperationIds, isEmpty);
      expect(
        container.read(matchLiveActionMessageProvider('match-1')),
        isNull, // l'encadré « Pas de réseau » du Live le dit déjà
      );

      await notifier.heartbeatPilot();
      await _flush();
      expect(
        container.read(matchLiveConnectionLostSinceProvider('match-1')),
        isNull,
      );
      expect(repository.claimCalls, 1);
      expect(repository.scoreOperationIds, hasLength(1));
      expect(
        container.read(matchLivePendingScoreCountProvider('match-1')),
        0,
      );
    },
  );

  test('les messages d’un même but ne provoquent qu’une relecture', () async {
    final repository = _ControlledMatchLiveRepository(_bundle(score: 0));
    final container = ProviderContainer(
      overrides: [matchLiveRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    addTearDown(repository.dispose);

    final provider = matchLiveStateProvider('match-1');
    final subscription =
        container.listen(provider, (_, __) {}, fireImmediately: true);
    addTearDown(subscription.close);
    await container.read(provider.future);
    await _waitUntil(() => repository.pendingFetches.length == 1);
    repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
    await _flush();

    // Un but : la session deux fois, puis l’événement.
    for (var i = 0; i < 3; i++) {
      repository.emitChange();
    }
    await Future<void>.delayed(matchLiveChangesWindow * 2);
    expect(repository.pendingFetches, hasLength(1));
    repository.pendingFetches.removeAt(0).complete(_bundle(score: 1));
    await _flush();
    expect(container.read(provider).value?.session.scoreOwn, 1);

    // Le but suivant est bien relu à son tour.
    repository.emitChange();
    await Future<void>.delayed(matchLiveChangesWindow * 2);
    expect(repository.pendingFetches, hasLength(1));
    repository.pendingFetches.removeAt(0).complete(_bundle(score: 2));
    await _flush();
  });

  test('an older Live refresh cannot overwrite a newer snapshot', () async {
    final repository = _ControlledMatchLiveRepository(_bundle(score: 0));
    final container = ProviderContainer(
      overrides: [matchLiveRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    addTearDown(repository.dispose);

    final provider = matchLiveStateProvider('match-1');
    final subscription = container.listen(
      provider,
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);

    await container.read(provider.future);

    // build() fait volontairement une relecture juste après avoir installé
    // Realtime afin de fermer la fenêtre fetch -> abonnement.
    await _waitUntil(() => repository.pendingFetches.length == 1);
    repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
    await _flush();

    repository.emitChange();
    await _waitUntilElapsed(() => repository.pendingFetches.length == 1);
    final older = repository.pendingFetches.removeAt(0);

    repository.emitChange();
    await _waitUntilElapsed(() => repository.pendingFetches.length == 1);
    final newer = repository.pendingFetches.removeAt(0);

    newer.complete(_bundle(score: 2));
    await _flush();
    expect(container.read(provider).value?.session.scoreOwn, 2);

    older.complete(_bundle(score: 1));
    await _flush();

    expect(
      container.read(provider).value?.session.scoreOwn,
      2,
      reason: 'la réponse plus ancienne ne doit jamais remettre le Live à 1-0',
    );
  });

  test(
    'a failed mutation reloads authoritative state before reporting it',
    () async {
      final repository = _ControlledMatchLiveRepository(
        _bundle(score: 0),
        scoreMutationErrors: [
          StateError('network response lost'),
          StateError('retry also failed'),
        ],
      );
      final container = ProviderContainer(
        overrides: [matchLiveRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      addTearDown(repository.dispose);

      final provider = matchLiveStateProvider('match-1');
      final subscription = container.listen(
        provider,
        (_, __) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);
      final messageSubscription = container.listen(
        matchLiveActionMessageProvider('match-1'),
        (_, __) {},
        fireImmediately: true,
      );
      addTearDown(messageSubscription.close);

      await container.read(provider.future);
      await _waitUntil(() => repository.pendingFetches.length == 1);
      repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
      await _flush();

      final mutation =
          container.read(provider.notifier).adjustScore(team: 'us', delta: 1);

      await _waitUntil(() => repository.pendingFetches.length == 1);
      repository.pendingFetches.removeAt(0).complete(_bundle(score: 1));

      await expectLater(mutation, throwsA(isA<StateError>()));
      expect(container.read(provider).value?.session.scoreOwn, 1);
      expect(
        container.read(matchLiveActionMessageProvider('match-1')),
        contains('Action non confirmée'),
      );
    },
  );

  test(
    'a lost score response retries with the exact same operation id',
    () async {
      final repository = _ControlledMatchLiveRepository(
        _bundle(score: 0),
        scoreMutationErrors: [StateError('network response lost after commit')],
        scoreMutationResult: _bundle(score: 1),
      );
      final container = ProviderContainer(
        overrides: [matchLiveRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      addTearDown(repository.dispose);

      final provider = matchLiveStateProvider('match-1');
      final subscription = container.listen(
        provider,
        (_, __) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);

      await container.read(provider.future);
      await _waitUntil(() => repository.pendingFetches.length == 1);
      repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
      await _flush();

      await container.read(provider.notifier).adjustScore(team: 'us', delta: 1);

      expect(repository.scoreOperationIds, hasLength(2));
      expect(repository.scoreOperationIds[1], repository.scoreOperationIds[0]);
      expect(
        repository.scoreOperationIds.first,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      expect(container.read(provider).value?.session.scoreOwn, 1);
    },
  );

  test(
    'a Live write that never answers is cut short and resynchronised',
    () async {
      final repository = _ControlledMatchLiveRepository(_bundle(score: 0))
        ..hangOnEndMatch = true;
      final container = ProviderContainer(
        overrides: [
          matchLiveRepositoryProvider.overrideWithValue(repository),
          matchLiveWriteTimeoutProvider.overrideWithValue(
            const Duration(milliseconds: 40),
          ),
          matchLiveReadTimeoutProvider.overrideWithValue(
            const Duration(seconds: 5),
          ),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(repository.dispose);

      final provider = matchLiveStateProvider('match-1');
      final subscription = container.listen(
        provider,
        (_, __) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);

      await container.read(provider.future);
      await _waitUntil(() => repository.pendingFetches.length == 1);
      repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
      await _flush();

      final pending = container.read(provider.notifier).endMatch();
      // La resynchronisation qui suit l'echec lit l'etat reel du serveur. Elle
      // ne part qu'une fois le delai d'ecriture reellement expire.
      await _waitUntilElapsed(() => repository.pendingFetches.length == 1);
      repository.pendingFetches.removeAt(0).complete(_bundle(score: 3));

      await expectLater(pending, throwsA(isA<TimeoutException>()));
      expect(repository.endMatchCalls, 1);
      expect(container.read(provider).value?.session.scoreOwn, 3);
      expect(
        container.read(matchLiveActionMessageProvider('match-1')),
        contains('mis à jour'),
      );
    },
  );

  test('saveLiveLineup forwards the rendered lineup revision', () async {
    final repository = _ControlledMatchLiveRepository(_bundle(score: 0));
    final container = ProviderContainer(
      overrides: [matchLiveRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    addTearDown(repository.dispose);

    final provider = matchLiveStateProvider('match-1');
    final subscription = container.listen(
      provider,
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);

    await container.read(provider.future);
    await _waitUntil(() => repository.pendingFetches.length == 1);
    repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
    await _flush();

    await container.read(provider.notifier).saveLiveLineup(
      entries: const [],
      expectedLineupRevision: 42,
    );

    expect(repository.lastExpectedLineupRevision, 42);
  });
}

MatchLiveStateBundle _bundle({
  required int score,
  String state = 'running',
  int pilotTurn = 1,
  bool pilotActive = false,
}) {
  return MatchLiveStateBundle.fromRpc({
    'match_id': 'match-1',
    'session_exists': true,
    'state': state,
    'pilot_turn': pilotTurn,
    'pilot_active': pilotActive,
    'planned_duration_minutes': 90,
    'half': 1,
    'elapsed_seconds': 60,
    'score_as_grinta': score,
    'score_adverse': 0,
    'exported': false,
    'lineup_revision': 1,
    'events': const [],
    'substitute_counts': const <String, int>{},
  });
}

Future<
    ({
      ProviderContainer container,
      _ControlledMatchLiveRepository repository,
      MatchLiveStateController notifier,
    })> _liveForPendingTests({List<Object> scoreErrors = const []}) async {
  final repository = _ControlledMatchLiveRepository(
    _bundle(score: 0),
    scoreMutationErrors: scoreErrors,
  );
  final container = ProviderContainer(
    overrides: [matchLiveRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  addTearDown(repository.dispose);
  final provider = matchLiveStateProvider('match-1');
  addTearDown(
    container.listen(provider, (_, __) {}, fireImmediately: true).close,
  );
  for (final p in [
    matchLiveConnectionLostSinceProvider('match-1'),
    matchLivePendingScoreCountProvider('match-1'),
    matchLiveActionMessageProvider('match-1'),
  ]) {
    addTearDown(container.listen(p, (_, __) {}, fireImmediately: true).close);
  }
  await container.read(provider.future);
  await _waitUntil(() => repository.pendingFetches.length == 1);
  repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
  await _flush();
  return (
    container: container,
    repository: repository,
    notifier: container.read(provider.notifier),
  );
}

void _pendingScoreTests() {
  test(
    'réponse perdue : la saisie est gardée et on ne dit pas de la refaire',
    () async {
      final live = await _liveForPendingTests(
        scoreErrors: [TimeoutException('a'), TimeoutException('b')],
      );
      await live.notifier.adjustScore(team: 'us', delta: 1);

      expect(
        live.container.read(matchLivePendingScoreCountProvider('match-1')),
        1,
      );
      final message =
          live.container.read(matchLiveActionMessageProvider('match-1'));
      expect(message, contains('Ne la refais pas'));
      expect(message, isNot(contains('réessaie')));
    },
  );

  test('panne passagère du serveur : la saisie gardée n’est pas supprimée',
      () async {
    final live = await _liveForPendingTests(
      scoreErrors: [PostgrestException(message: 'bad gateway', code: '502')],
    );
    live.repository.heartbeatErrors.add(TimeoutException('coupure'));
    await live.notifier.heartbeatPilot();
    await live.notifier.adjustScore(team: 'us', delta: 1);
    expect(
      live.container.read(matchLivePendingScoreCountProvider('match-1')),
      1,
    );

    await live.notifier.heartbeatPilot();
    await _flush();
    // Première tentative : panne 502, la saisie reste en attente.
    expect(
      live.container.read(matchLivePendingScoreCountProvider('match-1')),
      1,
    );
    await live.notifier.heartbeatPilot();
    await _flush();
    expect(
      live.container.read(matchLivePendingScoreCountProvider('match-1')),
      0,
    );
    expect(live.repository.scoreOperationIds.toSet(), hasLength(1));
  });

  test('second appui sur « + » pendant l’envoi : message, pas de 2e but',
      () async {
    final live = await _liveForPendingTests();
    final first = live.notifier.adjustScore(team: 'us', delta: 1);
    await live.notifier.adjustScore(team: 'us', delta: 1);
    await first;
    expect(
      live.container.read(matchLiveActionMessageProvider('match-1')),
      contains('en cours d’envoi'),
    );
    expect(live.repository.scoreOperationIds, hasLength(1));
  });

  test('double appui sur Fin : une seule requête part', () async {
    final live = await _liveForPendingTests();
    live.repository.hangOnEndMatch = true;
    final first = live.notifier.endMatch();
    await live.notifier.endMatch();
    expect(live.repository.endMatchCalls, 1);
    first.ignore();
  });

  test('relecture ratée : avertissement, puis effacé au retour du réseau',
      () async {
    final live = await _liveForPendingTests();
    final stale = matchLiveStaleSinceProvider('match-1');
    addTearDown(
      live.container.listen(stale, (_, __) {}, fireImmediately: true).close,
    );
    expect(live.container.read(stale), isNull);

    live.repository.emitChange();
    await _waitUntilElapsed(() => live.repository.pendingFetches.length == 1);
    live.repository.pendingFetches
        .removeAt(0)
        .completeError(TimeoutException('coupure'));
    await _flush();
    expect(live.container.read(stale), isNotNull);

    live.repository.emitChange();
    await _waitUntilElapsed(() => live.repository.pendingFetches.length == 1);
    live.repository.pendingFetches.removeAt(0).complete(_bundle(score: 0));
    await _flush();
    expect(live.container.read(stale), isNull);
  });

  // Coupure, but saisi, puis retour du réseau : [back] est ce que répond alors
  // le serveur.
  Future<
      ({
        int pending,
        int sent,
        int claims,
        String? message,
      })> goalDuringOutage(MatchLiveStateBundle back) async {
    final live = await _liveForPendingTests();
    live.repository.heartbeatErrors.add(TimeoutException('coupure'));
    await live.notifier.heartbeatPilot();
    await live.notifier.adjustScore(team: 'them', delta: 1);
    live.repository.heartbeatResult = back;
    await live.notifier.heartbeatPilot();
    await _flush();
    return (
      pending:
          live.container.read(matchLivePendingScoreCountProvider('match-1')),
      sent: live.repository.scoreOperationIds.length,
      claims: live.repository.claimCalls,
      message: live.container.read(matchLiveActionMessageProvider('match-1')),
    );
  }

  test('retour du réseau, personne d’autre n’a piloté : le but part', () async {
    final after = await goalDuringOutage(_bundle(score: 0));
    expect((after.pending, after.sent, after.claims), (0, 1, 1));
  });

  test('un autre pilote en ce moment : le but gardé ne part jamais', () async {
    final after = await goalDuringOutage(
      _bundle(score: 0, pilotTurn: 2, pilotActive: true),
    );
    expect((after.pending, after.sent, after.claims), (0, 0, 0));
    expect(after.message, contains('vérifie le score'));
  });

  test('un autre a piloté puis est parti : le but ne compte pas deux fois',
      () async {
    final after = await goalDuringOutage(_bundle(score: 0, pilotTurn: 2));
    expect((after.pending, after.sent), (0, 0));
  });

  test('match terminé par un autre pendant la coupure : pas de reprise',
      () async {
    final after = await goalDuringOutage(
      _bundle(score: 0, pilotTurn: 2, state: 'finished'),
    );
    expect((after.pending, after.sent, after.claims), (0, 0, 0));
    expect(after.message, isNot(contains('tu pilotes')));
  });

  test('refus définitif du serveur : la saisie gardée est abandonnée',
      () async {
    final live = await _liveForPendingTests(
      scoreErrors: [PostgrestException(message: 'refusé', code: '42501')],
    );
    live.repository.heartbeatErrors.add(TimeoutException('coupure'));
    await live.notifier.heartbeatPilot();
    await live.notifier.adjustScore(team: 'us', delta: 1);
    await live.notifier.heartbeatPilot();
    await _flush();
    expect(
      live.container.read(matchLivePendingScoreCountProvider('match-1')),
      0,
    );
    expect(
      live.container.read(matchLiveActionMessageProvider('match-1')),
      contains('refusée'),
    );
  });
}

Future<void> _waitUntil(bool Function() predicate) async {
  for (var attempt = 0; attempt < 100; attempt += 1) {
    if (predicate()) return;
    await _flush();
  }
  fail('Condition non atteinte dans le délai du test.');
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

/// Attente qui laisse reellement s'ecouler le temps, pour les cas ou c'est un
/// delai qui doit expirer et non une simple file de microtaches a vider.
Future<void> _waitUntilElapsed(bool Function() predicate) async {
  for (var attempt = 0; attempt < 400; attempt += 1) {
    if (predicate()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('Condition non atteinte dans le délai du test.');
}

class _ControlledMatchLiveRepository implements MatchLiveRepository {
  _ControlledMatchLiveRepository(
    this.initial, {
    List<Object>? scoreMutationErrors,
    this.scoreMutationResult,
  }) : scoreMutationErrors = List<Object>.of(scoreMutationErrors ?? const []);

  final MatchLiveStateBundle initial;
  final MatchLiveStateBundle? scoreMutationResult;
  final List<Object> scoreMutationErrors;
  final List<String> scoreOperationIds = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final List<Completer<MatchLiveStateBundle>> pendingFetches = [];
  int? lastExpectedLineupRevision;
  var _fetchCount = 0;
  var endMatchCalls = 0;
  bool hangOnEndMatch = false;
  final List<Object> heartbeatErrors = [];
  MatchLiveStateBundle? heartbeatResult;
  int claimCalls = 0;

  void emitChange() => _changes.add(null);

  void dispose() => _changes.close();

  @override
  Future<MatchLiveStateBundle> fetchLiveState(String matchId) {
    if (_fetchCount++ == 0) return Future.value(initial);
    final completer = Completer<MatchLiveStateBundle>();
    pendingFetches.add(completer);
    return completer.future;
  }

  @override
  Future<MatchLiveStateBundle> adjustScore({
    required String matchId,
    required String team,
    required int delta,
    required String operationId,
    String? scorerParticipantId,
  }) async {
    scoreOperationIds.add(operationId);
    if (scoreMutationErrors.isNotEmpty) {
      throw scoreMutationErrors.removeAt(0);
    }
    return scoreMutationResult ?? initial;
  }

  @override
  Future<MatchLiveStateBundle> heartbeatPilot({required String matchId}) async {
    if (heartbeatErrors.isNotEmpty) throw heartbeatErrors.removeAt(0);
    return heartbeatResult ?? initial;
  }

  @override
  Future<MatchLiveStateBundle> claimPilot({
    required String matchId,
    int? plannedDurationMinutes,
  }) async {
    claimCalls += 1;
    return initial;
  }

  @override
  Future<MatchLiveStateBundle> saveLiveLineup({
    required String matchId,
    required List<Map<String, dynamic>> entries,
    required int expectedLineupRevision,
    List<({String playerIn, String playerOut})> substitutions = const [],
  }) async {
    lastExpectedLineupRevision = expectedLineupRevision;
    return initial;
  }

  @override
  Future<MatchLiveStateBundle> endMatch({
    required String matchId,
    String? reason,
  }) {
    endMatchCalls += 1;
    if (hangOnEndMatch) {
      // Une requete qui ne repond jamais : le cas que seule une limite de
      // temps peut trancher.
      return Completer<MatchLiveStateBundle>().future;
    }
    return Future.value(initial);
  }

  @override
  Stream<void> watchChanges(String matchId) => _changes.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw UnsupportedError(
      'Unexpected repository call: ${invocation.memberName}',
    );
  }
}
