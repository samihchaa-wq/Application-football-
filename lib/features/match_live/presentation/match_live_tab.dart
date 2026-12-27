import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

import 'dart:async';

import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/features/sports_management/presentation/match_report_page.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/pf_status_banner.dart';
import 'package:petit_filet/core/widgets/route_redirect.dart';
import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:petit_filet/features/match_live/domain/match_live_session.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_pilot.dart';
import 'package:petit_filet/features/match_live/presentation/page_close_release.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_pre_kickoff_page.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_running_page.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_notice_snack_bar.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Point d'entrée de l'onglet "Tableau blanc" dans la fiche du match :
/// aiguille vers l'écran de préparation, le direct ou le récapitulatif selon
/// l'état de la session live. Pendant le match, le coach de la saison arrive
/// directement en pilotage ; tous les autres, administrateurs compris, arrivent
/// directement en spectateur.
class MatchLiveTab extends ConsumerWidget {
  const MatchLiveTab({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<String?>(matchLiveActionMessageProvider(matchId), (
      previous,
      next,
    ) {
      if (next == null || next == previous) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(liveNoticeSnackBar(next));
      ref.read(matchLiveActionMessageProvider(matchId).notifier).state = null;
    });

    final canEditAsync = ref.watch(isMatchCoachOrAdminProvider(matchId));
    final isCoachAsync = ref.watch(isMatchLiveCoachProvider(matchId));
    final stateAsync = ref.watch(matchLiveStateProvider(matchId));

    return stateAsync.when(
      loading: () => const Center(
        child: PfLoader.page(
          message: 'Le Live se prépare…',
          semanticLabel: 'Chargement du Live',
        ),
      ),
      error: (error, _) => Center(
        child: PfErrorRetry(
          message: humanizeError(error),
          onRetry: () => ref.invalidate(matchLiveStateProvider(matchId)),
        ),
      ),
      data: (bundle) {
        final canEdit = canEditAsync.valueOrNull ?? false;
        final isCoach = isCoachAsync.valueOrNull ?? false;

        try {
          // Compte rendu validé : le résultat, les buts et le vote sont sur la
          // page du match. Un joueur resté ici gardait « Le compte rendu
          // apparaîtra ici une fois validé », même des jours plus tard.
          final validated =
              ref.watch(matchInfoProvider(matchId)).valueOrNull?.isFinished ??
                  false;
          if (validated && canEditAsync.valueOrNull == false) {
            return RouteRedirect('/matches/$matchId');
          }

          // Live jamais lancé et match commencé depuis plus de 2 h : plus de
          // direct à suivre. Admin / coach : saisie du compte rendu ; les
          // autres : message d'absence d'information.
          final neverStarted = !bundle.session.sessionExists ||
              bundle.session.state == MatchLiveState.notStarted;
          if (neverStarted &&
              isMatchLiveAbandoned(
                ref.watch(matchInfoProvider(matchId)).valueOrNull?.kickoffAt,
              )) {
            if (canEdit) {
              return MatchReportView(matchId: matchId, embedded: true);
            }
            const message =
                'Ce match a commencé sans Live : les pronostics sont clos. '
                'Le compte rendu apparaîtra ici une fois validé.';
            if (NouveauDesign.actif) {
              return const MessageLiveNuit(message, gris: true);
            }
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(message, textAlign: TextAlign.center),
              ),
            );
          }
          if (bundle.session.state != MatchLiveState.finished) {
            final cannotStart = !isCoach && canEdit && neverStarted;
            Widget child = isCoach
                ? _CoachLiveView(matchId: matchId, bundle: bundle)
                : _spectatorView(bundle, namesOnly: cannotStart);
            // Un admin qui ne peut pas piloter ne voyait que la composition,
            // sans rien pour lancer le direct ni savoir pourquoi : dans un
            // club sans coach désigné, personne ne pouvait le démarrer.
            if (cannotStart) {
              const title = 'Tu ne peux pas lancer le Live';
              const message = 'Désigne le coach dans Effectif, ou change '
                  '«\u00A0Live : qui le pilote\u00A0» dans Réglages du club, '
                  'rubrique «\u00A0Live : outils du coach\u00A0».';
              const action = 'Désigner le coach';
              void designate() => context.go('/effectif');
              child = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (NouveauDesign.actif)
                    MessageLiveNuit(
                      title,
                      suite: message,
                      bouton: NuitBouton.rouge(
                        action,
                        large: false,
                        onTap: designate,
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: PfStatusBanner(
                        title: title,
                        message: message,
                        compact: true,
                        action: TextButton(
                          onPressed: designate,
                          child: const Text(action),
                        ),
                      ),
                    ),
                  child,
                ],
              );
            }
            return _LiveRealtimeBoundary(matchId: matchId, child: child);
          }

          final page = MatchLiveRunningPage(
            matchId: matchId,
            bundle: bundle,
            canEdit: canEdit,
          );
          if (!canEdit) return page;
          return _LiveRealtimeBoundary(matchId: matchId, child: page);
        } catch (error, stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'match_live',
              context: ErrorDescription('construction du Live'),
            ),
          );
          if (NouveauDesign.actif) {
            return const MessageLiveNuit(
              'Impossible d’afficher le Live pour le moment. Réessaie.',
            );
          }
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Impossible d’afficher le Live pour le moment. Réessaie.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
      },
    );
  }
}

/// Vue spectateur : composition prévue avant le coup d'envoi, direct ensuite.
Widget _spectatorView(MatchLiveStateBundle bundle, {bool namesOnly = false}) {
  final session = bundle.session;
  if (session.sessionExists && session.state != MatchLiveState.notStarted) {
    return MatchLiveSpectatorView(bundle: bundle);
  }
  return MatchLivePreKickoffSpectatorView(
    bundle: bundle,
    namesOnly: namesOnly,
  );
}

/// Coach de T-15 à la fin du match. La place de pilote n'est demandée au
/// serveur que sur un appui explicite sur « Piloter le Live » : ouvrir
/// l'écran (Effectif, Compo, Admin > Composition) n'envoie plus rien. Après
/// cet appui, un retour au premier plan reprend la place automatiquement
/// (elle est libérée quand l'appli passe en arrière-plan). Si un autre
/// téléphone tient la place, l'écran propose « Prendre la main ».
class _CoachLiveView extends ConsumerStatefulWidget {
  const _CoachLiveView({required this.matchId, required this.bundle});

  final String matchId;
  final MatchLiveStateBundle bundle;

  @override
  ConsumerState<_CoachLiveView> createState() => _CoachLiveViewState();
}

class _CoachLiveViewState extends ConsumerState<_CoachLiveView>
    with WidgetsBindingObserver {
  bool _claiming = false;

  /// Vrai une fois que le coach a demandé la place sur ce téléphone.
  bool _wantsPilot = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Passer en arrière-plan libère la place (voir _PilotSession) : au retour,
    // le coach qui pilotait la reprend sans rien toucher.
    if (state == AppLifecycleState.resumed && _wantsPilot) {
      unawaited(_claim());
    }
  }

  Future<void> _claimFromButton() async {
    _wantsPilot = true;
    await _claim();
  }

  Future<void> _claim() async {
    if (!mounted || _claiming) return;
    if (ref.read(livePilotProvider(widget.matchId)) != LivePilot.nobody) {
      return;
    }
    setState(() => _claiming = true);
    try {
      // Le serveur prend la décision. Si la place est occupée, le snapshot
      // revient avec pilot=other et l'écran propose alors « Prendre la main ».
      await ref
          .read(matchLiveStateProvider(widget.matchId).notifier)
          .claimPilot(
            plannedDurationMinutes:
                widget.bundle.session.planPlannedDurationMinutes,
          );
    } catch (_) {
      // Le contrôleur a déjà affiché un message propre et relu le serveur.
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matchId = widget.matchId;
    final bundle = widget.bundle;
    final pilot = ref.watch(livePilotProvider(matchId));
    // Un autre téléphone a pris la main : ne pas la lui reprendre tout seul
    // au prochain retour au premier plan.
    if (pilot == LivePilot.other) _wantsPilot = false;
    final started = bundle.session.sessionExists &&
        bundle.session.state != MatchLiveState.notStarted;

    return switch (pilot) {
      LivePilot.me => _PilotSession(
          matchId: matchId,
          child: started
              ? MatchLiveRunningPage(
                  matchId: matchId,
                  bundle: bundle,
                  canEdit: true,
                  fullScreen: true,
                )
              : MatchLivePreKickoffPage(
                  matchId: matchId,
                  bundle: bundle,
                  canEdit: true,
                ),
        ),
      LivePilot.other => _withReadOnlyView(
          started,
          bundle,
          _SomeoneElsePilots(
            matchId: matchId,
            pilotName: bundle.session.pilotFirstName,
            onTookOver: () => _wantsPilot = true,
          ),
        ),
      LivePilot.nobody when _claiming => const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: PfLoader.page(
              message: 'Ouverture du pilotage…',
              semanticLabel: 'Ouverture du pilotage du Live',
            ),
          ),
        ),
      LivePilot.nobody => _withReadOnlyView(
          started,
          bundle,
          PilotPlaceAvailable(
            kickoffAt:
                ref.watch(matchInfoProvider(matchId)).valueOrNull?.kickoffAt,
            onClaim: _claimFromButton,
          ),
        ),
    };
  }

  /// Le coach qui ne pilote pas (personne, ou un autre téléphone) voit quand
  /// même le score et les faits du match, en lecture seule, sous le bouton.
  Widget _withReadOnlyView(
    bool started,
    MatchLiveStateBundle bundle,
    Widget top,
  ) {
    if (!started) return top;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [top, _spectatorView(bundle)],
    );
  }
}

/// Personne ne pilote : bouton « Piloter le Live ». Avant l'ouverture du
/// Live (coup d'envoi moins le délai de fermeture des pronostics), le bouton
/// est grisé et l'heure d'ouverture est affichée ; il s'active tout seul à
/// cette heure-là.
@visibleForTesting
class PilotPlaceAvailable extends StatefulWidget {
  const PilotPlaceAvailable({
    super.key,
    required this.kickoffAt,
    required this.onClaim,
    this.now,
  });

  final DateTime? kickoffAt;
  final Future<void> Function() onClaim;

  /// Horloge injectable pour les tests.
  final DateTime Function()? now;

  @override
  State<PilotPlaceAvailable> createState() => _PilotPlaceAvailableState();
}

class _PilotPlaceAvailableState extends State<PilotPlaceAvailable> {
  Timer? _openTimer;

  DateTime _now() => (widget.now ?? DateTime.now)().toUtc();

  DateTime? get _opensAt {
    final kickoff = widget.kickoffAt;
    return kickoff == null ? null : matchLiveOpensAt(kickoff);
  }

  bool get _tooEarly {
    final opensAt = _opensAt;
    return opensAt != null && _now().isBefore(opensAt);
  }

  void _scheduleOpening() {
    _openTimer?.cancel();
    _openTimer = null;
    final opensAt = _opensAt;
    if (opensAt == null) return;
    final wait = opensAt.difference(_now());
    // Au-delà d'une journée, l'écran aura été rouvert entre-temps.
    if (wait <= Duration.zero || wait > const Duration(days: 1)) return;
    _openTimer = Timer(wait + const Duration(milliseconds: 200), () {
      if (mounted) setState(() {});
    });
  }

  @override
  void initState() {
    super.initState();
    _scheduleOpening();
  }

  @override
  void didUpdateWidget(PilotPlaceAvailable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kickoffAt != widget.kickoffAt) _scheduleOpening();
  }

  @override
  void dispose() {
    _openTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tooEarly = _tooEarly;
    final opensAt = _opensAt;
    if (NouveauDesign.actif) {
      final attend = tooEarly && opensAt != null;
      return MessageLiveNuit(
        attend
            ? matchLiveOpensLabel(opensAt, now: _now())
            : 'Personne ne pilote le Live',
        texteKey: attend ? const ValueKey('live-pilot-opens-at') : null,
        bouton: NuitBouton.rouge(
          'Piloter le Live',
          key: const ValueKey('live-pilot-button'),
          large: false,
          onTap: tooEarly ? null : () => unawaited(widget.onClaim()),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 32),
      child: Column(
        children: [
          if (tooEarly && opensAt != null)
            Text(
              matchLiveOpensLabel(opensAt, now: _now()),
              key: const ValueKey('live-pilot-opens-at'),
              textAlign: TextAlign.center,
            )
          else
            const Text('Personne ne pilote le Live',
                textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('live-pilot-button'),
            onPressed: tooEarly ? null : () => unawaited(widget.onClaim()),
            child: const Text('Piloter le Live'),
          ),
        ],
      ),
    );
  }
}

/// Onglet « Piloter » alors qu'un autre téléphone pilote.
class _SomeoneElsePilots extends ConsumerWidget {
  const _SomeoneElsePilots({
    required this.matchId,
    required this.onTookOver,
    this.pilotName,
  });

  final String matchId;
  final String? pilotName;
  final VoidCallback onTookOver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texte = pilotName == null
        ? 'Quelqu’un d’autre pilote déjà le Live'
        : '$pilotName pilote déjà le Live';
    if (NouveauDesign.actif) {
      return MessageLiveNuit(
        texte,
        bouton: !ClubRules.enabled(ClubFeature.liveTakeover)
            ? null
            : NuitBouton.noir(
                'Prendre la main',
                large: false,
                onTap: () => _takeOver(context, ref),
              ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 32),
      child: Column(
        children: [
          Text(
            texte,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          if (ClubRules.enabled(ClubFeature.liveTakeover))
            OutlinedButton(
              onPressed: () => _takeOver(context, ref),
              child: const Text('Prendre la main'),
            ),
        ],
      ),
    );
  }

  Future<void> _takeOver(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: const Text('Prendre la main\u00A0?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Prendre la main'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(matchLiveStateProvider(matchId).notifier).takeOverPilot();
      onTookOver();
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text(
            'Impossible de prendre la main. Réessaie dans un instant.',
          ),
        ),
      );
    }
  }
}

/// Tant qu'elle est affichée, la vue pilote envoie un signe de vie toutes les
/// 15 secondes. Quitter l'écran ou mettre l'application en arrière-plan libère
/// immédiatement la place ; une coupure réseau est couverte par l'expiration
/// serveur d'environ une minute.
class _PilotSession extends ConsumerStatefulWidget {
  const _PilotSession({required this.matchId, required this.child});

  final String matchId;
  final Widget child;

  @override
  ConsumerState<_PilotSession> createState() => _PilotSessionState();
}

/// Libérations de place en attente, par match. Une vue pilote qui disparaît
/// pour être aussitôt remontée (changement d'écran juste après « Démarrer »)
/// ne doit pas rendre la place : la libération part après un court délai,
/// annulée si la vue pilote du même match revient entre-temps.
final Map<String, Timer> _pendingPilotReleases = {};

/// Vues pilote actuellement montées, par match. Au remontage, la nouvelle vue
/// est créée avant que l'ancienne soit détruite : la libération n'est prévue
/// que quand plus aucune vue du match n'est montée.
final Map<String, int> _mountedPilotSessions = {};

/// Délai avant d'envoyer réellement la libération d'une vue pilote fermée.
const Duration _pilotReleaseGrace = Duration(seconds: 3);

class _PilotSessionState extends ConsumerState<_PilotSession>
    with WidgetsBindingObserver {
  Timer? _heartbeatTimer;
  late final MatchLiveStateController _controller;
  late final MatchLiveRepository _repository;
  void Function()? _stopPageCloseRelease;

  @override
  void initState() {
    super.initState();
    _pendingPilotReleases.remove(widget.matchId)?.cancel();
    _mountedPilotSessions.update(
      widget.matchId,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    _repository = ref.read(matchLiveRepositoryProvider);
    _controller = ref.read(matchLiveStateProvider(widget.matchId).notifier);
    WidgetsBinding.instance.addObserver(this);
    _stopPageCloseRelease = registerPilotReleaseOnPageClose(
      supabaseUrl: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
      accessToken: () =>
          ref.read(supabaseClientProvider).auth.currentSession?.accessToken,
      matchId: widget.matchId,
    );
    _heartbeatTimer = Timer.periodic(
      matchLivePilotHeartbeatInterval,
      (_) => unawaited(_controller.heartbeatPilot()),
    );
  }

  void _releaseForBackground() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    unawaited(_controller.releasePilot());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _releaseForBackground();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPageCloseRelease?.call();
    _heartbeatTimer?.cancel();
    final matchId = widget.matchId;
    final repository = _repository;
    final stillMounted = (_mountedPilotSessions[matchId] ?? 1) - 1;
    if (stillMounted > 0) {
      _mountedPilotSessions[matchId] = stillMounted;
      super.dispose();
      return;
    }
    _mountedPilotSessions.remove(matchId);
    _pendingPilotReleases.remove(matchId)?.cancel();
    _pendingPilotReleases[matchId] = Timer(_pilotReleaseGrace, () {
      _pendingPilotReleases.remove(matchId);
      // Le contrôleur peut avoir disparu avec l'écran : on parle directement
      // au dépôt. Un échec est sans suite, le serveur expire la place seul.
      unawaited(repository.releasePilot(matchId: matchId).then<void>(
            (_) {},
            onError: (Object _) {},
          ));
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _LiveRealtimeBoundary extends ConsumerWidget {
  const _LiveRealtimeBoundary({required this.matchId, required this.child});

  final String matchId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final realtimeDegraded = ref.watch(
      matchLiveRealtimeDegradedProvider(matchId),
    );

    // Le nom du pilote n'est utile qu'à qui suit le direct sans pouvoir le
    // piloter : le pilote se connaît, et celui qui pourrait piloter le lit
    // déjà dans « X pilote déjà le Live ».
    final canPilot =
        ref.watch(isMatchLiveCoachProvider(matchId)).valueOrNull ?? false;
    final pilotName = canPilot
        ? null
        : ref.watch(
            matchLiveStateProvider(matchId).select(
              (state) => state.valueOrNull?.session.pilotFirstName,
            ),
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pilotName != null)
          Padding(
            padding: NouveauDesign.actif
                ? const EdgeInsets.fromLTRB(14, 2, 14, 10)
                : const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Text(
              'Pilote\u00A0: $pilotName',
              key: const ValueKey('live-pilot-name'),
              textAlign: TextAlign.center,
              style: NouveauDesign.actif
                  ? NuitTexte.petit.enGris
                  : Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Padding(
          padding: NouveauDesign.actif
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(12, 6, 12, 2),
          child: _ConnectionLostNotice(matchId: matchId),
        ),
        if (realtimeDegraded)
          Padding(
            padding: NouveauDesign.actif
                ? EdgeInsets.zero
                : const EdgeInsets.fromLTRB(12, 6, 12, 2),
            child: const _RealtimeFallbackNotice(),
          ),
        child,
      ],
    );
  }
}

/// Prévient le pilote quand le réseau est coupé : sa place expire côté
/// serveur au bout d'une minute, et ses saisies sont gardées en attente.
class _ConnectionLostNotice extends ConsumerWidget {
  const _ConnectionLostNotice({required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lostSince = ref.watch(matchLiveConnectionLostSinceProvider(matchId));
    final pending = ref.watch(matchLivePendingScoreCountProvider(matchId));
    final staleSince = ref.watch(matchLiveStaleSinceProvider(matchId));
    if (lostSince == null && pending == 0 && staleSince == null) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    return StreamBuilder<int>(
      stream: Stream<int>.periodic(const Duration(seconds: 1), (i) => i),
      builder: (context, _) {
        final String text;
        if (lostSince != null) {
          final left = matchLivePilotLockLifetime.inSeconds -
              DateTime.now().difference(lostSince).inSeconds;
          final place = left > 0
              ? 'tu restes pilote encore $left\u00A0s'
              : 'tu n’es plus pilote, tu reprends la main au retour du '
                  'réseau si personne ne l’a prise';
          final suite = NouveauDesign.actif ? '\n' : ' ';
          text = 'Pas de réseau : $place.'
              '${pending > 0 ? '$suite${AppFormats.counted(pending, 'saisie gardée, envoyée', 'saisies gardées, envoyées')} au retour du réseau.' : ''}';
        } else if (pending > 0) {
          text = '${AppFormats.counted(pending, 'saisie')} en cours d’envoi.';
        } else {
          // Spectateur (ou pilote entre deux signes de vie) : la relecture du
          // direct échoue, le score affiché peut avoir du retard.
          text = 'Pas de réseau : le score affiché n’est peut-être plus à '
              'jour. Il se mettra à jour au retour du réseau.';
        }
        if (NouveauDesign.actif) {
          return AvisLiveNuit(text, icone: NuitIcones.wifiOff);
        }
        return Semantics(
          liveRegion: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.wifi_off_outlined, color: colors.onErrorContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RealtimeFallbackNotice extends StatelessWidget {
  const _RealtimeFallbackNotice();

  static const _texte =
      'Connexion instable : le direct se met à jour toutes les 30 secondes.';

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return const AvisLiveNuit(_texte, icone: NuitIcones.wifiOff);
    }
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.sync_problem_outlined, color: colors.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _texte,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
