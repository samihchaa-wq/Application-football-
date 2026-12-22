import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';

/// Sur le web, avec un lecteur d'écran, chaque élément de la page a son double
/// invisible. Si ouvrir une liste de suggestions déplace le double du champ, le
/// navigateur lui retire le clavier : on ne peut plus rien taper.
void main() {
  testWidgets('ouvrir une liste de suggestions laisse le champ à sa place',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();

    final router = GoRouter(
      initialLocation: '/admin/history',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, state, shell) => AppShell(
            location: state.uri.toString(),
            navigationShell: shell,
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/admin/history',
                  builder: (_, __) => Scaffold(
                    body: Autocomplete<String>(
                      optionsBuilder: (_) => const ['FC Un', 'FC Deux'],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myClubAccessProvider.overrideWith((ref) async => const ClubAccess()),
          clubModulesProvider
              .overrideWith((ref) async => const ClubModules.allEnabled()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    List<int> place() {
      final ids = <int>[];
      SemanticsNode? node = tester.getSemantics(find.byType(TextField));
      while (node != null) {
        ids.add(node.id);
        node = node.parent;
      }
      return ids;
    }

    final before = place();
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('FC Deux'), findsOneWidget);
    expect(place(), before);
    handle.dispose();
  });
}
