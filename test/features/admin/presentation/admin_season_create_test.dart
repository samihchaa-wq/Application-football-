import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/admin_page.dart';

import '../../../core/nuit/gestes_nuit.dart';

/// Créer une saison depuis l'administration : le nom proposé ne reprend jamais
/// une saison existante, un nom vide ou un refus du serveur ne change rien, et
/// une création réussie envoie vers l'effectif.
void main() {
  late _FakeAdminRepository repository;

  setUp(() {
    repository = _FakeAdminRepository()
      ..seasons = const [
        AdminSeasonItem(id: 's-1', name: '2030-2031', status: 'archived'),
      ];
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const AdminSeasonPage()),
        GoRoute(path: '/players', builder: (_, __) => const Text('effectif')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer une saison'));
    await tester.pumpAndSettle();
  }

  testWidgets('le nom proposé passe après la dernière saison existante',
      (tester) async {
    await pump(tester);
    expect(find.text('Nouvelle saison'), findsOneWidget);
    expect(ecrit(tester, 'Nom de la saison'), '2031-2032');
  });

  testWidgets('annuler ne crée rien', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(repository.created, isEmpty);
    expect(find.text('Nouvelle saison'), findsNothing);
  });

  testWidgets('un nom vide ne crée rien', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(bouton('Créer la saison'));
    await tester.pumpAndSettle();
    expect(repository.created, isEmpty);
    expect(find.text('Donne un nom à la saison.'), findsOneWidget);
  });

  testWidgets('création réussie : une seule fois, puis l’effectif',
      (tester) async {
    await pump(tester);
    await tester.tap(bouton('Créer la saison'));
    await tester.pumpAndSettle();
    expect(repository.created, ['2031-2032']);
    expect(find.text('effectif'), findsOneWidget);
  });

  testWidgets('ouverte depuis un ajout en cours, elle y ramène',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Object? answer;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, __) => Scaffold(
            body: TextButton(
              onPressed: () async => answer = await context.push('/season'),
              child: const Text('formulaire'),
            ),
          ),
        ),
        GoRoute(
          path: '/season',
          builder: (_, __) => const AdminSeasonPage(resumesEntry: true),
        ),
        GoRoute(path: '/players', builder: (_, __) => const Text('effectif')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('formulaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer une saison'));
    await tester.pumpAndSettle();
    await tester.tap(bouton('Créer la saison'));
    await tester.pumpAndSettle();

    expect(answer, true);
    expect(find.text('formulaire'), findsOneWidget);
    expect(find.text('effectif'), findsNothing);
    expect(find.textContaining('Tu peux terminer ton ajout'), findsOneWidget);
  });

  testWidgets('refus du serveur : message affiché, pas de redirection',
      (tester) async {
    repository.failCreate = true;
    await pump(tester);
    await tester.tap(bouton('Créer la saison'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('effectif'), findsNothing);
    expect(find.text('Créer une saison'), findsOneWidget);
  });
}

class _FakeAdminRepository implements AdminRepository {
  List<AdminSeasonItem> seasons = const [];
  final created = <String>[];
  bool failCreate = false;

  @override
  Future<AdminDashboardData> fetchDashboard() async => AdminDashboardData(
        profiles: const [],
        seasons: seasons,
        openSeasonId: null,
      );

  @override
  Future<String> createSeason(String name) async {
    if (failCreate) throw StateError('refus du serveur');
    created.add(name.trim());
    return 's-new';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
