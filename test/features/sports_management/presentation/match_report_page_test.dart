import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/domain/match_sport_report.dart';
import 'package:petit_filet/features/sports_management/presentation/match_report_page.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// L'écran « Compte rendu » : deux onglets, une seule validation, et un score
/// qui ne peut jamais s'écarter des buts saisis.
void main() {
  testWidgets('les deux onglets texte et la validation unique sont présents', (
    tester,
  ) async {
    await _pump(tester, _repository(_report()));

    final effectifTab = find.widgetWithText(Tab, 'Effectif');
    final factsTab = find.widgetWithText(Tab, 'Faits du match');
    expect(effectifTab, findsOneWidget);
    expect(factsTab, findsOneWidget);
    expect(
      find.descendant(of: effectifTab, matching: find.byType(Icon)),
      findsNothing,
    );
    expect(
      find.descendant(of: factsTab, matching: find.byType(Icon)),
      findsNothing,
    );
    expect(find.text('Valider le compte rendu'), findsOneWidget);
    // Une seule action globale : pas de validation par module.
    expect(find.textContaining('Valider l’effectif'), findsNothing);
    expect(find.text('Statistiques'), findsNothing);
  });

  testWidgets('les boutons du score sont nommés pour les lecteurs d’écran', (
    tester,
  ) async {
    await _pump(tester, _repository(_report()));

    // Un « + » et un « − » par équipe, chacun avec son nom.
    expect(find.byTooltip(RegExp(r'^Ajouter un but à .+')), findsNWidgets(2));
    expect(find.byTooltip(RegExp(r'^Retirer un but à .+')), findsNWidgets(2));
  });

  testWidgets('sans composition, tout l’effectif est sur le banc', (
    tester,
  ) async {
    await _pump(tester, _repository(_report()));

    expect(find.text('Banc\n(3)'), findsOneWidget);
  });

  testWidgets('un match sans Live crée les buts manquants depuis le score', (
    tester,
  ) async {
    await _pump(
      tester,
      _repository(_report(scoreOwn: 3, scoreAdverse: 1)),
    );

    await tester.tap(find.widgetWithText(Tab, 'Faits du match'));
    await tester.pumpAndSettle();

    // 3 buts AS Grinta à compléter, chacun sans buteur attribué…
    expect(find.text('Non attribué'), findsNWidgets(3));
    // …et 1 but adverse.
    expect(find.text('But de Nantes'), findsOneWidget);
  });

  testWidgets('les buts du Live gardent leur buteur et leur passeur', (
    tester,
  ) async {
    await _pump(
      tester,
      _repository(
        _report(
          scoreOwn: 1,
          scoreAdverse: 0,
          goalActions: [
            MatchGoalAction.fromJson({
              'id': 'goal-1',
              'minute': 12,
              'team_side': 'as_grinta',
              'scorer_participant_id': 'p1',
              'scorer_name': 'Samih',
              'assist_participant_id': 'p2',
              'assist_name': 'Nabil',
              'assist_kind': 'player',
              'source': 'live',
            }, 0),
          ],
        ),
      ),
    );

    await tester.tap(find.widgetWithText(Tab, 'Faits du match'));
    await tester.pumpAndSettle();

    expect(find.text('Samih'), findsOneWidget);
    expect(find.text('Nabil'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('un but se déplace par sa poignée, sur sa propre ligne', (
    tester,
  ) async {
    await _pump(
      tester,
      _repository(
        _report(
          scoreOwn: 2,
          goalActions: [
            for (final (index, (id, name)) in const [
              ('p1', 'Samih'),
              ('p2', 'Nabil'),
            ].indexed)
              MatchGoalAction.fromJson({
                'id': 'goal-$id',
                'minute': 12,
                'team_side': 'as_grinta',
                'scorer_participant_id': id,
                'scorer_name': name,
                'source': 'live',
              }, index),
          ],
        ),
      ),
    );
    await tester.tap(find.widgetWithText(Tab, 'Faits du match'));
    await tester.pumpAndSettle();

    double y(String text) => tester.getCenter(find.text(text)).dy;
    expect(y('Samih'), lessThan(y('Nabil')));

    // La poignée est à hauteur de la minute, jamais sur la ligne du buteur.
    final handle = find.byTooltip('Déplacer ce but').first;
    expect(
      tester.getBottomLeft(handle).dy,
      lessThan(tester.getTopLeft(find.text('Samih')).dy),
    );
    await tester.ensureVisible(handle);
    await tester.pumpAndSettle();
    await tester.timedDrag(
      handle,
      Offset(0, y('Nabil') - y('Samih') + 40),
      const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();
    expect(y('Nabil'), lessThan(y('Samih')));
  });

  testWidgets('à l’extérieur, le score suit l’ordre du bandeau du match', (
    tester,
  ) async {
    await _pump(tester, _repository(_report(isHome: false)));

    final opponentY = tester.getCenter(find.text('Nantes')).dy;
    final ownY = tester.getCenter(find.text(ClubIdentity.name)).dy;
    expect(opponentY, lessThan(ownY));
  });

  testWidgets('à domicile, notre équipe est écrite en premier', (tester) async {
    await _pump(tester, _repository(_report()));

    final opponentY = tester.getCenter(find.text('Nantes')).dy;
    final ownY = tester.getCenter(find.text(ClubIdentity.name)).dy;
    expect(ownY, lessThan(opponentY));
  });

  testWidgets('baisser le score demande quel but supprimer', (tester) async {
    await _pump(tester, _repository(_report(scoreOwn: 2)));

    // Le « moins » de la ligne AS Grinta.
    await tester.tap(find.byIcon(Icons.remove).first);
    await tester.pumpAndSettle();

    expect(find.text('Quel but veux-tu supprimer\u00A0?'), findsOneWidget);
    // Les deux buts existants sont proposés : rien n'est supprimé d'office.
    expect(find.byType(CheckboxListTile), findsNWidgets(2));
  });

  testWidgets('un match déjà validé n’affiche plus de bandeau de correction', (
    tester,
  ) async {
    await _pump(tester, _repository(_report(isCorrection: true)));

    expect(
      find.textContaining('Correction d’un match déjà validé'),
      findsNothing,
    );
  });

  testWidgets('hors fenêtre de correction, le compte rendu est verrouillé', (
    tester,
  ) async {
    await _pump(
      tester,
      _repository(_report(isCorrection: true, isEditable: false)),
    );

    expect(
      find.textContaining('La fenêtre de correction est fermée'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Corriger le compte rendu'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('match pas encore joué : validation grisée avec explication', (
    tester,
  ) async {
    await _pump(
      tester,
      _repository(_report(kickoffOffset: const Duration(days: 2))),
    );

    expect(
      find.byKey(const ValueKey('match-report-not-played-yet')),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Valider le compte rendu'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('la validation envoie effectif et faits du match ensemble', (
    tester,
  ) async {
    final repository = _repository(_report(scoreOwn: 1, starters: 1));
    await _pump(tester, repository);

    await tester.tap(find.text('Valider le compte rendu'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogConfirm());
    await tester.pumpAndSettle();

    expect(repository.submitted, isNotNull);
    expect(repository.submitted!.scoreOwn, 1);
    expect(repository.submitted!.goalActions.length, 1);
    expect(repository.submitted!.lineup.entries.length, 3);
  });

  testWidgets('sans titulaire, la validation est refusée avec un message', (
    tester,
  ) async {
    final repository = _repository(_report(scoreOwn: 1));
    await _pump(tester, repository);

    await tester.tap(find.text('Valider le compte rendu'));
    await tester.pumpAndSettle();

    expect(
      find.text('Place au moins un titulaire sur le terrain avant de valider.'),
      findsOneWidget,
    );
    expect(find.text('Valider quand même'), findsNothing);
    expect(repository.submitted, isNull);
  });

  testWidgets('la validation transmet la version affichee au depot', (
    tester,
  ) async {
    // Sans cette version, une relecture apres coupure reseau ne pourrait pas
    // distinguer notre ecriture d'un etat anterieur portant le meme score.
    final repository = _repository(_report(isCorrection: true, starters: 1));
    await _pump(tester, repository);

    // Un match déjà validé se corrige : le bouton le dit.
    expect(find.text('Valider le compte rendu'), findsNothing);
    await tester.tap(find.text('Corriger le compte rendu'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogConfirm());
    await tester.pumpAndSettle();

    expect(repository.submittedKnownVersion, 1);
  });

  testWidgets('validé par quelqu’un d’autre entre-temps : sa version s’affiche',
      (tester) async {
    final repository = _repository(_report(scoreOwn: 1, starters: 1));
    await _pump(tester, repository);

    // L'autre personne valide 2-0 pendant que cet écran montre encore 1-0.
    repository
      ..report = _report(scoreOwn: 2, starters: 1, isCorrection: true)
      ..submitError = const PostgrestException(
        message: 'Ce compte rendu vient d’être validé par quelqu’un d’autre.',
        code: 'PT409',
      );
    await tester.tap(find.text('Valider le compte rendu'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogConfirm());
    await tester.pumpAndSettle();

    expect(repository.submittedKnownVersion, 0);
    expect(
      find.textContaining('validé par quelqu’un d’autre'),
      findsWidgets,
    );
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Corriger le compte rendu'), findsOneWidget);
  });

  testWidgets('un écran sans saisie suit la validation d’une autre personne', (
    tester,
  ) async {
    final repository = _repository(_report(scoreOwn: 1));
    var finished = false;
    await _pump(
      tester,
      repository,
      overrides: [
        matchInfoProvider.overrideWith(
          (ref, _) async => MatchInfo(
            kickoffAt: null,
            address: null,
            lastEncounters: const [],
            isFinished: finished,
          ),
        ),
      ],
    );
    expect(find.text('Valider le compte rendu'), findsOneWidget);

    repository.report = _report(scoreOwn: 2, isCorrection: true);
    finished = true;
    ProviderScope.containerOf(
      tester.element(find.byType(MatchReportView)),
    ).invalidate(matchInfoProvider);
    await tester.pumpAndSettle();

    expect(find.text('Corriger le compte rendu'), findsOneWidget);
  });

  testWidgets('petit écran et texte agrandi : les onglets se lisent en entier',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, _repository(_report()));

    final label = tester.getRect(find.text('Faits du match'));
    expect(label.left, greaterThanOrEqualTo(160));
    expect(label.right, lessThanOrEqualTo(320));
  });

  testWidgets(
    'inséré dans une page qui défile, tout le compte rendu reste atteignable',
    (tester) async {
      // Le Tableau Blanc pose le compte rendu au milieu du défilement de la
      // fiche du match. S'il ouvrait sa propre zone de défilement, la liste
      // des buts serait coupée et le bouton de validation hors d'atteinte.
      await _pump(
        tester,
        _repository(_report(scoreOwn: 6)),
        embedded: true,
      );

      await tester.tap(find.widgetWithText(Tab, 'Faits du match'));
      await tester.pumpAndSettle();

      // Les six buts sont posés d'un coup : aucun n'est enfermé dans un
      // sous-défilement.
      expect(find.text('Non attribué'), findsNWidgets(6));

      final validate = find.text('Valider le compte rendu');
      await tester.scrollUntilVisible(
        validate,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final button = tester.getRect(validate);
      expect(button.top, greaterThanOrEqualTo(0));
      expect(button.bottom, lessThanOrEqualTo(screen.height));
    },
  );
}

Future<void> _pump(
  WidgetTester tester,
  _FakeReportRepository repository, {
  bool embedded = false,
  List<Override> overrides = const [],
}) async {
  const view = MatchReportView(matchId: 'match-1');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        matchSportReportRepositoryProvider.overrideWithValue(repository),
        ...overrides,
      ],
      child: MaterialApp(
        // Les vagues d'encre chargent un shader indisponible dans certains
        // environnements de test : le rendu n'apporte rien ici.
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: Scaffold(
          body: embedded
              ? ListView(
                  children: const [
                    SizedBox(height: 160),
                    MatchReportView(matchId: 'match-1', embedded: true),
                  ],
                )
              : view,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

MatchSportReport _report({
  int scoreOwn = 0,
  int scoreAdverse = 0,
  bool isCorrection = false,
  bool isEditable = true,
  bool isHome = true,
  List<MatchGoalAction> goalActions = const [],
  int starters = 0,
  Duration kickoffOffset = const Duration(hours: -3),
}) {
  return MatchSportReport.fromRpc({
    'match_id': 'match-1',
    'opponent_name': 'Nantes',
    'is_home': isHome,
    'kickoff_at': DateTime.now().add(kickoffOffset).toIso8601String(),
    'match_status': 'termine',
    'is_validated': isCorrection,
    'version': isCorrection ? 1 : 0,
    'score_as_grinta': scoreOwn,
    'score_adverse': scoreAdverse,
    'is_correction': isCorrection,
    'is_editable': isEditable,
    'correction_closes_at':
        DateTime.now().add(const Duration(hours: 12)).toIso8601String(),
    'participants': [
      for (final id in ['p1', 'p2', 'p3'])
        {
          'participant_id': id,
          'display_name': 'Joueur $id',
          'is_guest': false,
          'is_goalkeeper': id == 'p1',
          'present': true,
          'final_selection_status': 'substitute',
          'goals': 0,
          'assists': 0,
          'clean_sheet': false,
        },
    ],
    'lineup': {
      'match_id': 'match-1',
      'formation_code': '4-4-2',
      'entries': [
        for (final id in ['p1', 'p2', 'p3'])
          {
            'participant_id': id,
            'x': id == 'p1' && starters > 0 ? 0.5 : null,
            'y': id == 'p1' && starters > 0 ? 0.5 : null,
            'season_player_id': 'season-$id',
            'display_name': id == 'p1'
                ? 'Samih'
                : id == 'p2'
                    ? 'Nabil'
                    : 'Karim',
            'is_goalkeeper': id == 'p1',
            'zone': id == 'p1' && starters > 0 ? 'field' : 'bench',
            'sort_order': 0,
            'availability_status': 'available',
            'convocation_status': 'convoked',
            'selection_status': 'substitute',
          },
      ],
    },
    'goal_actions': [for (final goal in goalActions) _goalJson(goal)],
    'add_player_options': {'roster': <Object>[], 'guests': <Object>[]},
  });
}

Map<String, Object?> _goalJson(MatchGoalAction goal) => {
      'id': goal.id,
      'minute': goal.minute,
      'team_side': goal.teamSide.wireValue,
      'scorer_participant_id': goal.scorerParticipantId,
      'scorer_name': goal.scorerName,
      'assist_participant_id': goal.assistParticipantId,
      'assist_name': goal.assistName,
      'assist_kind': goal.assistKind.wireValue,
      'is_own_goal': goal.isOwnGoal,
      'source': goal.source,
    };

_FakeReportRepository _repository(MatchSportReport report) =>
    _FakeReportRepository(report);

typedef _Submission = ({
  int scoreOwn,
  int scoreAdverse,
  MatchComposition lineup,
  List<MatchGoalAction> goalActions,
});

class _FakeReportRepository implements MatchSportReportRepository {
  _FakeReportRepository(this.report);

  /// Remplaçable : quelqu'un d'autre valide pendant que l'écran est ouvert.
  MatchSportReport report;

  /// Refus à renvoyer à la place de l'enregistrement.
  Object? submitError;
  _Submission? submitted;
  int? submittedKnownVersion;

  @override
  Future<MatchSportReport> fetch(String matchId) async => report;

  @override
  Future<List<MatchGoalAction>> fetchGoalActions(String matchId) async =>
      report.goalActions;

  @override
  Future<MatchSportReport> submit({
    required String matchId,
    required int knownVersion,
    required int scoreOwn,
    required int scoreAdverse,
    required MatchComposition lineup,
    required List<MatchGoalAction> goalActions,
    String? reason,
  }) async {
    submittedKnownVersion = knownVersion;
    submitted = (
      scoreOwn: scoreOwn,
      scoreAdverse: scoreAdverse,
      lineup: lineup,
      goalActions: goalActions,
    );
    if (submitError case final error?) throw error;
    return report;
  }

  @override
  Future<MatchSportReport> attachPlayer({
    required String matchId,
    String? seasonPlayerId,
    String? guestPlayerId,
    String? firstName,
    String? lastName,
    bool isGoalkeeper = false,
    String? reason,
  }) async =>
      report;
}

Finder _dialogConfirm() => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    );
