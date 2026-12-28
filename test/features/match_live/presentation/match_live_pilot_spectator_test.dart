import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_pilot.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_tab.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/nuit/gestes_nuit.dart';

/// Le pilote n'est plus simulé par un état local : le faux dépôt reproduit la
/// réponse du serveur (personne / ce téléphone / un autre téléphone).
void main() {
  setUp(ClubRules.reset);
  tearDown(ClubRules.reset);
  group('Live : pilote et spectateur', () {
    _liveTest('les commandes du coach suivent les réglages sur mobile',
        (tester) async {
      ClubRules.set({
        'live_restart': 0,
        'live_pause': 0,
        'live_formation_changes': 0,
        'live_add_players': 0,
        'live_remove_players': 0
      });
      await _pump(tester, state: 'running');
      // Remise à 0 coupée : plus de bouton « Plus » du tout.
      expect(find.text('Plus'), findsNothing);
      for (final mot in ['Pause', '4-2-1-3']) {
        final rond = find.ancestor(
          of: find.text(mot),
          matching: find.byType(RondNuit),
        );
        expect(tester.widget<RondNuit>(rond).onTap, isNull, reason: mot);
      }
      expect(repond(tester, bouton('Ajouter')), isFalse);
      expect(repond(tester, bouton('Retirer')), isFalse);
      expect(find.text('Fin'), findsOneWidget); // pas de blocage de la clôture
      expect(tester.takeException(), isNull);
    });

    _liveTest('un changement préparé fait venir « Valider » à l’écran',
        (tester) async {
      await _pump(tester, state: 'running', fiche: true);
      // Écran d'un petit téléphone, barres du navigateur comprises.
      tester.view.physicalSize = const Size(1125, 1500);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Remplaçant'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('Titulaire 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Titulaire 0'));
      await tester.pumpAndSettle();

      expect(find.text('Changement en attente'), findsOneWidget);
      expect(tester.getBottomLeft(find.text('Valider')).dy, lessThan(500));
    });

    _liveTest('« Remise à 0 » est rangée sous « Plus » et demande confirmation',
        (tester) async {
      await _pump(tester, state: 'running');
      expect(find.text('Remise à 0'), findsNothing);

      await tester.tap(find.text('Plus'));
      await tester.pumpAndSettle();
      expect(find.text('Remise à 0'), findsOneWidget);

      await tester.tap(find.text('Remise à 0'));
      await tester.pumpAndSettle();
      expect(find.text('Recommencer le match\u00A0?'), findsOneWidget);
      expect(find.text('Tout effacer'), findsOneWidget);
    });

    _liveTest('prénoms seuls et compteurs masqués ne changent pas le banc',
        (tester) async {
      ClubRules.set({
        'live_names_only': 1,
        'live_show_bench_counts': 0,
        'live_show_playing_time': 0,
        'live_next_out': 0
      });
      await _pump(tester, state: 'running');
      final live = tester.widget<JeuNuit>(find.byType(JeuNuit)).equipe.live!;
      expect(live.seuls, isTrue);
      expect(live.minutes, isEmpty);
      expect(live.couleurs, isEmpty);
      expect(live.passages, isEmpty);
      expect(find.text('Remplaçant'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    _liveTest('reprise de main coupée : spectateur sans bouton',
        (tester) async {
      ClubRules.set({'live_takeover': 0});
      await _pump(tester, state: 'running', otherPilot: true);
      expect(find.text('Prendre la main'), findsNothing);
      expect(
          find.text('Quelqu’un d’autre pilote déjà le Live'), findsOneWidget);
    });
    _liveTest('journal déplié : visible directement sous le terrain du pilote',
        (tester) async {
      ClubRules.set({'live_journal_expanded': 1});
      await _pump(tester, state: 'running');
      expect(find.text('Journal du match'), findsOneWidget);
      expect(find.text('Aucun événement pour le moment.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    _liveTest('un joueur voit directement le live, sans la barre', (
      tester,
    ) async {
      await _pump(tester, state: 'running', coach: false);

      expect(find.text('Spectateur'), findsNothing);
      expect(find.text('Piloter'), findsNothing);
      expect(find.text('Faits du match'), findsOneWidget);
      expect(find.text('Fin'), findsNothing);
    });

    _liveTest('un administrateur qui n’est pas coach reste spectateur', (
      tester,
    ) async {
      final container = await _pump(
        tester,
        state: 'running',
        coach: false,
        admin: true,
      );

      expect(find.text('Spectateur'), findsNothing);
      expect(find.text('Piloter'), findsNothing);
      expect(find.text('Faits du match'), findsOneWidget);
      expect(find.text('Fin'), findsNothing);
      expect(container.read(livePilotProvider('match-1')), LivePilot.nobody);
      expect(_lastRepository.claimCount, 0);
    });

    _liveTest('ouvrir le Live n’envoie rien : la place se prend sur appui', (
      tester,
    ) async {
      final container =
          await _pump(tester, state: 'not_started', tapPilot: false);
      LivePilot pilot() => container.read(livePilotProvider('match-1'));

      expect(_lastRepository.claimCount, 0);
      expect(pilot(), LivePilot.nobody);
      expect(find.text('Piloter le Live'), findsOneWidget);

      // Un retour au premier plan sans appui préalable n'envoie rien non plus.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _settle(tester);
      expect(_lastRepository.claimCount, 0);

      await tester.tap(find.text('Piloter le Live'));
      await _settle(tester);
      expect(_lastRepository.claimCount, 1);
      expect(pilot(), LivePilot.me);
      expect(find.text('Démarrer le match'), findsOneWidget);
    });

    testWidgets(
        'compte rendu validé : le joueur resté sur le Live arrive au résultat',
        (tester) async {
      Future<void> open({required bool canEdit}) async {
        final router = GoRouter(
          initialLocation: '/live',
          routes: [
            GoRoute(
              path: '/live',
              builder: (_, __) => const Scaffold(
                body: SingleChildScrollView(
                  child: MatchLiveTab(matchId: 'match-1'),
                ),
              ),
            ),
            GoRoute(
              path: '/matches/:id',
              builder: (_, state) =>
                  Text('résultat ${state.pathParameters['id']}'),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              matchLiveRepositoryProvider.overrideWithValue(
                _StubRepository(state: 'finished', otherPilot: false),
              ),
              isMatchCoachOrAdminProvider
                  .overrideWith((ref, _) async => canEdit),
              isMatchLiveCoachProvider.overrideWith((ref, _) async => canEdit),
              matchInfoProvider.overrideWith(
                (ref, _) async => const MatchInfo(
                  kickoffAt: null,
                  address: null,
                  lastEncounters: [],
                  isFinished: true,
                ),
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await _settle(tester);
      }

      await open(canEdit: false);
      expect(find.text('résultat match-1'), findsOneWidget);

      // Le coach garde le compte rendu, qu'il peut encore corriger.
      await open(canEdit: true);
      expect(find.text('résultat match-1'), findsNothing);
    });

    _liveTest('démarrer le match : le coach garde la place de pilote', (
      tester,
    ) async {
      final container = await _pump(tester, state: 'not_started');
      LivePilot pilot() => container.read(livePilotProvider('match-1'));
      expect(pilot(), LivePilot.me);

      await tester.tap(find.text('Démarrer le match'));
      await _settle(tester);
      await tester.tap(find.text('Démarrer'));
      await _settle(tester);

      expect(_lastRepository.state, 'running');
      expect(_lastRepository.releaseCount, 0);
      expect(pilot(), LivePilot.me);
      expect(find.text('Piloter le Live'), findsNothing);
      expect(find.text('Fin'), findsOneWidget);
    });

    _liveTest(
        'vue pilote remontée juste après le départ : la place n’est pas rendue',
        (tester) async {
      tester.view
        ..physicalSize = const Size(1170, 2532)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final repository =
          _StubRepository(state: 'not_started', otherPilot: false);
      _lastRepository = repository;
      final remount = ValueNotifier<int>(0);
      addTearDown(remount.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            matchLiveRepositoryProvider.overrideWithValue(repository),
            isMatchCoachOrAdminProvider.overrideWith((ref, _) async => true),
            isMatchLiveCoachProvider.overrideWith((ref, _) async => true),
            upcomingMatchFixtureProvider.overrideWith((ref, _) async => null),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ValueListenableBuilder<int>(
                  valueListenable: remount,
                  builder: (_, n, __) => KeyedSubtree(
                    key: ValueKey(n),
                    child: const MatchLiveTab(matchId: 'match-1'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MatchLiveTab)),
      );
      await _settle(tester);
      await tester.tap(find.text('Piloter le Live'));
      await _settle(tester);
      await tester.tap(find.text('Démarrer le match'));
      await _settle(tester);
      await tester.tap(find.text('Démarrer'));
      await _settle(tester);

      // Changement d'écran juste après le départ : la vue est remontée.
      remount.value = 1;
      await _settle(tester);
      // Plus long que le délai de grâce : rien ne doit être libéré.
      await tester.pump(const Duration(seconds: 5));

      expect(_lastRepository.releaseCount, 0);
      expect(container.read(livePilotProvider('match-1')), LivePilot.me);
      expect(find.text('Piloter le Live'), findsNothing);
      expect(find.text('Fin'), findsOneWidget);
    });

    _liveTest('le coach pilote après un appui, sans la barre', (
      tester,
    ) async {
      final container = await _pump(tester, state: 'running');
      LivePilot pilot() => container.read(livePilotProvider('match-1'));

      expect(find.text('Spectateur'), findsNothing);
      expect(find.text('Piloter'), findsNothing);
      expect(find.text('Fin'), findsOneWidget);
      expect(pilot(), LivePilot.me);
    });

    _liveTest('le coach reprend la place au retour au premier plan', (
      tester,
    ) async {
      final container = await _pump(tester, state: 'running');
      LivePilot pilot() => container.read(livePilotProvider('match-1'));
      expect(pilot(), LivePilot.me);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await _settle(tester);
      expect(pilot(), LivePilot.nobody);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _settle(tester);
      expect(pilot(), LivePilot.me);
      expect(find.text('Fin'), findsOneWidget);
    });

    _liveTest('un autre téléphone bloque le pilotage puis peut céder la main', (
      tester,
    ) async {
      final container = await _pump(
        tester,
        state: 'running',
        otherPilot: true,
      );

      expect(
        find.text('Quelqu’un d’autre pilote déjà le Live'),
        findsOneWidget,
      );
      expect(container.read(livePilotProvider('match-1')), LivePilot.other);
      expect(find.text('Fin'), findsNothing);

      await tester.tap(find.text('Prendre la main'));
      await _settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(PfDialogue),
          matching: find.text('Prendre la main'),
        ),
      );
      await _settle(tester);

      expect(container.read(livePilotProvider('match-1')), LivePilot.me);
      expect(find.text('Fin'), findsOneWidget);
    });

    _liveTest(
        'prise de main ratée : la main reste à l’autre, aucune erreur non gérée',
        (tester) async {
      final container = await _pump(
        tester,
        state: 'running',
        otherPilot: true,
        failTakeOver: true,
      );
      await tester.tap(find.text('Prendre la main'));
      await _settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(PfDialogue),
          matching: find.text('Prendre la main'),
        ),
      );
      await _settle(tester);

      expect(container.read(livePilotProvider('match-1')), LivePilot.other);
      expect(tester.takeException(), isNull);
    });

    _liveTest(
      'avant le coup d’envoi : spectateur voit la composition, coach prépare',
      (tester) async {
        await _pump(tester, state: 'not_started', coach: false);
        // La composition reste visible avant le coup d'envoi, sans bandeau
        // explicatif redondant ni commande réservée au coach.
        expect(find.byType(JeuNuit), findsOneWidget);
        expect(find.text('Le match n’a pas encore démarré'), findsNothing);
        expect(find.text('Démarrer le match'), findsNothing);

        await _pump(tester, state: 'not_started');
        expect(find.text('Démarrer le match'), findsOneWidget);
      },
    );

    _liveTest(
      'un admin qui ne peut pas piloter apprend comment lancer le direct',
      (tester) async {
        const hint = 'Tu ne peux pas lancer le Live';

        await _pump(tester, state: 'not_started', coach: false, admin: true);
        expect(find.text(hint), findsOneWidget);
        expect(find.textContaining('outils du coach'), findsOneWidget);

        // Un joueur n'a rien à régler : pas de message.
        await _pump(tester, state: 'not_started', coach: false);
        expect(find.text(hint), findsNothing);

        // Le coach pilote : pas de message non plus.
        await _pump(tester, state: 'not_started');
        expect(find.text(hint), findsNothing);

        // Une fois le direct lancé par quelqu'un d'autre, plus de message.
        await _pump(tester, state: 'running', coach: false, admin: true);
        expect(find.text(hint), findsNothing);
      },
    );
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

late _StubRepository _lastRepository;

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required String state,
  bool coach = true,
  bool admin = false,
  bool otherPilot = false,
  bool tapPilot = true,
  bool failTakeOver = false,
  bool fiche = false,
}) async {
  tester.view
    ..physicalSize = const Size(1170, 2532)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final repository = _StubRepository(
    state: state,
    otherPilot: otherPilot,
  )..failTakeOver = failTakeOver;
  _lastRepository = repository;
  await tester.pumpWidget(
    ProviderScope(
      // Une nouvelle clé force un ProviderScope neuf quand un test enchaîne
      // deux profils.
      key: UniqueKey(),
      overrides: [
        matchLiveRepositoryProvider.overrideWithValue(repository),
        isMatchCoachOrAdminProvider.overrideWith(
          (ref, matchId) async => coach || admin,
        ),
        isMatchLiveCoachProvider.overrideWith((ref, matchId) async => coach),
        upcomingMatchFixtureProvider.overrideWith(
          (ref, matchId) async => null,
        ),
      ],
      child: MaterialApp(
        // La fiche du match garde ses boutons en bas de l'écran.
        home: fiche
            ? const FicheNuit(enfants: [MatchLiveTab(matchId: 'match-1')])
            : const Scaffold(
                body: SingleChildScrollView(
                  child: MatchLiveTab(matchId: 'match-1'),
                ),
              ),
      ),
    ),
  );
  if (fiche) await _settle(tester);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MatchLiveTab)),
  );
  await _settle(tester);
  // La place de pilote ne se prend plus toute seule : le coach appuie sur
  // « Piloter le Live ».
  final pilotButton = find.text('Piloter le Live');
  if (tapPilot && pilotButton.evaluate().isNotEmpty) {
    await tester.tap(pilotButton);
    await _settle(tester);
  }
  return container;
}

MatchLiveStateBundle _bundle(
  String state, {
  bool pilotActive = false,
  bool pilotIsMe = false,
}) {
  return MatchLiveStateBundle.fromRpc({
    'match_id': 'match-1',
    'session_exists': true,
    'state': state,
    'planned_duration_minutes': 90,
    'half': 1,
    'elapsed_seconds': 600,
    'score_as_grinta': 0,
    'score_adverse': 0,
    'exported': false,
    'lineup_revision': 3,
    'pilot_active': pilotActive,
    'pilot_is_me': pilotIsMe,
    'events': const [],
    'substitute_counts': const <String, int>{'bench-0': 1},
    'lineup': {
      'match_id': 'match-1',
      'formation_code': '4-2-1-3',
      'status': 'published',
      'version': 1,
      'has_unpublished_changes': false,
      'squad_size_exception_approved': false,
      'entries': [
        for (var index = 0; index < 2; index += 1)
          {
            'participant_id': 'field-$index',
            'season_player_id': 'sp-field-$index',
            'display_name': 'Titulaire $index',
            'is_goalkeeper': index == 0,
            'zone': 'field',
            'x': .5,
            'y': index == 0 ? .9 : .5,
            'sort_order': index,
            'availability_status': 'available',
            'convocation_status': 'convoked',
            'selection_status': 'starter',
          },
        {
          'participant_id': 'bench-0',
          'season_player_id': 'sp-bench-0',
          'display_name': 'Remplaçant',
          'is_goalkeeper': false,
          'zone': 'bench',
          'sort_order': 0,
          'availability_status': 'available',
          'convocation_status': 'convoked',
          'selection_status': 'substitute',
        },
      ],
    },
  });
}

class _StubRepository implements MatchLiveRepository {
  _StubRepository({required this.state, required bool otherPilot})
      : _pilotActive = otherPilot,
        _pilotIsMe = false;

  String state;
  int releaseCount = 0;
  bool _pilotActive;
  bool _pilotIsMe;
  int claimCount = 0;
  bool failTakeOver = false;

  MatchLiveStateBundle get _current => _bundle(
        state,
        pilotActive: _pilotActive,
        pilotIsMe: _pilotIsMe,
      );

  @override
  Future<MatchLiveStateBundle> fetchLiveState(String matchId) async => _current;

  @override
  Future<MatchLiveStateBundle> claimPilot({
    required String matchId,
    int? plannedDurationMinutes,
  }) async {
    claimCount += 1;
    if (!_pilotActive) {
      _pilotActive = true;
      _pilotIsMe = true;
    }
    return _current;
  }

  @override
  Future<MatchLiveStateBundle> takeOverPilot({required String matchId}) async {
    if (failTakeOver) throw Exception('réseau coupé');
    _pilotActive = true;
    _pilotIsMe = true;
    return _current;
  }

  @override
  Future<MatchLiveStateBundle> heartbeatPilot({required String matchId}) async {
    return _current;
  }

  @override
  Future<MatchLiveStateBundle> confirmStart({
    required String matchId,
    String? reason,
  }) async {
    state = 'running';
    return _current;
  }

  @override
  Future<MatchLiveStateBundle> releasePilot({required String matchId}) async {
    releaseCount += 1;
    if (_pilotIsMe) {
      _pilotActive = false;
      _pilotIsMe = false;
    }
    return _current;
  }

  @override
  Stream<void> watchChanges(String matchId) => const Stream<void>.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #fetchAddPlayerOptions) {
      return Future<MatchLiveAddPlayerOptions>.value(
        MatchLiveAddPlayerOptions.fromRpc(const <String, dynamic>{}),
      );
    }
    return Future<MatchLiveStateBundle>.value(_current);
  }
}

/// Comme `testWidgets`, mais laisse passer le délai de grâce de la libération
/// du pilote une fois l'écran démonté, pour qu'aucun minuteur ne reste en
/// attente à la fin du test.
void _liveTest(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(description, (tester) async {
    await vraiePolice(tester);
    await body(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
