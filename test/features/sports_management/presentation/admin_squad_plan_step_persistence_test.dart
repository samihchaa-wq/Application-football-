import 'dart:async';

import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/sync/shared_data_sync.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:petit_filet/features/sports_management/data/internal_match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/player_identity_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/availability_reminder_models.dart';
import 'package:petit_filet/features/sports_management/domain/internal_match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/player_position_history.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:petit_filet/features/sports_management/presentation/admin_squad_plan_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

const _matchId = 'match-step-persistence';

void main() {
  // Régression : à T-15 les pronostics ferment, donc showPredictionStep passe
  // de vrai à faux tout seul. Cette bascule était prise pour une demande de
  // navigation et renvoyait l'admin sur l'onglet d'arrivée (Info), en plein
  // Tableau Blanc, au premier rafraîchissement suivant.
  testWidgets(
    'la fermeture des pronostics ne renvoie pas sur l’onglet d’arrivée',
    (tester) async {
      await _pump(tester, showPredictionStep: true);
      expect(find.text('Prono'), findsOneWidget);

      await tester.tap(find.text('Effectif'));
      await _settle(tester);
      expect(find.textContaining('Convoqués ('), findsOneWidget);

      // Même page, même section demandée : seules les pronostics viennent de
      // fermer.
      await _pump(tester, showPredictionStep: false);
      expect(find.text('Prono'), findsNothing);
      expect(
        find.textContaining('Convoqués ('),
        findsOneWidget,
        reason: 'l’onglet choisi à la main doit survivre à la fermeture des '
            'pronostics',
      );
    },
  );

  testWidgets('l’onglet Prono affiché cède la place quand il disparaît', (
    tester,
  ) async {
    await _pump(tester, showPredictionStep: true);
    await tester.tap(find.text('Prono'));
    await _settle(tester);
    expect(find.byType(InlineMatchPredictionCard), findsOneWidget);

    // Là, en revanche, l'onglet consulté n'existe plus : la page doit revenir
    // d'elle-même sur la section demandée à l'ouverture.
    await _pump(tester, showPredictionStep: false);
    expect(find.text('Prono'), findsNothing);
    expect(find.byType(InlineMatchPredictionCard), findsNothing);
  });

  // Un joueur répond « Absent » pendant que le coach prépare l'effectif :
  // l'écran ouvert doit relire les réponses, sans qu'il faille le rouvrir.
  testWidgets('un signal sportif recharge l’effectif ouvert', (tester) async {
    final signals = StreamController<SharedDataChangeSignal?>.broadcast();
    addTearDown(signals.close);
    final repository = _FakeSportWaitlistRepository(_convocations());
    SharedDataChangeSignal signal(int sports) => SharedDataChangeSignal(
          revision: sports,
          profileRevision: 1,
          sportsRevision: sports,
          updatedAt: DateTime.utc(2026, 11, 24),
        );

    await _pump(
      tester,
      showPredictionStep: false,
      repository: repository,
      signals: signals.stream,
    );
    signals.add(signal(1));
    await _settle(tester);
    final loadsBefore = repository.convocationLoads;

    signals.add(signal(2));
    await _settle(tester);
    expect(repository.convocationLoads, loadsBefore + 1);

    // Même révision : rien ne change, aucun rechargement inutile.
    signals.add(signal(2));
    await _settle(tester);
    expect(repository.convocationLoads, loadsBefore + 1);
  });

  group('pendant que l’admin compose', () {
    late StreamController<SharedDataChangeSignal?> signals;
    late _FakeSportWaitlistRepository squad;
    late _FakeMatchCompositionRepository compositions;
    var revision = 1;

    SharedDataChangeSignal signal() => SharedDataChangeSignal(
          revision: revision,
          profileRevision: 1,
          sportsRevision: revision++,
          updatedAt: DateTime.utc(2026, 11, 24),
        );

    Future<void> compose(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(900, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      signals = StreamController<SharedDataChangeSignal?>.broadcast();
      addTearDown(signals.close);
      squad = _FakeSportWaitlistRepository(_convocations());
      compositions = _FakeMatchCompositionRepository();
      await _pump(
        tester,
        showPredictionStep: false,
        repository: squad,
        compositions: compositions,
        signals: signals.stream,
      );
      signals.add(signal());
      await tester.tap(find.text('Compo'));
      await _settle(tester);
      await tester.tap(find.text('Simuler une composition'));
      await _settle(tester);
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
      await _settle(tester);
      final confirm = find.widgetWithText(FilledButton, 'Valider');
      if (confirm.evaluate().isNotEmpty) await tester.tap(confirm);
      await _settle(tester);
    }

    testWidgets('un désistement libère la place, sans perdre le reste', (
      tester,
    ) async {
      await compose(tester);
      expect(find.text('Bruno'), findsOneWidget);

      squad.convocations = _convocations(absent: {'p2'}, newcomer: true);
      signals.add(signal());
      await _settle(tester);
      expect(find.text('Bruno'), findsNothing);
      expect(find.text('Clara'), findsOneWidget);
      expect(find.text('Remplaçants (1)'), findsOneWidget);
      expect(
        find.text('Plus dans l’effectif\u00A0: Bruno. '
            'Sur le banc\u00A0: David.'),
        findsOneWidget,
      );

      await save(tester);
      expect(compositions.saves.single, {
        'p1': MatchCompositionZone.field,
        'p2': MatchCompositionZone.notSelected,
        'p3': MatchCompositionZone.field,
        'p4': MatchCompositionZone.bench,
      });
      expect(find.text('Composition enregistrée.'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await _settle(tester);
      expect(find.text('Composition enregistrée.'), findsOneWidget);
    });

    testWidgets('un refus du serveur remet l’effectif à jour', (tester) async {
      await compose(tester);
      squad.convocations = _convocations(absent: {'p2'});
      compositions.refusal = const PostgrestException(
        message:
            'Composition zones conflict with presence or convocation decisions',
        code: '22023',
      );
      await save(tester);
      expect(find.textContaining('L’effectif a changé'), findsOneWidget);
      expect(find.text('Bruno'), findsNothing);

      await tester.pump(const Duration(seconds: 5));
      await _settle(tester);
      await save(tester);
      expect(
        compositions.saves.last['p2'],
        MatchCompositionZone.notSelected,
      );
    });

    testWidgets('un signal reçu pendant un enregistrement n’est pas perdu', (
      tester,
    ) async {
      await compose(tester);
      final gate = compositions.gate = Completer<void>();
      await save(tester);
      final loadsBefore = squad.convocationLoads;
      signals.add(signal());
      await _settle(tester);
      expect(squad.convocationLoads, loadsBefore);

      gate.complete();
      await _settle(tester);
      expect(squad.convocationLoads, loadsBefore + 1);
    });

    for (final keepMine in [true, false]) {
      testWidgets(
          'deux admins composent : '
          '${keepMine ? 'la mienne remplace' : 'je reprends la sienne'}', (
        tester,
      ) async {
        await compose(tester);
        compositions
          ..refusal = const PostgrestException(
            message: 'Un autre administrateur a modifié cette composition. '
                'Recharge l’écran avant d’enregistrer.',
            code: 'PT409',
          )
          ..stored = _composition(version: 4, onBench: {'p1', 'p2', 'p3'});
        await save(tester);
        expect(find.text('Une autre composition existe'), findsOneWidget);

        await tester.tap(
          find.text(keepMine ? 'Enregistrer la mienne' : 'Voir la sienne'),
        );
        await _settle(tester);
        if (keepMine) {
          expect(compositions.versions, [0, 4]);
          expect(find.text('Composition enregistrée.'), findsOneWidget);
        } else {
          expect(compositions.versions, [0]);
          // La sienne s'affiche, publiée, et l'écran n'est plus bloqué.
          final edit = find.text('Modifier la composition');
          await tester.tap(edit);
          await _settle(tester);
          expect(find.text('Remplaçants (3)'), findsOneWidget);

          // Un joueur répond : l'éditeur tout juste rouvert reste ouvert.
          signals.add(signal());
          await _settle(tester);
          expect(edit, findsNothing);
        }
      });
    }
  });

  // L'effectif s'enregistre 0,7 s après le geste : revenir en arrière avant
  // perdait la décision, sans le dire.
  group('une décision d’effectif prise juste avant de quitter la page', () {
    late _FakeSportWaitlistRepository squad;

    Future<void> open(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(900, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      squad = _FakeSportWaitlistRepository(_convocations());
      await _pump(
        tester,
        showPredictionStep: false,
        repository: squad,
        initialStep: 'effectif',
        pushed: true,
      );
    }

    Future<void> bench(WidgetTester tester, String name) async {
      await tester.tap(find.text(name));
      await tester.pump();
      await tester.tap(find.textContaining('Liste d’attente ('));
      await tester.pump();
    }

    testWidgets('part quand même', (tester) async {
      await open(tester);
      await bench(tester, 'Bruno');
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(find.text('Ouvrir le match'), findsOneWidget);
      expect(squad.published.single['sp2'], ConvocationStatus.notConvoked);
    });

    testWidgets('attend la fin de l’enregistrement précédent', (tester) async {
      await open(tester);
      final gate = squad.gate = Completer<void>();
      await bench(tester, 'Bruno');
      await _settle(tester);
      expect(squad.published, hasLength(1));

      await bench(tester, 'Clara');
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(find.text('Ouvrir le match'), findsOneWidget);
      expect(squad.published, hasLength(1));

      gate.complete();
      await _settle(tester);
      expect(squad.published, hasLength(2));
      expect(squad.published.last['sp2'], ConvocationStatus.notConvoked);
      expect(squad.published.last['sp3'], ConvocationStatus.notConvoked);
    });

    testWidgets('dit si elle n’a pas pu être enregistrée', (tester) async {
      await open(tester);
      squad.refusal = const PostgrestException(message: 'x', code: '55000');
      await bench(tester, 'Bruno');
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(
        find.textContaining('L’effectif n’a pas été enregistré'),
        findsOneWidget,
      );
    });
  });

  // « 16 » tapé sans se presser enregistrait d'abord « 1 » : tout l'effectif
  // partait en liste d'attente, notifications comprises.
  for (final nuit in [false, true]) {
    group('la limite tapée au clavier (${nuit ? 'nouveau' : 'ancien'} design)',
        () {
      late StreamController<SharedDataChangeSignal?> signals;
      late _FakeSportWaitlistRepository squad;
      final field = nuit
          ? find.byKey(const ValueKey('effectif-limite'))
          : find.widgetWithText(TextField, 'Convoqués');

      SharedDataChangeSignal signal(int sports) => SharedDataChangeSignal(
            revision: sports,
            profileRevision: 1,
            sportsRevision: sports,
            updatedAt: DateTime.utc(2026, 11, 24),
          );

      Future<void> open(WidgetTester tester) async {
        NouveauDesign.regle(actif: nuit);
        addTearDown(() => NouveauDesign.regle(actif: false));
        tester.view
          ..physicalSize = const Size(900, 2400)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        signals = StreamController<SharedDataChangeSignal?>.broadcast();
        addTearDown(signals.close);
        squad = _FakeSportWaitlistRepository(_convocations());
        await _pump(
          tester,
          showPredictionStep: false,
          repository: squad,
          signals: signals.stream,
          initialStep: 'effectif',
          pushed: true,
        );
        signals.add(signal(1));
        await _settle(tester);
      }

      testWidgets('attend la fin de la saisie', (tester) async {
        await open(tester);
        await tester.enterText(field, '1');
        await tester.pump(const Duration(milliseconds: 1500));
        expect(squad.limits, isEmpty);
        await tester.enterText(field, '16');
        FocusManager.instance.primaryFocus?.unfocus();
        await _settle(tester);
        expect(squad.limits, [16]);
      });

      testWidgets('part seule si le champ reste ouvert', (tester) async {
        await open(tester);
        await tester.enterText(field, '16');
        await tester.pump(const Duration(seconds: 4));
        await _settle(tester);
        expect(squad.limits, [16]);
      });

      testWidgets('part quand on quitte la page', (tester) async {
        await open(tester);
        await tester.enterText(field, '16');
        await tester.binding.handlePopRoute();
        await _settle(tester);
        expect(squad.limits, [16]);
      });

      testWidgets('n’est pas effacée par une relecture', (tester) async {
        await open(tester);
        final gate = squad.loadGate = Completer<void>();
        signals.add(signal(2));
        await tester.pump();
        // L'ancien design ferme le champ pendant la relecture.
        tester.widget<TextField>(field).controller!.text = '1';
        tester.widget<TextField>(field).onChanged!('1');
        gate.complete();
        await tester.pump();
        await tester.pump();
        expect(tester.widget<TextField>(field).controller!.text, '1');
      });
    });
  }

  // Match entre nous : la saisie des équipes vit dans l'onglet Compo, et la
  // page affiche une barre de chargement à chaque relecture de l'effectif.
  group('équipes entre nous en cours de saisie', () {
    late StreamController<SharedDataChangeSignal?> signals;

    Future<void> rename(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      signals = StreamController<SharedDataChangeSignal?>.broadcast();
      addTearDown(signals.close);
      await _pump(
        tester,
        showPredictionStep: false,
        repository: _FakeSportWaitlistRepository(
          _convocations(),
          delay: const Duration(milliseconds: 250),
        ),
        signals: signals.stream,
        overrides: [
          matchInfoProvider(_matchId).overrideWith(
            (ref) async => MatchInfo(
              kickoffAt: DateTime.now().add(const Duration(days: 2)),
              address: null,
              lastEncounters: const [],
              matchType: 'entre_nous',
            ),
          ),
          internalMatchCompositionProvider(_matchId).overrideWith(
            (ref) async => const InternalMatchComposition(
              matchId: _matchId,
              team1Name: 'Rouges',
              team2Name: 'Bleus',
              entries: [
                InternalCompositionEntry(
                  participantId: 'p1',
                  displayName: 'Alex',
                  isGuest: false,
                  isGoalkeeper: true,
                ),
              ],
            ),
          ),
          playerPositionArchiveProvider.overrideWith((ref) async => const {}),
        ],
      );
      await tester.tap(find.text('Compo'));
      await _settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Rouges'), 'Verts');
      await _settle(tester);
    }

    testWidgets('un tour par l’effectif ne l’efface pas', (tester) async {
      await rename(tester);
      await tester.tap(find.text('Effectif'));
      await tester.pump();
      expect(find.byType(PfLinearProgressIndicator), findsOneWidget);
      await _settle(tester);
      expect(find.text('Verts'), findsNothing);
      expect(find.textContaining('Convoqués ('), findsOneWidget);

      await tester.tap(find.text('Compo'));
      await _settle(tester);
      expect(find.text('Verts'), findsOneWidget);
    });

    testWidgets('un joueur qui répond ne l’efface pas', (tester) async {
      await rename(tester);
      for (var sports = 1; sports <= 2; sports += 1) {
        signals.add(
          SharedDataChangeSignal(
            revision: sports,
            profileRevision: 1,
            sportsRevision: sports,
            updatedAt: DateTime.utc(2026, 11, 24),
          ),
        );
        await tester.pump();
        await tester.pump();
        if (sports == 2) {
          expect(find.byType(PfLinearProgressIndicator), findsOneWidget);
        }
        await _settle(tester);
      }
      expect(find.text('Verts'), findsOneWidget);
    });

    testWidgets('quitter la page demande confirmation', (tester) async {
      await rename(tester);
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(find.text('Quitter sans enregistrer\u00A0?'), findsOneWidget);
      await tester.tap(find.text('Continuer la saisie'));
      await _settle(tester);
      expect(find.text('Verts'), findsOneWidget);
    });
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required bool showPredictionStep,
  _FakeSportWaitlistRepository? repository,
  _FakeMatchCompositionRepository? compositions,
  Stream<SharedDataChangeSignal?>? signals,
  List<Override> overrides = const [],
  String initialStep = 'info',
  bool pushed = false,
}) async {
  final page = AdminSquadPlanPage(
    initialMatchId: _matchId,
    initialStep: initialStep,
    showPredictionStep: showPredictionStep,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sportWaitlistRepositoryProvider.overrideWithValue(
          repository ?? _FakeSportWaitlistRepository(_convocations()),
        ),
        if (signals != null)
          sharedDataSignalProvider.overrideWith((ref) => signals),
        matchCompositionRepositoryProvider.overrideWithValue(
          compositions ?? _FakeMatchCompositionRepository(),
        ),
        upcomingMatchFixtureProvider(_matchId).overrideWith(
          (ref) async => const UpcomingMatchFixtureData(
            status: 'a_venir',
            location: 'domicile',
            opponentName: 'Olympique Test',
          ),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light,
        // [pushed] : ouvert par-dessus une autre page, comme dans l'appli.
        home: pushed
            ? Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(builder: (_) => page),
                    ),
                    child: const Text('Ouvrir le match'),
                  ),
                ),
              )
            : page,
      ),
    ),
  );
  await _settle(tester);
  if (!pushed) return;
  await tester.tap(find.text('Ouvrir le match'));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var index = 0; index < 12; index += 1) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

MatchComposition _composition({
  required int version,
  Set<String> onBench = const {},
}) {
  final blank = MatchComposition.initial(
    convocations: _convocations(),
    goalkeeperSeasonPlayerIds: {'sp1'},
  );
  return blank.copyWith(
    version: version,
    entries: [
      for (final entry in blank.entries)
        entry.moveTo(
          onBench.contains(entry.participantId)
              ? MatchCompositionZone.bench
              : MatchCompositionZone.notSelected,
        ),
    ],
  );
}

MatchConvocations _convocations({
  Set<String> absent = const {},
  bool newcomer = false,
}) {
  final players = [
    _player(id: 'p1', seasonPlayerId: 'sp1', name: 'Alex', isGoalkeeper: true),
    _player(
      id: 'p2',
      seasonPlayerId: 'sp2',
      name: 'Bruno',
      absent: absent.contains('p2'),
    ),
    _player(id: 'p3', seasonPlayerId: 'sp3', name: 'Clara'),
    if (newcomer) _player(id: 'p4', seasonPlayerId: 'sp4', name: 'David'),
  ];

  return MatchConvocations(
    matchId: _matchId,
    opponentName: 'Olympique Test',
    kickoffAt: DateTime.now().add(const Duration(days: 2)),
    seasonId: 'season-step',
    squadSizeLimit: 14,
    publishedSquadSizeLimit: 14,
    convocationState: 'published',
    convocationVersion: 2,
    hasUnpublishedChanges: false,
    lateWithdrawalCutoffAt: null,
    availableCount: players.length,
    convokedCount: players.length,
    notConvokedCount: 0,
    players: players,
  );
}

ConvocationPlayer _player({
  required String id,
  required String seasonPlayerId,
  required String name,
  bool isGoalkeeper = false,
  bool absent = false,
}) {
  final status =
      absent ? ConvocationStatus.notApplicable : ConvocationStatus.convoked;
  return ConvocationPlayer(
    participantId: id,
    seasonPlayerId: seasonPlayerId,
    firstName: name,
    lastName: 'Grinta',
    availabilityStatus: absent ? 'absent' : 'available',
    convocationStatus: status,
    publishedConvocationStatus: status,
    manualOverride: true,
    waitlistPosition: null,
    recommendedNotConvoked: false,
    turnShouldConsume: false,
    turnState: WaitlistTurnState.waived,
    promotedAfterWithdrawalAt: null,
    isGoalkeeper: isGoalkeeper,
  );
}

class _FakeSportWaitlistRepository implements SportWaitlistRepository {
  _FakeSportWaitlistRepository(this.convocations, {this.delay});

  MatchConvocations convocations;
  final Duration? delay;

  @override
  Future<List<AdminSportMatch>> fetchUpcomingMatches() async => [
        AdminSportMatch(
          id: _matchId,
          opponentName: 'Olympique Test',
          kickoffAt: convocations.kickoffAt,
        ),
      ];

  int convocationLoads = 0;

  @override
  Future<MatchConvocations> fetchMatchConvocations(String matchId) async {
    convocationLoads += 1;
    if (delay case final delay?) await Future<void>.delayed(delay);
    await loadGate?.future;
    return convocations;
  }

  /// Décisions reçues, dans l'ordre des écritures.
  final published = <Map<String, ConvocationStatus>>[];

  /// Limites reçues, dans l'ordre des écritures.
  final limits = <int>[];
  Completer<void>? gate;

  /// Retient la relecture de l'effectif.
  Completer<void>? loadGate;

  /// Refus de la prochaine écriture.
  Object? refusal;

  @override
  Future<MatchConvocations> publishEffectif({
    required String matchId,
    required int squadSizeLimit,
    required Map<String, ConvocationStatus> decisions,
    Set<String> changedPlayerIds = const {},
    String? reason,
  }) async {
    published.add(decisions);
    limits.add(squadSizeLimit);
    await gate?.future;
    if (refusal case final error?) {
      refusal = null;
      throw error;
    }
    return convocations;
  }

  @override
  Future<AvailabilityReminderSummary> fetchReminderSummary(
    String matchId,
  ) async {
    return const AvailabilityReminderSummary(
      matchId: _matchId,
      availabilityState: 'open',
      noResponseCount: 0,
      openSentCount: 1,
      j3SentCount: 0,
      j1SentCount: 0,
      canRemind: true,
      players: [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMatchCompositionRepository implements MatchCompositionRepository {
  MatchComposition? stored;
  final saves = <Map<String, MatchCompositionZone>>[];
  final versions = <int>[];

  /// Refus du prochain enregistrement.
  Object? refusal;
  Completer<void>? gate;

  @override
  Future<MatchComposition?> fetchAdminComposition(String matchId) async =>
      stored;

  @override
  Future<MatchComposition> saveComposition({
    required MatchComposition composition,
    required bool allowSquadSizeException,
    String? reason,
  }) async {
    versions.add(composition.version);
    saves.add({
      for (final entry in composition.entries) entry.participantId: entry.zone,
    });
    await gate?.future;
    if (refusal case final error?) {
      refusal = null;
      throw error;
    }
    return stored = composition.copyWith(version: composition.version + 1);
  }

  @override
  Future<MatchComposition> publishComposition({
    required String matchId,
    required bool allowSquadSizeException,
    String? reason,
  }) async =>
      stored!;

  @override
  Future<Set<String>> fetchGoalkeeperSeasonPlayerIds(
    List<String> seasonPlayerIds,
  ) async =>
      {'sp1'};

  @override
  Future<Map<String, String>> fetchCanonicalPlayerIds(
    List<String> seasonPlayerIds,
  ) async =>
      const {};

  @override
  Future<List<PlayedPosition>> fetchPlayerPositionHistory(
    DateTime since,
  ) async =>
      const [];

  @override
  Future<FinishedBenchHistory> fetchFinishedBenchHistory(
    String matchId,
  ) async =>
      FinishedBenchHistory.empty;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
