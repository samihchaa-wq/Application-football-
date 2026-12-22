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
