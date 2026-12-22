import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/sports_management/data/internal_match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/player_identity_repository.dart';
import 'package:petit_filet/features/sports_management/domain/internal_match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/internal_team_composition_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _matchId = 'internal-composition-reset';

void main() {
  testWidgets(
    'un joueur affecté peut revenir dans Non affectés via le module',
    (tester) async {
      final repository = _FakeInternalMatchCompositionRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            internalMatchCompositionRepositoryProvider.overrideWithValue(
              repository,
            ),
            playerPositionArchiveProvider.overrideWith((ref) async => const {}),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: InternalTeamCompositionView(
                  matchId: _matchId,
                  editable: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Alex'));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('internal-unassigned-pool')),
      );
      await tester.pump();

      expect(find.text('Non affectés (2)'), findsOneWidget);

      final saveButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Enregistrer la composition'),
      );
      expect(saveButton.onPressed, isNotNull);
      expect(repository.saveCalls, 0);
    },
  );

  testWidgets(
      'petit téléphone, texte au maximum : un prénom reste dans sa case',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          internalMatchCompositionRepositoryProvider.overrideWithValue(
            _FakeInternalMatchCompositionRepository(),
          ),
          playerPositionArchiveProvider.overrideWith((ref) async => const {}),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: InternalTeamCompositionView(
                matchId: _matchId,
                editable: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Un débordement ferait échouer le test ; le prénom reste à l'écran.
    expect(tester.getRect(find.text('Charlie')).right, lessThan(320));
  });

  testWidgets(
    'Réinitialiser remet les deux équipes dans Non affectés et sauvegarde',
    (tester) async {
      final repository = _FakeInternalMatchCompositionRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            internalMatchCompositionRepositoryProvider.overrideWithValue(
              repository,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: InternalTeamCompositionView(
                  matchId: _matchId,
                  editable: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Réinitialiser'), findsOneWidget);
      expect(find.text('Non affectés (1)'), findsOneWidget);

      final resetButton = find.widgetWithText(OutlinedButton, 'Réinitialiser');
      await tester.ensureVisible(resetButton);
      await tester.tap(resetButton);
      await tester.pumpAndSettle();

      expect(
          find.text('Réinitialiser les compositions\u00A0?'), findsOneWidget);
      expect(
        find.textContaining(
          'Les noms d’équipe et les maillots seront conservés',
        ),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Réinitialiser'));
      await tester.pumpAndSettle();

      expect(repository.resetCalls, 1);
      expect(repository.saveCalls, 0);
      expect(repository.savedEntries, hasLength(3));
      expect(
        repository.savedEntries.every((entry) => entry.teamNo == null),
        isTrue,
      );
      expect(repository.savedTeam1Name, 'Orange mécanique');
      expect(repository.savedTeam2Name, 'Bleu nuit');
      expect(repository.savedTeam1JerseyId, 'orange');
      expect(repository.savedTeam2JerseyId, 'blue');
      expect(find.text('Non affectés (3)'), findsOneWidget);
      expect(find.text('Compositions remises à zéro.'), findsOneWidget);
    },
  );

  testWidgets(
    'un échec de remise à zéro affiche un message simple, pas l’erreur brute',
    (tester) async {
      final repository = _FakeInternalMatchCompositionRepository()
        ..resetFailure = const PostgrestException(
          message: 'permission denied for table match_internal_compositions',
          code: '42501',
        );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            internalMatchCompositionRepositoryProvider.overrideWithValue(
              repository,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: InternalTeamCompositionView(
                  matchId: _matchId,
                  editable: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final resetButton = find.widgetWithText(OutlinedButton, 'Réinitialiser');
      await tester.ensureVisible(resetButton);
      await tester.tap(resetButton);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Réinitialiser'));
      await tester.pumpAndSettle();

      expect(repository.resetCalls, 1);
      expect(
        find.text('Tu n’as pas les droits pour cette action.'),
        findsOneWidget,
      );
      expect(find.textContaining('PostgrestException'), findsNothing);
      expect(find.textContaining('Erreur :'), findsNothing);
    },
  );

  testWidgets(
    'un joueur voit seulement le terrain et jamais le papier',
    (tester) async {
      final repository = _FakeInternalMatchCompositionRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            internalMatchCompositionRepositoryProvider.overrideWithValue(
              repository,
            ),
            playerPositionArchiveProvider.overrideWith((ref) async => const {}),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: InternalTeamCompositionView(
                  matchId: _matchId,
                  editable: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sur papier'), findsNothing);
      expect(find.text('Sur terrain'), findsNothing);
      expect(
        find.text('Les compositions ne sont pas encore en ligne.'),
        findsOneWidget,
      );
      expect(find.text('Non affectés (1)'), findsNothing);
    },
  );

  testWidgets(
    'mises en ligne, les équipes restent visibles après un désistement',
    (tester) async {
      InternalCompositionEntry placed(
        String id,
        String name,
        int team,
        String slot,
      ) =>
          InternalCompositionEntry(
            participantId: id,
            displayName: name,
            isGuest: false,
            isGoalkeeper: slot == 'GB',
            teamNo: team,
            zone: 'field',
            x: .5,
            y: .5,
            slotLabel: slot,
          );
      // Enregistrées à trois contre deux ; Diego s'est désisté et Lucas a
      // répondu « présent » après coup.
      final repository = _FakeInternalMatchCompositionRepository()
        ..current = InternalMatchComposition(
          matchId: _matchId,
          team1Name: 'Rouges',
          team2Name: 'Bleus',
          team1FormationCode: '1-1',
          team2FormationCode: '1',
          online: true,
          entries: [
            placed('p1', 'Alex', 1, 'GB'),
            placed('p2', 'Bruno', 1, 'BU'),
            placed('p3', 'Charlie', 2, 'GB'),
            const InternalCompositionEntry(
              participantId: 'p5',
              displayName: 'Lucas',
              isGuest: false,
              isGoalkeeper: false,
            ),
          ],
        );
      await _pumpView(tester, repository, editable: false);

      expect(
        find.text('Les compositions ne sont pas encore en ligne.'),
        findsNothing,
      );
      expect(find.text('Dispositif 1-1'), findsOneWidget);
      expect(find.text('Alex'), findsOneWidget);
      expect(find.text('Bruno'), findsOneWidget);
      expect(find.text('Pas encore placé\u00A0: Lucas.'), findsOneWidget);
    },
  );

  testWidgets(
    'un joueur qui répond pendant la saisie n’oblige pas à tout refaire',
    (tester) async {
      final repository = _FakeInternalMatchCompositionRepository();
      final container = await _pumpView(tester, repository, editable: true);

      // Saisie en cours : Bruno (équipe 2) repasse dans « Non affectés ».
      await tester.tap(find.text('Bruno'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('internal-unassigned-pool')));
      await tester.pump();

      // Pendant ce temps Charlie se désiste et Lucas arrive.
      repository.current = InternalMatchComposition(
        matchId: _matchId,
        team1Name: 'Orange mécanique',
        team2Name: 'Bleu nuit',
        entries: [
          for (final entry in repository.current.entries)
            if (entry.participantId != 'p3') entry,
          const InternalCompositionEntry(
            participantId: 'p5',
            displayName: 'Lucas',
            isGuest: false,
            isGoalkeeper: false,
          ),
        ],
      );
      container.invalidate(internalMatchCompositionProvider(_matchId));
      await tester.pumpAndSettle();

      expect(
        find.text(
            'Plus dans l’effectif\u00A0: Charlie. À placer\u00A0: Lucas.'),
        findsOneWidget,
      );
      expect(find.text('Non affectés (2)'), findsOneWidget);

      // Le message laisse la place au bouton.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Enregistrer la composition'));
      await tester.tap(find.text('Enregistrer la composition'));
      await tester.pumpAndSettle();
      expect(repository.saveCalls, 1);
      expect(
        find.textContaining('quand les deux terrains seront complets'),
        findsOneWidget,
      );
      expect(
        {
          for (final entry in repository.savedEntries)
            entry.displayName: entry.teamNo,
        },
        {'Alex': 1, 'Bruno': null, 'Lucas': null},
      );
    },
  );

  testWidgets(
    'les équipes changées par un autre admin apparaissent sans rouvrir',
    (tester) async {
      final repository = _FakeInternalMatchCompositionRepository();
      final container = await _pumpView(tester, repository, editable: true);
      expect(find.text('Non affectés (1)'), findsOneWidget);

      Future<void> someoneElseUnassignsAlex() async {
        repository.current = InternalMatchComposition(
          matchId: _matchId,
          team1Name: repository.current.team1Name,
          team2Name: repository.current.team2Name,
          team1JerseyId: 'orange',
          team2JerseyId: 'blue',
          notificationSent: false,
          entries: [
            for (final entry in repository.current.entries)
              entry.participantId == 'p1'
                  ? entry.copyWith(clearTeam: true, clearSlot: true)
                  : entry,
          ],
        );
        container.invalidate(internalMatchCompositionProvider(_matchId));
        await tester.pumpAndSettle();
      }

      await someoneElseUnassignsAlex();
      expect(find.text('Non affectés (2)'), findsOneWidget);

      // Changement en cours ici : il n'est pas effacé par la relecture.
      await tester.tap(find.text('Bruno'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('internal-unassigned-pool')));
      await tester.pump();
      expect(find.text('Non affectés (3)'), findsOneWidget);
      await someoneElseUnassignsAlex();
      expect(find.text('Non affectés (3)'), findsOneWidget);
    },
  );
}

Future<ProviderContainer> _pumpView(
  WidgetTester tester,
  InternalMatchCompositionRepository repository, {
  required bool editable,
}) async {
  final container = ProviderContainer(
    overrides: [
      internalMatchCompositionRepositoryProvider.overrideWithValue(repository),
      playerPositionArchiveProvider.overrideWith((ref) async => const {}),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: InternalTeamCompositionView(
              matchId: _matchId,
              editable: editable,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

class _FakeInternalMatchCompositionRepository
    extends InternalMatchCompositionRepository {
  _FakeInternalMatchCompositionRepository()
      : super(
          SupabaseClient(
            'https://example.supabase.co',
            'anon-key',
            authOptions: const AuthClientOptions(autoRefreshToken: false),
          ),
        );

  var saveCalls = 0;
  var resetCalls = 0;
  Object? resetFailure;
  var savedEntries = <InternalCompositionEntry>[];
  String? savedTeam1Name;
  String? savedTeam2Name;
  String? savedTeam1JerseyId;
  String? savedTeam2JerseyId;

  // La répartition papier ne publie rien : tant que les deux terrains ne sont
  // pas complets, la notification reste disponible.
  InternalMatchComposition current = const InternalMatchComposition(
    matchId: _matchId,
    team1Name: 'Orange mécanique',
    team2Name: 'Bleu nuit',
    team1JerseyId: 'orange',
    team2JerseyId: 'blue',
    notificationSent: false,
    entries: [
      InternalCompositionEntry(
        participantId: 'p1',
        displayName: 'Alex',
        isGuest: false,
        isGoalkeeper: false,
        teamNo: 1,
      ),
      InternalCompositionEntry(
        participantId: 'p2',
        displayName: 'Bruno',
        isGuest: false,
        isGoalkeeper: false,
        teamNo: 2,
      ),
      InternalCompositionEntry(
        participantId: 'p3',
        displayName: 'Charlie',
        isGuest: true,
        isGoalkeeper: false,
      ),
    ],
  );

  @override
  Future<InternalMatchComposition?> fetch(String matchId) async => current;

  @override
  Future<InternalMatchComposition> resetVisual(String matchId) async {
    resetCalls += 1;
    final failure = resetFailure;
    if (failure != null) throw failure;
    savedEntries = [
      for (final entry in current.entries)
        entry.copyWith(clearTeam: true, clearSlot: true),
    ];
    savedTeam1Name = current.team1Name;
    savedTeam2Name = current.team2Name;
    savedTeam1JerseyId = current.team1JerseyId;
    savedTeam2JerseyId = current.team2JerseyId;
    current = InternalMatchComposition(
      matchId: matchId,
      team1Name: current.team1Name,
      team2Name: current.team2Name,
      team1JerseyId: current.team1JerseyId,
      team2JerseyId: current.team2JerseyId,
      notificationSent: current.notificationSent,
      entries: List.of(savedEntries),
    );
    return current;
  }

  @override
  Future<InternalMatchComposition> savePaperState({
    required String matchId,
    required String team1Name,
    required String team2Name,
    required List<InternalCompositionEntry> entries,
    String team1JerseyId = 'orange',
    String team2JerseyId = 'blue',
    String? team1FormationCode,
    String? team2FormationCode,
  }) async {
    saveCalls += 1;
    savedEntries = List.of(entries);
    savedTeam1Name = team1Name;
    savedTeam2Name = team2Name;
    savedTeam1JerseyId = team1JerseyId;
    savedTeam2JerseyId = team2JerseyId;
    current = InternalMatchComposition(
      matchId: matchId,
      team1Name: team1Name,
      team2Name: team2Name,
      team1JerseyId: team1JerseyId,
      team2JerseyId: team2JerseyId,
      team1FormationCode: team1FormationCode,
      team2FormationCode: team2FormationCode,
      notificationSent: current.notificationSent,
      entries: List.of(entries),
    );
    return current;
  }
}
