import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/ceremony_page.dart';

class _FakeRepo implements CeremonyRepository {
  final votes = <String, String>{};
  @override
  Future<void> vote(String category, String candidateId) async =>
      votes[category] = candidateId;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _cat(
  String key,
  String label, {
  String kind = 'general',
}) =>
    {
      'key': key,
      'kind': kind,
      'label': label,
      'hint': '',
      'candidates': [
        {'id': 'a', 'name': 'Alban'},
        {'id': 'b', 'name': 'Bruno'},
      ],
    };

void main() {
  test('état : désactivé ou invalide = pas de cérémonie', () {
    expect(CeremonyState.fromJson(null).enabled, isFalse);
    expect(CeremonyState.fromJson({'enabled': false}).enabled, isFalse);
  });

  test('la fin du vote est à l’heure du club, pas du téléphone', () {
    // 2 janvier 2027 à 0 h 30, à Paris : encore le 1er janvier en UTC.
    final closes = CeremonyState.fromJson({
      'enabled': true,
      'closes_at': '2027-01-01T23:30:00+00:00',
    }).closesAt!;
    expect([closes.day, closes.hour, closes.minute], [2, 0, 30]);
  });

  test('état : lit le vote ouvert et les catégories', () {
    final s = CeremonyState.fromJson({
      'enabled': true,
      'year': 2026,
      'phase': 'voting',
      'can_vote': true,
      'voters': 3,
      'electorate': 19,
      'categories': [_cat('yashin', 'Trophée Yashin', kind: 'gardien')],
    });
    expect(s.isVoting, isTrue);
    expect(s.categories.single.isGoalkeeperAward, isTrue);
    expect(s.categories.single.candidates, hasLength(2));
  });

  testWidgets('vote : choisir, valider, récapitulatif', (tester) async {
    final repo = _FakeRepo();
    final state = CeremonyState.fromJson({
      'enabled': true,
      'year': 2026,
      'phase': 'voting',
      'can_vote': true,
      'categories': [_cat('ballon_dor', 'Ballon d’or')],
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ceremonyStateProvider.overrideWith((ref) async => state),
          ceremonyRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: SeasonCeremonyPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('VOTER'), findsOneWidget);
    await tester.tap(find.text('VOTER'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bruno'));
    await tester.pump();
    await tester.tap(find.text('VALIDER'));
    await tester.pumpAndSettle();
    expect(repo.votes, {'ballon_dor': 'b'});
    expect(find.text('TU AS VOTÉ !'), findsOneWidget);
  });

  testWidgets('relecture de l’état : le vote en cours ne repart pas de zéro', (
    tester,
  ) async {
    final state = CeremonyState.fromJson({
      'enabled': true,
      'year': 2026,
      'phase': 'voting',
      'can_vote': true,
      'categories': [_cat('ballon_dor', 'Ballon d’or')],
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ceremonyStateProvider.overrideWith((ref) async => state),
          ceremonyRepositoryProvider.overrideWithValue(_FakeRepo()),
        ],
        child: const MaterialApp(home: SeasonCeremonyPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('VOTER'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bruno'));
    await tester.pump();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SeasonCeremonyPage)),
    );
    container.invalidate(ceremonyStateProvider);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('VOTER'), findsNothing);
    expect(find.text('VALIDER'), findsOneWidget);
    // Le choix (Bruno) est gardé : « VALIDER » reste actif.
    final valider = find.ancestor(
      of: find.text('VALIDER'),
      matching: find.byType(InkWell),
    );
    expect(tester.widget<InkWell>(valider.first).onTap, isNotNull);
  });

  testWidgets('une catégorie supprimée pendant le vote ne casse pas la page', (
    tester,
  ) async {
    CeremonyState state(List<Map<String, dynamic>> categories) =>
        CeremonyState.fromJson({
          'enabled': true,
          'year': 2026,
          'phase': 'voting',
          'can_vote': true,
          'categories': categories,
        });
    var current = state([
      _cat('ballon_dor', 'Ballon d’or'),
      _cat('espoir', 'Meilleur espoir'),
      _cat('but', 'But de l’année'),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ceremonyStateProvider.overrideWith((ref) async => current),
          ceremonyRepositoryProvider.overrideWithValue(_FakeRepo()),
        ],
        child: const MaterialApp(home: SeasonCeremonyPage()),
      ),
    );
    await tester.pumpAndSettle();
    // Le nom du bouton n'est annoncé qu'une fois aux lecteurs d'écran.
    expect(find.bySemanticsLabel('VOTER'), findsOneWidget);
    await tester.tap(find.text('VOTER'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Passer cette catégorie'));
      await tester.pumpAndSettle();
    }
    expect(find.text('BUT DE L’ANNÉE'), findsOneWidget);

    current = state([_cat('ballon_dor', 'Ballon d’or')]);
    ProviderScope.containerOf(tester.element(find.byType(SeasonCeremonyPage)))
        .invalidate(ceremonyStateProvider);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('AUCUN VOTE'), findsOneWidget);
  });

  testWidgets('cérémonie fermée : message', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ceremonyStateProvider.overrideWith(
            (ref) async => const CeremonyState.off(),
          ),
        ],
        child: const MaterialApp(home: SeasonCeremonyPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Pas de cérémonie'), findsOneWidget);
  });
}
