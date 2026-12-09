import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/data/opponent_stadium_repository.dart';
import 'package:petit_filet/features/admin/presentation/club_teams_stadiums_page.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';

class _FakeOpponents implements OpponentStadiumRepository {
  @override
  Future<List<OpponentStadium>> fetchAll() async =>
      const [OpponentStadium(id: '1', name: 'FC Sud')];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMatches implements MatchesRepository {
  @override
  Future<List<ClubVenue>> fetchClubVenues() async => const [
        ClubVenue(
            id: '1', name: 'Stade des Aigles', address: '12 rue des Sports'),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, {TeamsStadiumsTab? tab}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        opponentStadiumRepositoryProvider.overrideWithValue(_FakeOpponents()),
        matchesRepositoryProvider.overrideWithValue(_FakeMatches()),
      ],
      child: MaterialApp(
        home: ClubTeamsStadiumsPage(
          initialTab: tab ?? TeamsStadiumsTab.teams,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('deux onglets sur une seule page, équipes d’abord',
      (tester) async {
    await _pump(tester);
    expect(find.text('Équipes et stades'), findsOneWidget);
    expect(find.text('Équipes adverses'), findsOneWidget);
    expect(find.text('Stades du club'), findsOneWidget);
    expect(find.text('FC Sud'), findsOneWidget);
    expect(find.text('Stade des Aigles'), findsNothing);

    await tester.tap(find.text('Stades du club'));
    await tester.pumpAndSettle();
    expect(find.text('Stade des Aigles'), findsOneWidget);
    expect(find.text('FC Sud'), findsNothing);
  });

  testWidgets('le lien « onglet=stades » ouvre les stades', (tester) async {
    expect(ClubTeamsStadiumsPage.tabFrom('stades'), TeamsStadiumsTab.venues);
    expect(ClubTeamsStadiumsPage.tabFrom(null), TeamsStadiumsTab.teams);
    await _pump(tester, tab: TeamsStadiumsTab.venues);
    expect(find.text('Stade des Aigles'), findsOneWidget);
  });
}
