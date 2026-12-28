import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/venue_picker_sheet.dart';

import '../../../core/nuit/gestes_nuit.dart';

const _venues = [
  ClubVenue(
      id: '1', name: 'Stade des Aigles', address: '12 rue des Sports, Lyon'),
  ClubVenue(id: '2', name: 'Gymnase Nord', address: '5 avenue Nord, Lyon'),
];

Future<ClubVenue?> _open(
  WidgetTester tester, {
  Future<ClubVenue> Function(String, String)? onAdd,
}) async {
  ClubVenue? result;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await showVenuePickerSheet(
              context: context,
              venues: _venues,
              onAdd: onAdd,
            ),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  test('la recherche porte sur le nom et l’adresse', () {
    expect(_venues[0].matches('aigles'), isTrue);
    expect(_venues[1].matches('AVENUE'), isTrue);
    expect(_venues[1].matches('aigles'), isFalse);
    expect(_venues[0].matches('  '), isTrue);
  });

  testWidgets('choisir un stade en un clic', (tester) async {
    await _open(tester);
    expect(find.text('Stade des Aigles'), findsOneWidget);
    expect(find.text('Gymnase Nord'), findsOneWidget);
    await tester.tap(find.text('Gymnase Nord'));
    await tester.pumpAndSettle();
    expect(find.text('Choisir un stade'), findsNothing);
  });

  testWidgets('la recherche filtre la liste', (tester) async {
    await _open(tester);
    await tester.enterText(
        find.byKey(const Key('nuit-liste-recherche')), 'nord');
    await tester.pump();
    expect(find.text('Gymnase Nord'), findsOneWidget);
    expect(find.text('Stade des Aigles'), findsNothing);
  });

  testWidgets('l’ajout est caché sans droit d’ajout', (tester) async {
    await _open(tester);
    await tester.enterText(
      find.byKey(const Key('nuit-liste-recherche')),
      'Terrain Sud',
    );
    await tester.pump();
    expect(find.byKey(const Key('nuit-liste-ajouter')), findsNothing);
  });

  testWidgets('l’ajout exige un nom et une adresse', (tester) async {
    var added = false;
    await _open(tester, onAdd: (n, a) async {
      added = true;
      return ClubVenue(id: '3', name: n, address: a);
    });
    await tester.enterText(
      find.byKey(const Key('nuit-liste-recherche')),
      'Terrain Sud',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('nuit-liste-ajouter')));
    // Le bouton tourne derrière la feuille : rien ne se pose tout seul.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // Le nom déjà écrit est repris.
    expect(ecrit(tester, 'Nom du stade'), 'Terrain Sud');
    await tester.enterText(find.byKey(const Key('venue-name')), '');
    await tester.tap(find.text('Enregistrer'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Nom obligatoire'), findsOneWidget);
    expect(find.text('Adresse obligatoire'), findsOneWidget);
    expect(added, isFalse);

    await tester.enterText(find.byKey(const Key('venue-name')), 'Terrain Sud');
    await tester.enterText(find.byKey(const Key('venue-address')), '8 rue Sud');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(added, isTrue);
  });
}
