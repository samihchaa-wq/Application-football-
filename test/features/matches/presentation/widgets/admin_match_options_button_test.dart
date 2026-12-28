import 'dart:ui' show SemanticsAction;

import 'dart:async';

import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/admin_match_options_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/nuit/gestes_nuit.dart';

MatchModel _match({required DateTime kickoffAt, required String status}) =>
    MatchModel(
      id: 'match-id',
      seasonId: 'season-id',
      opponentId: 'opponent-id',
      kickoffAt: kickoffAt,
      isHome: true,
      plannedDurationMinutes: 90,
      status: status,
      ownScore: 6,
      opponentScore: 0,
      opponentName: 'FC Booster',
    );

Future<void> _pump(WidgetTester tester, MatchModel match) {
  return tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(body: AdminMatchOptionsButton(match: match)),
      ),
    ),
  );
}

void main() {
  testWidgets(
      'un match validé depuis plus de 24 h n’a plus de crayon : '
      'aucune option ne reste possible', (tester) async {
    await _pump(
      tester,
      _match(
        kickoffAt: DateTime.now().subtract(const Duration(days: 2)),
        status: 'termine',
      ),
    );

    expect(find.byTooltip('Options du match'), findsNothing);
  });

  testWidgets('un match à venir garde son crayon et ses options', (
    tester,
  ) async {
    await _pump(
      tester,
      _match(
        kickoffAt: DateTime.now().add(const Duration(days: 5)),
        status: 'a_venir',
      ),
    );

    expect(find.byTooltip('Options du match'), findsOneWidget);
    await tester.tap(find.byTooltip('Options du match'));
    await tester.pumpAndSettle();
    expect(find.text('Modifier'), findsOneWidget);
    expect(find.text('Supprimer'), findsOneWidget);
  });

  for (final (state, status, days, warned) in const [
    ('cette semaine', 'a_venir', 5, true),
    ('dans trois semaines', 'a_venir', 21, false),
    ('déjà annulé', 'annule', 5, false),
  ]) {
    testWidgets('supprimer un match $state : dit si les joueurs l’ignoreront',
        (tester) async {
      await _pump(
        tester,
        _match(
          kickoffAt: DateTime.now().add(Duration(days: days)),
          status: status,
        ),
      );
      await tester.tap(find.byTooltip('Options du match'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(find.textContaining('définitivement supprimés'), findsOneWidget);
      expect(
        find.textContaining('Les joueurs ne seront pas prévenus'),
        warned ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets(
      'un match verrouillé (10 min avant le coup d’envoi) peut encore être '
      'annulé, mais plus modifié', (tester) async {
    await _pump(
      tester,
      _match(
        kickoffAt: DateTime.now().add(const Duration(minutes: 10)),
        status: 'a_venir',
      ),
    );
    await tester.tap(find.byTooltip('Options du match'));
    await tester.pumpAndSettle();
    expect(find.text('Annuler le match'), findsOneWidget);
    expect(find.text('Modifier'), findsNothing);
    expect(find.text('Terminer'), findsNothing);
  });

  testWidgets(
      'lecteur d’écran : chaque ligne du menu Options du match a son nom',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      _match(
        kickoffAt: DateTime.now().add(const Duration(days: 5)),
        status: 'a_venir',
      ),
    );
    await tester.tap(find.byTooltip('Options du match'));
    await tester.pumpAndSettle();

    for (final mot in ['Modifier', 'Supprimer']) {
      final ligne = tester.getSemantics(find.text(mot));
      expect(ligne.label, mot);
      expect(ligne.flagsCollection.isButton, isTrue);
      expect(ligne.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    }
    semantics.dispose();
  });

  testWidgets(
      'supprimer un match joué demande de taper SUPPRIMER avant d’activer '
      'le bouton', (tester) async {
    await _pump(
      tester,
      _match(
        kickoffAt: DateTime.now().subtract(const Duration(hours: 5)),
        status: 'a_venir',
      ),
    );

    await tester.tap(find.byTooltip('Options du match'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer définitivement'), findsOneWidget);
    await tester.tap(find.text('Supprimer définitivement'));
    await tester.pumpAndSettle();

    expect(find.text('Supprimer ce match joué\u00A0?'), findsOneWidget);
    bool actif() => repond(tester, bouton('Supprimer'));
    expect(actif(), isFalse);

    await tester.enterText(find.byType(TextField), 'suppr');
    await tester.pump();
    expect(actif(), isFalse);

    await tester.enterText(find.byType(TextField), 'supprimer');
    await tester.pump();
    expect(actif(), isTrue);

    // Annuler ferme sans rien supprimer.
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pour confirmer, tape'), findsNothing);
  });

  testWidgets('supprimer un match à venir garde la confirmation simple', (
    tester,
  ) async {
    await _pump(
      tester,
      _match(
        kickoffAt: DateTime.now().add(const Duration(days: 5)),
        status: 'a_venir',
      ),
    );

    await tester.tap(find.byTooltip('Options du match'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();

    expect(find.text('Supprimer ce match\u00A0?'), findsOneWidget);
    expect(find.textContaining('Pour confirmer, tape'), findsNothing);
  });

  test('un match annulé n’est pas un match joué', () {
    expect(
      isPlayedMatch(
        _match(
          kickoffAt: DateTime.now().subtract(const Duration(days: 1)),
          status: 'annule',
        ),
      ),
      isFalse,
    );
  });

  testWidgets('la carte disparaît avec le match : le message reste', (
    tester,
  ) async {
    final shown = ValueNotifier(true);
    final reloaded = Completer<void>();
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          matchesControllerProvider.overrideWith(
            (ref) => _DeletingController(ref, () {
              shown.value = false;
              return reloaded.future;
            }),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: shown,
              builder: (_, visible, __) => visible
                  ? AdminMatchOptionsButton(
                      match: _match(
                        kickoffAt: DateTime.now().add(const Duration(days: 5)),
                        status: 'a_venir',
                      ),
                    )
                  : const Text('plus de match'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Options du match'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(bouton('Supprimer').last);
    await tester.pumpAndSettle();
    expect(find.text('plus de match'), findsOneWidget);

    reloaded.complete();
    await tester.pumpAndSettle();
    expect(find.text('Match supprimé.'), findsOneWidget);
  });
}

/// Recharge lente : la liste est redessinée sans le match avant la fin.
class _DeletingController extends MatchesController {
  _DeletingController(Ref ref, this.onDeleted)
      : super(MatchesRepository(_client), ref);

  static final _client = SupabaseClient(
    'http://127.0.0.1:1',
    'test-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  final Future<void> Function() onDeleted;

  @override
  Future<String?> deleteMatch(String id) async {
    await onDeleted();
    return null;
  }
}
