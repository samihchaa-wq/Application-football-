import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';

const _matchId = 'match-1';

/// Le chargement échoue une première fois, puis réussit.
class _FlakyRepository implements PredictionsRepository {
  int fetchCalls = 0;

  @override
  Future<MatchPredictionItem?> fetchMatchPrediction(String matchId) async {
    fetchCalls += 1;
    if (fetchCalls == 1) throw StateError('réseau coupé');
    return MatchPredictionItem(
      matchId: matchId,
      opponentName: 'Olympique Test',
      kickoffAt: DateTime.now().add(const Duration(days: 3)),
      status: 'a_venir',
      scoreOwn: 2,
      scoreOpponent: 1,
      isFilled: false,
      oddsWin: 2,
      oddsDraw: 3,
      oddsLoss: 4,
      actualScoreOwn: null,
      actualScoreOpponent: null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('erreur de chargement : un bouton Réessayer relance', (
    tester,
  ) async {
    final repository = _FlakyRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubModulesProvider.overrideWith(
            (ref) async => const ClubModules.allEnabled(),
          ),
          predictionsRepositoryProvider.overrideWithValue(repository),
          matchDetailsProvider(_matchId).overrideWith(
            (ref) => Future<MatchDetailsData>.error(StateError('indisponible')),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: InlineMatchPredictionCard(matchId: _matchId),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Réessayer'), findsOneWidget);
    expect(find.textContaining('Enregistrer'), findsNothing);

    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();

    expect(repository.fetchCalls, 2);
    expect(find.text('Réessayer'), findsNothing);
    expect(find.textContaining('Enregistrer'), findsOneWidget);
  });
}
