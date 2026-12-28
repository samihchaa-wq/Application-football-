import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_termine_nuit.dart';

/// Le bloc « Faits du match » de la fiche : les buts dans l'ordre, celui de
/// l'équipe qui reçoit à gauche, l'autre à droite.
void main() {
  Future<void> montre(
    WidgetTester tester,
    List<Map<String, Object?>> buts, {
    bool chezNous = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FaitsNuit(
            buts: [
              for (final (i, b) in buts.indexed) MatchGoalAction.fromJson(b, i),
            ],
            noms: const {'p1': 'Samih'},
            chezNous: chezNous,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> ouvre(WidgetTester tester) async {
    await tester.tap(find.text('Faits du match'));
    await tester.pumpAndSettle();
  }

  testWidgets('fermé à l’ouverture de la fiche, puis le but et sa passe',
      (tester) async {
    await montre(tester, [
      {
        'id': 'g1',
        'minute': 34,
        'team_side': 'as_grinta',
        'scorer_participant_id': 'inconnu',
        'scorer_name': 'Sofiane',
        'assist_participant_id': 'p2',
        'assist_name': 'Yanis',
        'assist_kind': 'player',
      },
    ]);
    expect(find.text('Sofiane').hitTestable(), findsNothing);

    await ouvre(tester);
    expect(find.text('Sofiane').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('passe de Yanis'), findsOneWidget);
  });

  testWidgets('le score monte but après but, chaque équipe de son côté',
      (tester) async {
    await montre(tester, [
      {
        'id': 'g1',
        'minute': 12,
        'team_side': 'as_grinta',
        'scorer_name': 'Samih',
        'scorer_participant_id': 'p1',
        'assist_kind': 'none',
      },
      {
        'id': 'g2',
        'minute': 25,
        'team_side': 'opponent',
        'assist_kind': 'none',
      },
    ]);
    await ouvre(tester);

    expect(find.text('Samih'), findsOneWidget);
    expect(find.text('But adverse'), findsOneWidget);
    double x(String mot) => tester.getCenter(find.text(mot)).dx;
    expect(x('1 – 1'), greaterThan(x('1 – 0')));
    expect(x('12’'), lessThan(x('Samih')));
    expect(x('25’'), greaterThan(x('But adverse')));
  });

  testWidgets('à l’extérieur, le score suit l’ordre du match', (tester) async {
    await montre(
      tester,
      [
        {
          'id': 'g1',
          'minute': 12,
          'team_side': 'as_grinta',
          'scorer_participant_id': 'p1',
          'assist_kind': 'none',
        },
      ],
      chezNous: false,
    );
    await ouvre(tester);
    expect(find.text('0 – 1'), findsOneWidget);
  });

  testWidgets('une minute inconnue s’affiche sans inventer d’horaire',
      (tester) async {
    await montre(tester, [
      {
        'id': 'g1',
        'minute': null,
        'team_side': 'as_grinta',
        'scorer_participant_id': 'p1',
        'assist_kind': 'unknown',
      },
    ]);
    await ouvre(tester);
    expect(find.text('—'), findsOneWidget);
  });
}
