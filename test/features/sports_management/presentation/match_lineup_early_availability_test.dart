import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/presentation/match_lineup_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Avant J-6, la fiche d'un match n'affiche que l'onglet Info, sauf si un
/// admin a déjà ouvert les disponibilités : les joueurs doivent alors voir
/// Effectif, Compo et Prono dès la demande « Es-tu disponible ? ».
void main() {
  final kickoffAt = DateTime.now().add(const Duration(days: 10));

  testWidgets('dix jours avant, sans ouverture anticipée : Info seul',
      (tester) async {
    await _pump(tester, kickoffAt: kickoffAt, availabilityOpensAt: null);

    expect(find.text('Info'), findsOneWidget);
    expect(find.text('Effectif'), findsNothing);
    expect(find.text('Compo'), findsNothing);
    expect(find.text('Prono'), findsNothing);
  });

  testWidgets('dix jours avant, disponibilités ouvertes : onglets complets',
      (tester) async {
    await _pump(
      tester,
      kickoffAt: kickoffAt,
      availabilityOpensAt: DateTime.now().subtract(const Duration(hours: 1)),
    );

    expect(find.text('Info'), findsOneWidget);
    expect(find.text('Effectif'), findsOneWidget);
    expect(find.text('Compo'), findsOneWidget);
    expect(find.text('Prono'), findsOneWidget);
  });

  testWidgets('pronostics coupés par le club : pas d’onglet Prono',
      (tester) async {
    await _pump(
      tester,
      kickoffAt: kickoffAt,
      availabilityOpensAt: DateTime.now().subtract(const Duration(hours: 1)),
      predictions: false,
    );

    expect(find.text('Compo'), findsOneWidget);
    expect(find.text('Prono'), findsNothing);
  });

  testWidgets('dix jours avant, ouverture prévue plus tard : Info seul',
      (tester) async {
    await _pump(
      tester,
      kickoffAt: kickoffAt,
      availabilityOpensAt: DateTime.now().add(const Duration(days: 1)),
    );

    expect(find.text('Info'), findsOneWidget);
    expect(find.text('Effectif'), findsNothing);
  });

  testWidgets(
      'depuis le calendrier, des disponibilités ouvertes : fiche complète',
      (tester) async {
    await _pump(
      tester,
      kickoffAt: kickoffAt,
      availabilityOpensAt: DateTime.now().subtract(const Duration(hours: 1)),
      location: '/matches/match-1/lineup?section=info&infoOnly=true',
    );

    expect(find.text('Effectif'), findsOneWidget);
    expect(find.text('Prono'), findsOneWidget);
  });

  testWidgets('depuis le calendrier, sans ouverture anticipée : fiche réduite',
      (tester) async {
    await _pump(
      tester,
      kickoffAt: kickoffAt,
      availabilityOpensAt: null,
      location: '/matches/match-1/lineup?section=info&infoOnly=true',
    );

    expect(find.text('Effectif'), findsNothing);
    expect(find.text('Prono'), findsNothing);
  });

  group('nouveau design', () {
    setUp(() => NouveauDesign.regle(actif: true));
    tearDown(() => NouveauDesign.regle(actif: false));

    testWidgets('trop tôt : Info seul, sans onglets, et la date d’ouverture',
        (tester) async {
      await _pump(tester, kickoffAt: kickoffAt, availabilityOpensAt: null);
      expect(find.text('Match'), findsOneWidget);
      expect(find.text('Rendez-vous'), findsOneWidget);
      expect(find.text('Info'), findsNothing);
      expect(find.text('Effectif'), findsNothing);
      expect(find.textContaining('Ouverture le '), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('disponibilités ouvertes : les onglets', (tester) async {
      await _pump(
        tester,
        kickoffAt: kickoffAt,
        availabilityOpensAt: DateTime.now().subtract(const Duration(hours: 1)),
      );
      for (final t in ['Info', 'Effectif', 'Compo', 'Prono']) {
        expect(find.text(t), findsOneWidget);
      }
      expect(find.textContaining('Ouverture le '), findsNothing);
      expect(
        find.text('Aucune rencontre passée contre cet adversaire.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required DateTime kickoffAt,
  required DateTime? availabilityOpensAt,
  String location = '/matches/match-1/lineup?section=info',
  bool predictions = true,
}) async {
  tester.view
    ..physicalSize = const Size(1170, 2532)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/matches/:id/lineup',
        builder: (context, state) => const MatchLineupPage(matchId: 'match-1'),
      ),
    ],
  );
  final info = MatchInfo(
    kickoffAt: kickoffAt,
    address: null,
    lastEncounters: const [],
    matchType: 'amical',
    availabilityOpensAt: availabilityOpensAt,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sportsManagementEnabledProvider.overrideWithValue(true),
        isAdminViewProvider.overrideWithValue(false),
        myMatchAvailabilityProvider('match-1')
            .overrideWith((ref) async => null),
        clubModulesProvider.overrideWith(
          (ref) async => predictions
              ? const ClubModules.allEnabled()
              : const ClubModules.allDisabled(),
        ),
        matchInfoProvider('match-1').overrideWith((ref) async => info),
        matchDetailedInfoProvider('match-1').overrideWith((ref) async => info),
        upcomingMatchFixtureProvider('match-1').overrideWith(
          (ref) async => null,
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
