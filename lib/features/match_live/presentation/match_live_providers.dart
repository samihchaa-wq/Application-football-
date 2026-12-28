import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/network/confirmed_write.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/domain/match_live_session.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_pilot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final Random _scoreOperationRandom = Random.secure();
const Duration matchLiveFallbackPollInterval = Duration(seconds: 30);

/// Attente avant de relire le Live après un message du temps réel, pour réunir
/// ceux d'un même geste.
const Duration matchLiveChangesWindow = Duration(milliseconds: 150);
const Duration matchLivePilotHeartbeatInterval = Duration(seconds: 15);

/// Vrai si le serveur a répondu par une panne passagère (surcharge, coupure
/// côté serveur, conflit à rejouer) : la saisie doit alors être gardée et
/// renvoyée, pas supprimée. Seul un refus définitif (droit perdu, match
/// terminé, données invalides) justifie d'abandonner la saisie.
bool matchLiveIsTransientServerError(PostgrestException error) {
  final code = (error.code ?? '').trim();
  if (code.isEmpty) return true;
  if (RegExp(r'^\d{3}$').hasMatch(code)) {
    return code.startsWith('5') || code == '408' || code == '429';
  }
  return code.startsWith('08') ||
      code.startsWith('53') ||
      code.startsWith('57') ||
      code == 'PT503' ||
      code == '40P01' ||
      const {'PGRST000', 'PGRST001', 'PGRST002', 'PGRST003'}.contains(code);
}

String _newScoreOperationId() {
  final bytes = List<int>.generate(
    16,
    (_) => _scoreOperationRandom.nextInt(256),
    growable: false,
  );
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex =
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Vrai si l'utilisateur courant peut valider le compte rendu de ce match :
/// admin, ou coach de la saison du match. Purement indicatif côté client pour
/// choisir l'écran à afficher — l'autorisation réelle est revérifiée côté
/// serveur.
final isMatchCoachOrAdminProvider =
    FutureProvider.autoDispose.family<bool, String>((ref, matchId) async {
  if (ref.watch(isAdminViewProvider)) return true;
  return ref.watch(isMatchLiveCoachProvider(matchId).future);
});

/// Vrai si l'utilisateur courant peut piloter le Live de ce match, selon le
/// réglage du club « Live : qui le pilote » : coach de la saison, administrateurs
/// ou personnes choisies. Un autre profil suit le Live en spectateur. Le
/// serveur refuse de toute façon la place de pilote à tout autre profil.
final isMatchLiveCoachProvider =
    FutureProvider.autoDispose.family<bool, String>((ref, matchId) async {
  final profileId = ref.watch(
    authControllerProvider.select((state) => state.profile?.id),
  );
  if (profileId == null) return false;

  final client = ref.watch(supabaseClientProvider);
  // Le serveur est la référence : il applique le réglage « Live : qui le
  // pilote » (coach, administrateurs, personnes choisies).
  try {
    final allowed = await client.rpc(
      'can_pilot_match_live',
      params: {'p_match_id': matchId},
    );
    if (allowed is bool) return allowed;
  } catch (_) {
    // Réseau ou serveur indisponible : on retombe sur le calcul local.
  }

  final isAdmin = ref.watch(
    authControllerProvider.select((state) => state.profile?.role.isAdmin),
  );
  if (isAdmin == true && ClubRules.adminsCanPilotLive) return true;
  if (!ClubRules.coachCanPilotLive) return false;

  final match = await client
      .from('matches')
      .select('season_id')
      .eq('id', matchId)
      .maybeSingle();
  final seasonId = match?['season_id']?.toString();
  if (seasonId == null) return false;

  final coachRow = await client
      .from('season_players')
      .select('id')
      .eq('season_id', seasonId)
      .eq('profile_id', profileId)
      .eq('is_coach', true)
      .eq('is_active', true)
      .maybeSingle();
  return coachRow != null;
});

/// Message transitoire affiché au coach lorsqu'une écriture Live n'a pas pu
/// être confirmée. Le contrôleur relit d'abord l'état autoritaire du serveur :
/// le message ne remplace donc jamais le snapshot par une supposition locale.
/// Delais des ecritures et relectures du Live, injectables pour les tests.
final matchLiveWriteTimeoutProvider = Provider<Duration>(
  (ref) => kConfirmedWriteTimeout,
);

final matchLiveReadTimeoutProvider = Provider<Duration>(
  (ref) => kConfirmedReadTimeout,
);

/// Depuis quand le réseau est coupé pour le pilote (signe de vie sans
/// réponse). Nul tant que la connexion tient. Sert à avertir le pilote que sa
/// place expire côté serveur (~1 min).
final matchLiveConnectionLostSinceProvider =
    StateProvider.autoDispose.family<DateTime?, String>(
  (ref, matchId) => null,
);

/// Nombre de changements de score gardés en attente sur l'appareil, envoyés
/// dès que le réseau revient.
final matchLivePendingScoreCountProvider =
    StateProvider.autoDispose.family<int, String>((ref, matchId) => 0);

/// Durée au-delà de laquelle le serveur libère la place de pilote.
const Duration matchLivePilotLockLifetime = Duration(seconds: 60);

class _PendingScore {
  const _PendingScore({
    required this.team,
    required this.delta,
    required this.operationId,
    required this.scorerParticipantId,
    required this.pilotTurn,
  });

  final String team;
  final int delta;
  final String operationId;
  final String? scorerParticipantId;

  /// Tour de pilote pendant lequel la saisie a été faite.
  final int? pilotTurn;

  Map<String, Object?> toJson() => {
        'team': team,
        'delta': delta,
        'operationId': operationId,
        'scorerParticipantId': scorerParticipantId,
        'pilotTurn': pilotTurn,
      };

  static _PendingScore? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final team = raw['team'];
    final delta = raw['delta'];
    final operationId = raw['operationId'];
    if (team is! String || delta is! int || operationId is! String) {
      return null;
    }
    final scorer = raw['scorerParticipantId'];
    final turn = raw['pilotTurn'];
    return _PendingScore(
      team: team,
      delta: delta,
      operationId: operationId,
      scorerParticipantId: scorer is String ? scorer : null,
      pilotTurn: turn is int ? turn : null,
    );
  }
}

/// Délai entre deux tentatives de reconnexion tant que le réseau est coupé :
/// la saisie en attente part dans les secondes qui suivent le retour du
/// réseau, sans attendre le prochain signe de vie (15 s).
const Duration matchLiveReconnectProbeInterval = Duration(seconds: 3);

final matchLiveActionMessageProvider =
    StateProvider.autoDispose.family<String?, String>((ref, matchId) => null);

/// Indique qu'une erreur a été signalée par le flux Realtime. Le Live continue
/// alors à se resynchroniser par lecture serveur périodique jusqu'au prochain
/// signal Realtime reçu.
final matchLiveRealtimeDegradedProvider =
    StateProvider.autoDispose.family<bool, String>((ref, matchId) => false);

/// Depuis quand la relecture du Live échoue (réseau coupé). Sert à prévenir
/// celui qui suit le direct : le score affiché n'est peut-être plus à jour.
final matchLiveStaleSinceProvider =
    StateProvider.autoDispose.family<DateTime?, String>((ref, matchId) => null);

final matchLiveStateProvider = AsyncNotifierProvider.autoDispose
    .family<MatchLiveStateController, MatchLiveStateBundle, String>(
  MatchLiveStateController.new,
);

/// Source de vérité du pilote : uniquement le snapshot serveur, jamais un état
/// local.
final livePilotProvider = Provider.autoDispose.family<LivePilot, String>((
  ref,
  matchId,
) {
  final session =
      ref.watch(matchLiveStateProvider(matchId)).valueOrNull?.session;
  if (session == null || !session.pilotActive) return LivePilot.nobody;
  return session.pilotIsMe ? LivePilot.me : LivePilot.other;
});

class MatchLiveStateController
    extends AutoDisposeFamilyAsyncNotifier<MatchLiveStateBundle, String> {
  StreamSubscription<void>? _subscription;
  Timer? _fallbackPollTimer;
  Timer? _reconnectTimer;
  Timer? _changesTimer;
  int _stateGeneration = 0;

  @override
  Future<MatchLiveStateBundle> build(String matchId) async {
    final repository = ref.watch(matchLiveRepositoryProvider);

    final initial = await repository.fetchLiveState(matchId);
    ref.read(matchLiveRealtimeDegradedProvider(matchId).notifier).state = false;
    _subscription = repository.watchChanges(matchId).listen(
      (_) {
        ref.read(matchLiveRealtimeDegradedProvider(matchId).notifier).state =
            false;
        _refreshSoon();
      },
      onError: (Object error, StackTrace stackTrace) {
        AppLogger.error('match_live.watch_changes', error, stackTrace);
        ref.read(matchLiveRealtimeDegradedProvider(matchId).notifier).state =
            true;
        unawaited(_refresh());
      },
    );
    _fallbackPollTimer = Timer.periodic(
      matchLiveFallbackPollInterval,
      (_) => unawaited(_refresh()),
    );
    ref.onDispose(() {
      _subscription?.cancel();
      _fallbackPollTimer?.cancel();
      _reconnectTimer?.cancel();
      _changesTimer?.cancel();
      _changesTimer = null;
    });
    unawaited(_refresh());
    unawaited(_restorePendingScores());
    return initial;
  }

  /// Un but écrit plusieurs lignes, donc plusieurs messages d'un coup : chaque
  /// téléphone qui suit le direct ne relit qu'une fois.
  void _refreshSoon() {
    _changesTimer ??= Timer(matchLiveChangesWindow, () {
      _changesTimer = null;
      unawaited(_refresh());
    });
  }

  Future<void> _refresh() async {
    final generation = ++_stateGeneration;
    final repository = ref.read(matchLiveRepositoryProvider);
    try {
      final bundle = await repository
          .fetchLiveState(arg)
          .timeout(ref.read(matchLiveReadTimeoutProvider));
      ref.read(matchLiveStaleSinceProvider(arg).notifier).state = null;
      if (generation != _stateGeneration) return;
      state = AsyncData(bundle);
    } catch (error, stackTrace) {
      final stale = ref.read(matchLiveStaleSinceProvider(arg).notifier);
      stale.state ??= DateTime.now();
      if (generation != _stateGeneration) return;
      // Une relecture périodique ratée ne doit pas effacer l'écran de
      // pilotage en plein match : on garde les dernières données, la
      // relecture suivante réessaiera.
      if (state.hasValue) return;
      state = AsyncError(error, stackTrace);
    }
  }

  Future<void> _mutate(
    Future<MatchLiveStateBundle> Function(MatchLiveRepository repository)
        action, {
    Duration? writeTimeout,
  }) async {
    final generation = ++_stateGeneration;
    final repository = ref.read(matchLiveRepositoryProvider);
    try {
      final bundle = await action(repository).timeout(
        writeTimeout ?? ref.read(matchLiveWriteTimeoutProvider),
      );
      if (generation != _stateGeneration) {
        unawaited(_refresh());
        return;
      }
      state = AsyncData(bundle);
    } catch (error, stackTrace) {
      AppLogger.error('match_live.mutation', error, stackTrace);

      var resynced = false;
      if (generation == _stateGeneration) {
        try {
          final authoritative = await repository
              .fetchLiveState(arg)
              .timeout(ref.read(matchLiveReadTimeoutProvider));
          if (generation == _stateGeneration) {
            state = AsyncData(authoritative);
            resynced = true;
          }
        } catch (refreshError, refreshStackTrace) {
          AppLogger.error(
            'match_live.mutation_resync',
            refreshError,
            refreshStackTrace,
          );
          // En pleine coupure, on garde le dernier écran connu plutôt que de
          // le remplacer par une erreur.
          if (generation == _stateGeneration && !state.hasValue) {
            state = AsyncError(refreshError, refreshStackTrace);
          }
        }
      }

      ref.read(matchLiveActionMessageProvider(arg).notifier).state = resynced
          ? 'Action non confirmée. L’écran vient d’être mis à jour : '
              'réessaie.'
          : 'Action non confirmée, et le Live n’a pas pu être relu : '
              'vérifie l’écran avant de continuer.';
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  /// Signal technique silencieux : une perte réseau pendant le heartbeat ou
  /// la libération ne doit pas afficher un message toutes les 15 secondes.
  /// Le serveur expirera de toute façon le verrou après environ une minute.
  Future<void> _pilotSignal(
    Future<MatchLiveStateBundle> Function(MatchLiveRepository repository)
        action,
  ) async {
    final generation = ++_stateGeneration;
    final repository = ref.read(matchLiveRepositoryProvider);
    try {
      final bundle = await action(repository).timeout(
        ref.read(matchLiveWriteTimeoutProvider),
      );
      if (generation == _stateGeneration) state = AsyncData(bundle);
    } catch (error, stackTrace) {
      AppLogger.error('match_live.pilot_signal', error, stackTrace);
      if (generation == _stateGeneration) unawaited(_refresh());
    }
  }

  Future<void> claimPilot({int? plannedDurationMinutes}) {
    return _mutate(
      (repository) => repository.claimPilot(
        matchId: arg,
        plannedDurationMinutes: plannedDurationMinutes,
      ),
    );
  }

  Future<void> takeOverPilot() {
    return _mutate(
      (repository) => repository.takeOverPilot(matchId: arg),
    );
  }

  /// Changements de score faits sans réseau, rejoués dans l'ordre au retour
  /// du réseau. Chacun garde son identifiant d'opération : le serveur ignore
  /// un doublon, rejouer est donc sans risque.
  final List<_PendingScore> _pendingScores = [];
  bool _flushing = false;

  void _syncPendingCount() {
    ref.read(matchLivePendingScoreCountProvider(arg).notifier).state =
        _pendingScores.length;
    unawaited(_persistPendingScores());
  }

  String get _pendingStorageKey => 'match_live_pending_scores_$arg';

  /// La file d'attente survit à un rechargement de la page : le serveur ignore
  /// un doublon (même identifiant d'opération), la rejouer est sans risque.
  Future<void> _persistPendingScores() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (_pendingScores.isEmpty) {
        await preferences.remove(_pendingStorageKey);
      } else {
        await preferences.setString(
          _pendingStorageKey,
          jsonEncode([for (final item in _pendingScores) item.toJson()]),
        );
      }
    } catch (_) {
      // Stockage local indisponible : la file reste en mémoire.
    }
  }

  Future<void> _restorePendingScores() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_pendingStorageKey);
      if (raw == null) return;
      final known = {for (final item in _pendingScores) item.operationId};
      for (final entry in jsonDecode(raw) as List) {
        final item = _PendingScore.fromJson(entry);
        if (item != null && !known.contains(item.operationId)) {
          _pendingScores.add(item);
        }
      }
      if (_pendingScores.isEmpty) return;
      ref.read(matchLivePendingScoreCountProvider(arg).notifier).state =
          _pendingScores.length;
      ref.read(matchLiveActionMessageProvider(arg).notifier).state =
          'Gardé sur ce téléphone : '
          '${AppFormats.counted(_pendingScores.length, 'saisie', 'saisies')}, à envoyer '
          'dès que la connexion le permet.';
      _scheduleReconnectProbe();
    } catch (_) {
      // Rien de lisible : on repart sans file d'attente.
    }
  }

  /// Tente une reconnexion rapide (signe de vie) tant que le réseau est
  /// coupé ou qu'une saisie attend d'être envoyée.
  void _scheduleReconnectProbe() {
    if (_reconnectTimer?.isActive ?? false) return;
    _reconnectTimer = Timer(matchLiveReconnectProbeInterval, () {
      _reconnectTimer = null;
      unawaited(heartbeatPilot());
    });
  }

  /// Signe de vie du pilote. Si le réseau est coupé, on le signale (la place
  /// expire côté serveur au bout d'une minute) ; au retour, on reprend la
  /// place si personne ne l'a prise, puis on envoie les saisies en attente.
  Future<void> heartbeatPilot() async {
    final lostProvider = matchLiveConnectionLostSinceProvider(arg);
    final repository = ref.read(matchLiveRepositoryProvider);
    final generation = ++_stateGeneration;
    MatchLiveStateBundle? bundle;
    var serverAnswered = true;
    try {
      bundle = await repository
          .heartbeatPilot(matchId: arg)
          .timeout(ref.read(matchLiveWriteTimeoutProvider));
    } catch (error, stackTrace) {
      AppLogger.error('match_live.pilot_signal', error, stackTrace);
      if (error is! PostgrestException) {
        serverAnswered = false;
        final notifier = ref.read(lostProvider.notifier);
        notifier.state ??= DateTime.now();
        _scheduleReconnectProbe();
        return;
      }
    }

    final wasLost = ref.read(lostProvider) != null;
    ref.read(lostProvider.notifier).state = null;
    if (serverAnswered && bundle != null) {
      if (generation == _stateGeneration) state = AsyncData(bundle);
    } else if (generation == _stateGeneration) {
      await _refresh();
    }
    _dropScoresFromAnEarlierTurn();
    // Une saisie peut être gardée sans que le réseau ait été vu comme coupé,
    // ou retrouvée après un rechargement de la page.
    if (!wasLost && _pendingScores.isEmpty) return;

    // Réseau revenu : reprendre la place si le serveur l'a libérée et que
    // personne d'autre ne l'a prise.
    final session = state.valueOrNull?.session;
    if (session != null &&
        !session.pilotActive &&
        session.state != MatchLiveState.finished) {
      try {
        await claimPilot();
        if (state.valueOrNull?.session.pilotIsMe ?? false) {
          ref.read(matchLiveActionMessageProvider(arg).notifier).state =
              'Réseau revenu : tu pilotes de nouveau le Live.';
        }
      } catch (error) {
        // Refus définitif (droit retiré) : l'envoi ci-dessous le constate et
        // abandonne les saisies. Sinon, on retentera.
        if (error is! PostgrestException ||
            matchLiveIsTransientServerError(error)) {
          if (_pendingScores.isNotEmpty) _scheduleReconnectProbe();
          return;
        }
      }
    }
    await _flushPendingScores();
  }

  /// Un autre téléphone a piloté depuis la saisie : il a pu noter les mêmes
  /// buts. Les envoyer, maintenant ou à la prochaine prise de main, les
  /// compterait deux fois.
  void _dropScoresFromAnEarlierTurn() {
    final turn = state.valueOrNull?.session.pilotTurn;
    if (_pendingScores.every((item) => (item.pilotTurn ?? turn) == turn)) {
      return;
    }
    _pendingScores.clear();
    _syncPendingCount();
    ref.read(matchLiveActionMessageProvider(arg).notifier).state =
        'Un autre téléphone a piloté pendant ta coupure. Ce que tu as saisi '
        'sans réseau n’est pas ajouté, pour ne pas compter un but deux fois : '
        'vérifie le score.';
  }

  Future<void> _flushPendingScores() async {
    if (_flushing || _pendingScores.isEmpty) return;
    _flushing = true;
    try {
      final repository = ref.read(matchLiveRepositoryProvider);
      while (_pendingScores.isNotEmpty) {
        final item = _pendingScores.first;
        try {
          final bundle = await repository
              .adjustScore(
                matchId: arg,
                team: item.team,
                delta: item.delta,
                operationId: item.operationId,
                scorerParticipantId: item.scorerParticipantId,
              )
              .timeout(ref.read(matchLiveWriteTimeoutProvider));
          state = AsyncData(bundle);
          _pendingScores.removeAt(0);
        } on PostgrestException catch (error, stackTrace) {
          if (matchLiveIsTransientServerError(error)) {
            // Panne passagère du serveur : la saisie reste en attente (même
            // identifiant, le serveur ignore un doublon) et repart plus tard.
            AppLogger.error(
                'match_live.pending_score_retry', error, stackTrace);
            _scheduleReconnectProbe();
            break;
          }
          // Refus définitif (place perdue, match terminé…) : inutile de
          // réessayer, la saisie est abandonnée et on le dit.
          AppLogger.error(
              'match_live.pending_score_rejected', error, stackTrace);
          _pendingScores.removeAt(0);
          ref.read(matchLiveActionMessageProvider(arg).notifier).state =
              'Une saisie faite sans réseau a été refusée. Vérifie le score.';
        } catch (error, stackTrace) {
          AppLogger.error('match_live.pending_score_retry', error, stackTrace);
          _scheduleReconnectProbe();
          break;
        }
        _syncPendingCount();
      }
      _syncPendingCount();
      if (_pendingScores.isEmpty) unawaited(_refresh());
    } finally {
      _flushing = false;
    }
  }

  Future<void> releasePilot() {
    return _pilotSignal(
      (repository) => repository.releasePilot(matchId: arg),
    );
  }

  Future<MatchLiveAddPlayerOptions> fetchAddPlayerOptions() {
    return ref.read(matchLiveRepositoryProvider).fetchAddPlayerOptions(
          arg,
          sheetNames: state.valueOrNull?.lineup?.namesByParticipant ?? const {},
        );
  }

  Future<void> addPlayers(
    List<MatchLiveAddPlayerRequest> players, {
    String? reason,
  }) {
    return _mutate(
      (repository) => repository.addLivePlayers(
        matchId: arg,
        players: players,
        reason: reason,
      ),
    );
  }

  Future<void> openWorkspace({int? plannedDurationMinutes}) {
    return _mutate(
      (repository) => repository.openWorkspace(
        matchId: arg,
        plannedDurationMinutes: plannedDurationMinutes,
      ),
    );
  }

  Future<void> confirmStart({String? reason}) {
    return _mutate(
      (repository) => repository.confirmStart(matchId: arg, reason: reason),
    );
  }

  /// Vrai tant qu'une action du chrono (Pause, Mi-temps, Fin…) attend la
  /// réponse du serveur : un double appui la lançait deux fois.
  bool _clockInFlight = false;

  Future<void> _guardedClock(Future<void> Function() action) async {
    if (_clockInFlight) return;
    _clockInFlight = true;
    try {
      await action();
    } finally {
      _clockInFlight = false;
    }
  }

  Future<void> setClockState(String action, {String? reason}) {
    return _guardedClock(
      () => _mutate(
        (repository) => repository.setClockState(
          matchId: arg,
          action: action,
          reason: reason,
        ),
      ),
    );
  }

  /// Vrai tant qu'un changement de score attend la réponse du serveur : un
  /// second appui trop rapproché ajoutait un deuxième but.
  bool _scoreInFlight = false;

  Future<void> adjustScore({
    required String team,
    required int delta,
    String? scorerParticipantId,
  }) async {
    if (_scoreInFlight) {
      ref.read(matchLiveActionMessageProvider(arg).notifier).state =
          'Saisie en cours d’envoi : attends une seconde avant d’appuyer '
          'de nouveau.';
      return;
    }
    _scoreInFlight = true;
    try {
      await _adjustScore(
        team: team,
        delta: delta,
        scorerParticipantId: scorerParticipantId,
      );
    } finally {
      _scoreInFlight = false;
    }
  }

  Future<void> _adjustScore({
    required String team,
    required int delta,
    String? scorerParticipantId,
  }) {
    final operationId = _newScoreOperationId();
    final pilotTurn = state.valueOrNull?.session.pilotTurn;
    final attemptTimeout = ref.read(matchLiveWriteTimeoutProvider);
    final attemptBudget = attemptTimeout * 2 + const Duration(seconds: 1);
    // Réseau déjà coupé (signe de vie sans réponse) ou envoi qui échoue sans
    // réponse du serveur : on garde la saisie sur l'appareil.
    void keepForLater() {
      _pendingScores.add(
        _PendingScore(
          team: team,
          delta: delta,
          operationId: operationId,
          scorerParticipantId: scorerParticipantId,
          pilotTurn: pilotTurn,
        ),
      );
      _syncPendingCount();
      // Pas de message en plus : l'encadré « Pas de réseau » du Live compte
      // déjà les saisies gardées.
      _scheduleReconnectProbe();
    }

    if (ref.read(matchLiveConnectionLostSinceProvider(arg)) != null) {
      keepForLater();
      return Future<void>.value();
    }
    return _mutate((repository) async {
      Future<MatchLiveStateBundle> send() => repository
          .adjustScore(
            matchId: arg,
            team: team,
            delta: delta,
            operationId: operationId,
            scorerParticipantId: scorerParticipantId,
          )
          .timeout(attemptTimeout);

      try {
        return await send();
      } catch (_) {
        return send();
      }
    }, writeTimeout: attemptBudget)
        .catchError((Object error, StackTrace st) {
      if ((error is PostgrestException &&
              !matchLiveIsTransientServerError(error)) ||
          error is AuthException ||
          error is StateError) {
        Error.throwWithStackTrace(error, st);
      }
      keepForLater();
      // _mutate a écrit « réessaie » : faux ici, la saisie est gardée et sera
      // envoyée. Un second appui compterait le but deux fois.
      ref.read(matchLiveActionMessageProvider(arg).notifier).state =
          'Saisie gardée, elle sera envoyée dès que la connexion le permet. '
          'Ne la refais pas.';
    });
  }

  Future<void> saveLiveLineup({
    required List<Map<String, dynamic>> entries,
    required int expectedLineupRevision,
    List<({String playerIn, String playerOut})> substitutions = const [],
  }) {
    return _mutate(
      (repository) => repository.saveLiveLineup(
        matchId: arg,
        entries: entries,
        expectedLineupRevision: expectedLineupRevision,
        substitutions: substitutions,
      ),
    );
  }

  Future<void> changeFormation({
    required String formationCode,
    required List<Map<String, dynamic>> entries,
    required int expectedLineupRevision,
  }) {
    return _mutate(
      (repository) => repository.changeLiveFormation(
        matchId: arg,
        formationCode: formationCode,
        entries: entries,
        expectedLineupRevision: expectedLineupRevision,
      ),
    );
  }

  Future<void> deleteEvent(String eventId) {
    return _mutate(
      (repository) => repository.deleteEvent(matchId: arg, eventId: eventId),
    );
  }

  Future<void> setEventScorer(
    String eventId, {
    String? scorerParticipantId,
    bool isOpponentOwnGoal = false,
    String? assistParticipantId,
  }) {
    return _mutate(
      (repository) => repository.setEventScorer(
        matchId: arg,
        eventId: eventId,
        scorerParticipantId: scorerParticipantId,
        isOpponentOwnGoal: isOpponentOwnGoal,
        assistParticipantId: assistParticipantId,
      ),
    );
  }

  Future<void> endMatch({String? reason}) {
    return _guardedClock(
      () => _mutate(
        (repository) => repository.endMatch(matchId: arg, reason: reason),
      ),
    );
  }

  Future<void> reopen({String? reason}) {
    return _mutate(
      (repository) => repository.reopen(matchId: arg, reason: reason),
    );
  }

  Future<void> restartSession({String? reason}) {
    return _mutate(
      (repository) => repository.restartSession(matchId: arg, reason: reason),
    );
  }
}
