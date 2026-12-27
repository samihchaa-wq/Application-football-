import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/data/opponent_stadium_repository.dart';
import 'package:petit_filet/features/admin/presentation/club_teams_stadiums_page.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'photo_outils.dart';

OpponentStadium _eq(String n, [String? stade, String? adresse]) =>
    OpponentStadium(id: n, name: n, stadiumName: stade, address: adresse);

class _Equipes implements OpponentStadiumRepository {
  _Equipes(this.liste);

  final List<OpponentStadium> liste;
  final appels = <String>[];

  @override
  Future<List<OpponentStadium>> fetchAll() async => liste;

  @override
  Future<void> deleteUnused(String id) async {
    appels.add('supprime $id');
    throw const PostgrestException(message: 'liée', code: '23503');
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Stades implements MatchesRepository {
  _Stades(this.liste);

  final List<ClubVenue> liste;
  final appels = <String>[];

  @override
  Future<List<ClubVenue>> fetchClubVenues() async => liste;

  @override
  Future<ClubVenue> addClubVenue({
    required String name,
    required String address,
  }) async {
    appels.add('ajoute $name, $address');
    return ClubVenue(id: name, name: name, address: address);
  }

  @override
  Future<void> deleteClubVenue(String id) async => appels.add('supprime $id');

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _equipes = [
  _eq('AS Montcornu', 'Stade de la Gare', '3 avenue des Platanes'),
  _eq('FC Pont-Merlan', 'Stade du Moulin', '12 route du Moulin'),
  _eq(
    'Olympique de Saint-Aubin-les-Tilleuls',
    'Stade municipal',
    '12 chemin des Peupliers',
  ),
  _eq('Racing Corvenoire', 'Stade Émile-Vasseur', '8 rue du Port'),
  _eq('US Brèvecombe'),
];

const _stades = [
  ClubVenue(id: 's1', name: 'Stade des Tilleuls', address: '4 rue du Lavoir'),
  ClubVenue(id: 's2', name: 'Stade annexe', address: '6 rue du Lavoir'),
  ClubVenue(id: 's3', name: 'Gymnase du Parc', address: '2 allée du Parc'),
];

void main() {
  late _Equipes equipes;
  late _Stades stades;

  Future<void> ouvre(
    WidgetTester t, {
    TeamsStadiumsTab onglet = TeamsStadiumsTab.teams,
    bool vide = false,
  }) async {
    telephone(t);
    equipes = _Equipes(vide ? [] : _equipes);
    stades = _Stades(vide ? [] : _stades);
    await t.pumpWidget(
      appli(
        ClubTeamsStadiumsPage(initialTab: onglet),
        onglet: 0,
        reglages: [
          opponentStadiumRepositoryProvider.overrideWithValue(equipes),
          matchesRepositoryProvider.overrideWithValue(stades),
        ],
      ),
    );
    await attends(t);
  }

  photographie('les équipes adverses', (t) async {
    await ouvre(t);
    if (nouveau) expect(find.text('5 équipes'), findsOneWidget);
    await photo(t, 'equipes');
    if (!nouveau) return;
    await t.enterText(find.byType(TextField).first, 'brevec');
    await attends(t);
    expect(find.text('1 équipe'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'zzz');
    await attends(t);
    expect(find.text('Aucune équipe trouvée.'), findsOneWidget);
  });

  photographie('une équipe liée à des matchs reste', (t) async {
    await ouvre(t);
    if (!nouveau) return;
    await t.tap(find.text('AS Montcornu'));
    await attends(t);
    await photo(t, 'equipe-modifier');
    // Le nom d'une autre équipe est refusé.
    await t.enterText(find.byType(TextFormField).first, 'us brevecombe');
    await t.ensureVisible(find.text('Enregistrer'));
    await t.tap(find.text('Enregistrer'));
    await attends(t);
    expect(find.text('Cette équipe existe déjà.'), findsOneWidget);
    await t.ensureVisible(find.text('Supprimer l’équipe'));
    await attends(t);
    await t.tap(find.text('Supprimer l’équipe'));
    await attends(t);
    expect(equipes.appels, isEmpty);
    await photo(t, 'equipe-supprimer');
    await t.tap(find.text('Supprimer l’équipe'));
    await attends(t);
    expect(equipes.appels, ['supprime AS Montcornu']);
    expect(find.text('AS Montcornu est conservée'), findsOneWidget);
    await photo(t, 'equipe-conservee');
  });

  photographie('les stades', (t) async {
    await ouvre(t, onglet: TeamsStadiumsTab.venues);
    await photo(t, 'stades');
    if (!nouveau) return;
    await t.tap(find.text('Ajouter un stade'));
    await attends(t);
    await t.enterText(find.byKey(const Key('venue-name')), 'Stade annexe');
    await t.ensureVisible(find.text('Enregistrer'));
    await t.tap(find.text('Enregistrer'));
    await attends(t);
    expect(find.text('Ce stade existe déjà.'), findsOneWidget);
    expect(find.text('Adresse obligatoire'), findsOneWidget);
    await photo(t, 'stade-nouveau');
    await t.enterText(find.byKey(const Key('venue-name')), 'Stade neuf');
    await t.enterText(find.byKey(const Key('venue-address')), '1 rue Haute');
    await t.ensureVisible(find.text('Enregistrer'));
    await t.tap(find.text('Enregistrer'));
    await attends(t);
    expect(stades.appels, ['ajoute Stade neuf, 1 rue Haute']);
    expect(find.text('Stade ajouté.'), findsOneWidget);
  });

  photographie('supprimer un stade', (t) async {
    await ouvre(t, onglet: TeamsStadiumsTab.venues);
    if (!nouveau) return;
    await t.tap(find.text('Gymnase du Parc'));
    await attends(t);
    await t.ensureVisible(find.text('Supprimer le stade'));
    await t.tap(find.text('Supprimer le stade'));
    await attends(t);
    expect(stades.appels, isEmpty);
    await t.tap(find.text('Supprimer le stade'));
    await attends(t);
    expect(stades.appels, ['supprime s3']);
  });

  photographie('aucun stade', (t) async {
    await ouvre(t, onglet: TeamsStadiumsTab.venues, vide: true);
    await photo(t, 'carnet-vide');
  });
}
