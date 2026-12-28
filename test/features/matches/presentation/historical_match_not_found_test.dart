import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/historical_match_detail_repository.dart';
import 'package:petit_filet/features/matches/data/history_entry_repository.dart';
import 'package:petit_filet/features/matches/presentation/historical_match_detail_page.dart';

import '../../../core/nuit/gestes_nuit.dart';

class _FakeHistory implements HistoryEntryRepository {
  _FakeHistory(this.answer);

  final Future<bool> answer;

  @override
  Future<bool> deleteMatch(String matchId) => answer;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _archive = HistoricalMatchResult(
  id: 'h-1',
  date: DateTime(2020, 5, 3),
  opponentName: 'FC Ancien',
  ownScore: 2,
  opponentScore: 1,
  isHome: true,
);

/// Audit point 24 : une archive introuvable ne propose pas « Supprimer ».
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required List<HistoricalMatchResult> archives,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isAdminViewProvider.overrideWithValue(true),
          allHistoricalMatchesProvider.overrideWith(
            (ref) => Stream.value(archives),
          ),
          historicalMatchDetailProvider('h-1').overrideWith((ref) async {
            return null;
          }),
        ],
        child: const MaterialApp(
          home: HistoricalMatchDetailPage(matchId: 'h-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('archive introuvable : message seul, pas de bouton Supprimer',
      (tester) async {
    await pump(tester, archives: const []);

    expect(find.text('Match introuvable'), findsOneWidget);
    expect(find.byKey(const Key('historical-match-delete')), findsNothing);
  });

  testWidgets('archive présente : l’administrateur garde Supprimer',
      (tester) async {
    await pump(
      tester,
      archives: [_archive],
    );

    expect(find.text('Match introuvable'), findsNothing);
    expect(find.byKey(const Key('historical-match-delete')), findsOneWidget);
  });

  // Réseau lent : on confirme la suppression, puis on quitte la page avant la
  // réponse du serveur.
  testWidgets('page quittée pendant la suppression : bon message, page gardée',
      (tester) async {
    final answer = Completer<bool>();
    var reads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isAdminViewProvider.overrideWithValue(true),
          allHistoricalMatchesProvider.overrideWith((ref) {
            reads += 1;
            return Stream.value([_archive]);
          }),
          historicalMatchDetailProvider('h-1').overrideWith((ref) async {
            return null;
          }),
          historyEntryRepositoryProvider
              .overrideWithValue(_FakeHistory(answer.future)),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(allHistoricalMatchesProvider);
              return const _Behind(
                child:
                    _Behind(child: HistoricalMatchDetailPage(matchId: 'h-1')),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('historical-match-delete')));
    await tester.pumpAndSettle();
    await tester.tap(bouton('Supprimer le match').last);
    await tester.pumpAndSettle();

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(HistoricalMatchDetailPage), findsNothing);
    final before = reads;
    answer.complete(true);
    await tester.pumpAndSettle();

    expect(find.text('Match retiré de l’historique.'), findsOneWidget);
    expect(reads, before + 1, reason: 'les archives sont relues');
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isTrue,
      reason: 'la page du dessous reste ouverte',
    );
  });
}

class _Behind extends StatelessWidget {
  const _Behind({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => child),
          ),
          child: const Text('Ouvrir'),
        ),
      );
}
