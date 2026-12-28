import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/presentation/club_venues_page.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';

class _FakeRepository implements MatchesRepository {
  final venues = <ClubVenue>[
    const ClubVenue(
        id: '1', name: 'Stade des Aigles', address: '12 rue des Sports'),
    const ClubVenue(id: '2', name: 'Gymnase Nord', address: '5 avenue Nord'),
  ];
  final calls = <String>[];

  @override
  Future<List<ClubVenue>> fetchClubVenues() async => List.of(venues);

  @override
  Future<ClubVenue> addClubVenue({
    required String name,
    required String address,
  }) async {
    calls.add('add $name');
    final venue = ClubVenue(id: '9', name: name, address: address);
    venues.add(venue);
    return venue;
  }

  @override
  Future<void> updateClubVenue({
    required String id,
    required String name,
    required String address,
  }) async {
    calls.add('update $id $name');
    final i = venues.indexWhere((v) => v.id == id);
    venues[i] = ClubVenue(id: id, name: name, address: address);
  }

  @override
  Future<void> deleteClubVenue(String id) async {
    calls.add('delete $id');
    venues.removeWhere((v) => v.id == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<_FakeRepository> _pump(WidgetTester tester) async {
  final repo = _FakeRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [matchesRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: ClubVenuesPage()),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('la liste affiche les stades du club', (tester) async {
    await _pump(tester);
    expect(find.text('Stade des Aigles'), findsOneWidget);
    expect(find.text('5 avenue Nord'), findsOneWidget);
  });

  testWidgets('supprimer demande confirmation puis retire le stade',
      (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('Stade des Aigles'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Supprimer le stade'));
    await tester.tap(find.text('Supprimer le stade'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer ce stade\u00A0?'), findsOneWidget);
    expect(repo.calls, isEmpty);
    await tester.tap(find.text('Supprimer le stade').last);
    await tester.pumpAndSettle();
    expect(repo.calls, ['delete 1']);
    expect(find.text('Stade des Aigles'), findsNothing);
    expect(find.text('Gymnase Nord'), findsOneWidget);
  });

  testWidgets('modifier un stade enregistre le nouveau nom', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('Stade des Aigles'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('venue-name')), 'Stade Aigles');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['update 1 Stade Aigles']);
  });

  testWidgets('ajouter exige nom et adresse', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.byKey(const Key('venues-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('Nom obligatoire'), findsOneWidget);
    expect(find.text('Adresse obligatoire'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });
}
