import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/data/opponent_stadium_repository.dart';
import 'package:petit_filet/features/admin/presentation/opponent_stadium_library_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

void main() {
  test('OpponentStadium.fromJson : vides et espaces deviennent absents', () {
    final item = OpponentStadium.fromJson({
      'id': 7,
      'name': 'FC Test',
      'stadium_name': '   ',
      'address': ' 1 rue du Stade ',
    });
    expect(item.id, '7');
    expect(item.stadiumName, isNull);
    expect(item.address, '1 rue du Stade');
  });

  testWidgets('liste les équipes, avec les mentions « non renseigné »', (
    tester,
  ) async {
    await _pump(tester, _FakeRepo([_fc, _ac]));
    expect(find.text('AC Nord'), findsOneWidget);
    expect(find.text('Stade non renseigné'), findsOneWidget);
    expect(find.text('Adresse non renseignée'), findsOneWidget);
    expect(find.text('Stade municipal'), findsOneWidget);
  });

  testWidgets('la recherche filtre par équipe, stade ou adresse', (
    tester,
  ) async {
    await _pump(tester, _FakeRepo([_fc, _ac]));
    await tester.enterText(find.byType(TextField), 'municipal');
    await tester.pump();
    expect(find.text('FC Sud'), findsOneWidget);
    expect(find.text('AC Nord'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('Aucune équipe trouvée.'), findsOneWidget);
  });

  testWidgets('lecture impossible : erreur puis Réessayer', (tester) async {
    final repo = _FakeRepo([_fc])..failFetch = true;
    await _pump(tester, repo);
    expect(find.text('Réessayer'), findsOneWidget);

    repo.failFetch = false;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('FC Sud'), findsOneWidget);
  });

  testWidgets('ajout : nom trop court refusé, puis enregistré', (tester) async {
    final repo = _FakeRepo([]);
    await _pump(tester, repo);
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'X');
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(find.text('Nom trop court'), findsOneWidget);
    expect(repo.saved, isEmpty);

    await tester.enterText(find.byType(TextFormField).first, 'Olympique');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.saved, ['null|Olympique|null|null']);
    expect(find.text('Équipe ajoutée à la bibliothèque.'), findsOneWidget);
  });

  testWidgets('suppression : confirmation puis message', (tester) async {
    final repo = _FakeRepo([_fc]);
    await _pump(tester, repo);
    await tester.tap(find.byTooltip('Actions pour FC Sud'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer cette équipe ?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();

    expect(repo.deleted, ['1']);
    expect(find.text('Équipe supprimée.'), findsOneWidget);
  });

  testWidgets('suppression refusée (historique de matchs) : équipe conservée',
      (tester) async {
    final repo = _FakeRepo([_fc])
      ..deleteError = const PostgrestException(
        message: 'Opponent is used by match history and cannot be deleted',
        code: '23503',
      );
    await _pump(tester, repo);
    await tester.tap(find.byTooltip('Actions pour FC Sud'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();

    expect(
        find.textContaining('possède un historique de matchs'), findsOneWidget);
    expect(find.text('FC Sud'), findsOneWidget);
  });

  testWidgets('suppression sans réseau : le message parle du réseau',
      (tester) async {
    final repo = _FakeRepo([_fc])
      ..deleteError = Exception('ClientException: Failed to fetch');
    await _pump(tester, repo);
    await tester.tap(find.byTooltip('Actions pour FC Sud'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();

    expect(find.textContaining('historique de matchs'), findsNothing);
    expect(find.textContaining('Vérifie ton réseau'), findsOneWidget);
    expect(find.text('FC Sud'), findsOneWidget);
  });
}

const _fc = OpponentStadium(
  id: '1',
  name: 'FC Sud',
  stadiumName: 'Stade municipal',
  address: '2 avenue des Sports',
);
const _ac = OpponentStadium(id: '2', name: 'AC Nord');

Future<void> _pump(WidgetTester tester, _FakeRepo repo) async {
  tester.view
    ..physicalSize = const Size(1200, 2600)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [opponentStadiumRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: OpponentStadiumLibraryPage()),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeRepo implements OpponentStadiumRepository {
  _FakeRepo(this.items);

  List<OpponentStadium> items;
  final saved = <String>[];
  final deleted = <String>[];
  bool failFetch = false;
  Object? deleteError;

  @override
  Future<List<OpponentStadium>> fetchAll() async {
    if (failFetch) throw Exception('réseau coupé');
    return items;
  }

  @override
  Future<void> save({
    String? id,
    required String name,
    String? stadiumName,
    String? address,
  }) async {
    saved.add('$id|$name|$stadiumName|$address');
    items = [...items, OpponentStadium(id: 'new', name: name)];
  }

  @override
  Future<void> deleteUnused(String id) async {
    final error = deleteError;
    if (error != null) throw error;
    deleted.add(id);
    items = items.where((item) => item.id != id).toList();
  }
}
