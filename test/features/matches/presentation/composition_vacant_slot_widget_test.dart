import 'package:petit_filet/features/matches/presentation/widgets/completed_match_composition_card.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchCompositionEntry _entry({
  required String name,
  required int sortOrder,
  required double x,
  required double y,
  bool isVacant = false,
}) {
  return MatchCompositionEntry(
    participantId: 'entry-$sortOrder',
    seasonPlayerId: name,
    displayName: name,
    isGoalkeeper: false,
    zone: MatchCompositionZone.field,
    sortOrder: sortOrder,
    availabilityStatus: 'available',
    convocationStatus: isVacant ? 'not_applicable' : 'convoked',
    selectionStatus: 'starter',
    x: x,
    y: y,
    isVacant: isVacant,
  );
}

MatchComposition _composition(List<MatchCompositionEntry> entries) {
  return MatchComposition(
    matchId: 'match-archive',
    formationCode: '4-1-4-1',
    status: 'published',
    version: 1,
    hasUnpublishedChanges: false,
    squadSizeExceptionApproved: false,
    entries: entries,
  );
}

Widget _harness(
  MatchComposition? composition, {
  List<CompletedPlayerSummary> fallbackPlayers = const [],
}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: CompletedCompositionCard(
          composition: composition,
          fallbackPlayers: fallbackPlayers,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('terrain avec banc : grandit sur grand écran, plafonné à 560', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bench = MatchCompositionEntry(
      participantId: 'b',
      seasonPlayerId: 'Remplaçant',
      displayName: 'Remplaçant',
      isGoalkeeper: false,
      zone: MatchCompositionZone.bench,
      sortOrder: 9,
      availabilityStatus: 'available',
      convocationStatus: 'convoked',
      selectionStatus: 'substitute',
    );
    await tester.pumpWidget(
      _harness(
        _composition([
          _entry(name: 'Milan', sortOrder: 0, x: .5, y: .05),
          bench,
        ]),
      ),
    );
    await tester.pump();

    // Bloc terrain + banc : 406 px de référence, agrandi jusqu'à 560 px.
    final width = tester.getSize(find.byType(FittedBox).first).width;
    expect(width, 560);
  });

  testWidgets('un emplacement vide s’affiche en case grisée, sans nom', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        _composition([
          _entry(name: 'Milan', sortOrder: 0, x: .5, y: .05),
          _entry(name: '', sortOrder: 1, x: .1, y: .68, isVacant: true),
        ]),
      ),
    );
    await tester.pump();

    expect(find.text('Milan'), findsOneWidget);
    expect(find.byType(VacantSlotMarker), findsOneWidget);
    // Aucune initiale ni aucun nom inventé pour le trou de la feuille de match.
    expect(find.textContaining('Poste'), findsNothing);
    expect(find.textContaining('emplacements grisés'), findsOneWidget);
  });

  testWidgets('sans emplacement vide, aucune explication superflue', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        _composition([_entry(name: 'Milan', sortOrder: 0, x: .5, y: .05)]),
      ),
    );
    await tester.pump();

    expect(find.byType(VacantSlotMarker), findsNothing);
    expect(find.textContaining('emplacements grisés'), findsNothing);
  });

  testWidgets('sans composition, la liste de l’effectif reste affichée', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        null,
        fallbackPlayers: const [
          CompletedPlayerSummary(name: 'Alban', goals: 0),
          CompletedPlayerSummary(name: 'Flo', goals: 0),
          CompletedPlayerSummary(name: 'Milan', goals: 0),
        ],
      ),
    );
    await tester.pump();

    expect(find.text('Joueurs (3)'), findsOneWidget);
    expect(find.text('Alban'), findsOneWidget);
    expect(find.text('Flo'), findsOneWidget);
    expect(find.text('Milan'), findsOneWidget);
    expect(find.byType(CompositionPitch), findsNothing);
  });

  testWidgets('onPlayerTap : toucher terrain ou banc renvoie le joueur', (
    tester,
  ) async {
    final tapped = <String>[];
    final bench = MatchCompositionEntry(
      participantId: 'b',
      seasonPlayerId: 'sp-banc',
      displayName: 'Remplaçant',
      isGoalkeeper: false,
      zone: MatchCompositionZone.bench,
      sortOrder: 9,
      availabilityStatus: 'available',
      convocationStatus: 'convoked',
      selectionStatus: 'substitute',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CompletedCompositionCard(
              composition: _composition([
                _entry(name: 'Milan', sortOrder: 0, x: .5, y: .05),
                bench,
              ]),
              fallbackPlayers: const [],
              onPlayerTap: (e) => tapped.add(e.displayName),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Milan'));
    await tester.tap(find.text('Remplaçant'));
    expect(tapped, ['Milan', 'Remplaçant']);
  });
}
