import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';

/// Ouvre l'appli sur une page, dans son vrai cadre (barre de navigation).
Future<void> pumpShell(
  WidgetTester tester, {
  required Widget page,
  ClubModules modules = const ClubModules.allEnabled(),
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/accueil',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, state, shell) => AppShell(
          location: state.uri.toString(),
          navigationShell: shell,
        ),
        branches: [
          for (final path in ['/accueil', '/matches', '/stats'])
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: path,
                  builder: (_, __) => path == '/accueil'
                      ? Scaffold(body: page)
                      : Scaffold(body: Text('page $path')),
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
        clubModulesProvider.overrideWith((ref) async => modules),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // La barre est le seul chemin de l'accueil vers le calendrier : sans elle,
  // l'administrateur ne pourrait plus créer de match.
  for (final (screen, size, stats) in const [
    ('téléphone', Size(390, 844), 'Stats'),
    ('ordinateur', Size(1280, 800), 'Statistiques'),
  ]) {
    testWidgets('statistiques coupées, $screen : le calendrier reste ouvert',
        (tester) async {
      await pumpShell(
        tester,
        page: const Text('accueil'),
        modules: const ClubModules.allDisabled(),
        size: size,
      );
      expect(find.text('Accueil'), findsOneWidget);
      expect(find.text(stats), findsNothing);
      if (size.width > 1000) {
        expect(tester.getTopLeft(find.text('Accueil')).dy, lessThan(150));
      }
      await tester.tap(find.text('Calendrier'));
      await tester.pumpAndSettle();
      expect(find.text('page /matches'), findsOneWidget);
    });
  }

  // Téléphone tenu en largeur, avec le bandeau « Connexion perdue » en haut : il
  // reste 251 px, et le bouton « Statistiques » sortait de l'écran.
  testWidgets('téléphone en largeur et bandeau : le dernier bouton s’atteint',
      (tester) async {
    await pumpShell(
      tester,
      page: const Text('accueil'),
      size: const Size(667, 251),
    );
    expect(tester.takeException(), isNull);
    // Le menu commence toujours en haut.
    expect(tester.getTopLeft(find.byType(Image)).dy, lessThan(40));
    await tester.ensureVisible(find.text('Statistiques'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Statistiques'));
    await tester.pumpAndSettle();
    expect(find.text('page /stats'), findsOneWidget);
  });

  // Le menu posé à gauche de la page n'existait pas pour un lecteur d'écran :
  // la page lui faisait oublier tout ce qui est dessiné avant elle.
  for (final (screen, size, stats) in const [
    ('téléphone', Size(390, 844), 'Stats'),
    ('téléphone en largeur', Size(667, 375), 'Statistiques'),
    ('ordinateur', Size(1280, 800), 'Statistiques'),
  ]) {
    testWidgets('$screen : un lecteur d’écran trouve le menu et la page',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpShell(tester, page: const Text('ma page'), size: size);
      for (final label in ['Accueil', 'Calendrier', stats, 'ma page']) {
        expect(find.semantics.byLabel(label), findsOne, reason: label);
      }
      handle.dispose();
    });
  }

  // Le menu passe à gauche dès qu'il y a la place, et la page sait ce qu'il lui
  // reste.
  for (final (size, menu) in const [
    (Size(390, 844), 0.0),
    (Size(690, 900), 0.0),
    (Size(768, 1024), 88.0),
    (Size(1280, 800), 220.0),
  ]) {
    testWidgets('nouveau design, ${size.width} : le menu à sa place',
        (tester) async {
      NouveauDesign.regle(actif: true);
      addTearDown(() => NouveauDesign.regle(actif: false));
      final handle = tester.ensureSemantics();
      late Size place;
      await pumpShell(
        tester,
        page: Builder(
          builder: (context) {
            place = MediaQuery.sizeOf(context);
            return const Align(
              alignment: Alignment.topLeft,
              child: Text('ma page'),
            );
          },
        ),
        size: size,
      );
      expect(tester.getTopLeft(find.text('ma page')).dx, menu);
      expect(place.width, size.width - menu);
      for (final label in ['Accueil', 'Calendrier', 'Stats', 'ma page']) {
        expect(find.semantics.byLabel(label), findsOne, reason: label);
      }
      await tester.tap(find.text('Stats'));
      await tester.pumpAndSettle();
      expect(find.text('page /stats'), findsOneWidget);
      handle.dispose();
    });
  }

  // Sur le web, avec un lecteur d'écran, chaque élément de la page a son double
  // invisible. Si ouvrir une liste de suggestions déplace le double du champ,
  // le navigateur lui retire le clavier : on ne peut plus rien taper.
  testWidgets('ouvrir une liste de suggestions laisse le champ à sa place',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpShell(
      tester,
      page: Autocomplete<String>(
        optionsBuilder: (_) => const ['FC Un', 'FC Deux'],
      ),
    );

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
