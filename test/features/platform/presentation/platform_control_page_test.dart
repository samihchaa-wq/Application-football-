import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/platform/data/platform_billing_repository.dart';
import 'package:petit_filet/features/platform/data/platform_repository.dart';
import 'package:petit_filet/features/platform/data/platform_services_repository.dart';
import 'package:petit_filet/features/platform/domain/platform_services.dart';
import 'package:petit_filet/features/platform/domain/platform_snapshot.dart';
import 'package:petit_filet/features/platform/presentation/platform_control_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

final _snapshot = PlatformSnapshot(
  fetchedAt: DateTime.utc(2026, 11, 16),
  teams: const [
    PlatformTeam(id: 'a', name: 'Équipe Alpha', status: 'active', members: 12),
    PlatformTeam(
      id: 'b',
      name: 'Équipe Beta',
      status: 'suspended',
      members: 10,
    ),
  ],
);

final _now = DateTime.now().toUtc();

final _rich = PlatformSnapshot(
  fetchedAt: _now,
  teams: [
    PlatformTeam(
      id: 'trial',
      name: 'FC Essai',
      status: 'active',
      subscriptionStatus: 'trialing',
      createdAt: _now.subtract(const Duration(days: 25)),
      trialEndsAt: _now.add(const Duration(days: 5)),
      nextDueAt: _now.add(const Duration(days: 5)),
      members: 22,
      players: 18,
      visitsPerDay: 6.5,
      visits30d: 160,
      people7d: 15,
      lastVisitOn: _now,
      basePriceCents: 7900,
      amountDueCents: 7505,
    ),
    PlatformTeam(
      id: 'paid',
      name: 'AS Abonnée',
      status: 'active',
      subscriptionStatus: 'active',
      createdAt: _now.subtract(const Duration(days: 400)),
      currentPeriodEnd: _now.add(const Duration(days: 200)),
      nextDueAt: _now.add(const Duration(days: 200)),
      members: 30,
      players: 25,
      visitsPerDay: 2.1,
      people7d: 9,
      lastVisitOn: _now.subtract(const Duration(days: 20)),
      basePriceCents: 7900,
      amountDueCents: 7110,
      paidCents: 7900,
    ),
  ],
  totals: const PlatformTotals(
    clubs: 2,
    trialing: 1,
    paying: 1,
    suspended: 0,
    new30d: 1,
    trialsEnding7d: 1,
    due30d: 1,
    due30dCents: 7505,
    expected12mCents: 14615,
    members: 52,
    players: 43,
    visitsToday: 12,
    people7d: 24,
    collectedTotalCents: 7900,
    collectedYearCents: 7900,
    toDelete90d: 0,
  ),
  dailyVisits: [
    for (var i = 29; i >= 0; i--)
      PlatformDailyVisits(_now.subtract(Duration(days: i)), i % 7),
  ],
);

void main() {
  Future<void> open(
    WidgetTester tester, {
    double width = 390,
    Future<PlatformSnapshot> Function()? fetch,
    _Controller? controller,
    double textScale = 1,
    _FakeBilling? fake,
    Future<PlatformServices> Function()? services,
  }) async {
    final billing = fake ?? _FakeBilling();
    tester.view.physicalSize = Size(width, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => controller ?? _Controller(),
          ),
          platformSnapshotProvider.overrideWith(
            (ref) => (fetch ?? () async => _snapshot)(),
          ),
          platformServicesProvider.overrideWith(
            (ref) => (services ??
                () async => throw StateError('services indisponibles'))(),
          ),
          platformBillingRepositoryProvider.overrideWithValue(
            billing.repository,
          ),
          invoiceRepositoryProvider.overrideWithValue(billing.invoices),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const PlatformControlPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in [390.0, 1280.0]) {
    testWidgets('responsive console at $width pixels with missing metrics', (
      tester,
    ) async {
      await open(tester, width: width);
      expect(find.text('Poste de contrôle'), findsOneWidget);
      // On agit depuis « À faire » (alertes) : plus de mention de lecture
      // seule sur l'accueil.
      expect(find.text('Lecture seule'), findsNothing);
      expect(find.byKey(const Key('platform-alerts')), findsOneWidget);
      expect(
        width < 1000 ? find.byType(NavigationBar) : find.byType(NavigationRail),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'search, status filter and team detail work without switching identity',
    (tester) async {
      await open(tester);
      await tester.tap(find.byIcon(Icons.groups_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Équipe Alpha'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('platform-club-search')),
        'Beta',
      );
      await tester.pump();
      expect(find.text('Équipe Alpha'), findsNothing);
      await tester.tap(find.byKey(const Key('platform-filter-paying')));
      await tester.pump();
      expect(
        find.text('Aucun club ne correspond à cette recherche.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('platform-filter-all')));
      await tester.pump();
      await tester.tap(find.text('Équipe Beta'));
      await tester.pumpAndSettle();
      expect(find.text('Fiche club'), findsOneWidget);
      expect(find.text('Suspendu'), findsOneWidget);
      expect(find.text('Fin de l’année payée'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('the operator records an offline payment from a team page', (
    tester,
  ) async {
    final billing = _FakeBilling();
    await open(tester, width: 1280, fake: billing);
    await tester.tap(find.byIcon(Icons.groups_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Équipe Beta'));
    await tester.pumpAndSettle();
    expect(find.text('Lecture seule'), findsNothing);
    expect(find.text('Suspendue automatiquement pour impayé'), findsOneWidget);
    expect(find.text('Aucun paiement noté pour cette équipe.'), findsOneWidget);

    await tester
        .ensureVisible(find.byKey(const Key('platform-record-payment')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('platform-record-payment')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('platform-payment-amount')))
          .controller!
          .text,
      '79',
    );
    await tester.enterText(
      find.byKey(const Key('platform-payment-amount')),
      'abc',
    );
    await tester.tap(find.byKey(const Key('platform-payment-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Montant illisible'), findsOneWidget);
    expect(billing.recorded, isEmpty);

    await tester.enterText(
      find.byKey(const Key('platform-payment-amount')),
      '79,00',
    );
    await tester.tap(find.byKey(const Key('platform-payment-save')));
    await tester.pumpAndSettle();
    expect(billing.recorded.single['p_club_id'], 'b');
    expect(billing.recorded.single['p_amount_cents'], 7900);
    expect(billing.recorded.single['p_method'], 'virement');
    expect(find.textContaining('L’équipe a retrouvé l’accès.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the operator gives free months with a reason', (tester) async {
    final billing = _FakeBilling();
    await open(tester, width: 1280, fake: billing);
    await tester.tap(find.byIcon(Icons.groups_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Équipe Beta'));
    await tester.pumpAndSettle();

    final grant = find.byKey(const Key('platform-grant-period'));
    await tester.ensureVisible(grant);
    await tester.tap(grant);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('platform-grant-3-0')));
    await tester.tap(find.byKey(const Key('platform-grant-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Indique un motif'), findsOneWidget);
    expect(billing.calls, isEmpty);

    await tester.enterText(
      find.byKey(const Key('platform-grant-reason')),
      'Club pilote',
    );
    await tester.tap(find.byKey(const Key('platform-grant-save')));
    await tester.pumpAndSettle();
    expect(billing.calls.single, {
      'name': 'platform_grant_free_period',
      'p_club_id': 'b',
      'p_months': 3,
      'p_days': 0,
      'p_reason': 'Club pilote',
    });
    expect(find.textContaining('Période offerte jusqu’au'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a payment alert is shown and can be marked as handled', (
    tester,
  ) async {
    final billing = _FakeBilling();
    await open(tester, width: 1280, fake: billing);
    expect(find.textContaining('Contestation de carte · Équipe Beta'),
        findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('platform-alert-resolve-alert-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('platform-alert-resolve-confirm')));
    await tester.pumpAndSettle();
    expect(billing.alerts, isEmpty);
    expect(find.text('Rien à traiter côté paiements'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the cash tab shows totals, fees and the ledger', (
    tester,
  ) async {
    final billing = _FakeBilling();
    await open(tester, width: 1280, fake: billing);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cockpit-more-cash')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('platform-cash')), findsOneWidget);
    expect(find.text('79\u00a0€'), findsWidgets);
    expect(find.text('Frais Stripe'), findsOneWidget);
    expect(find.text('77,64\u00a0€'), findsOneWidget);
    expect(find.textContaining('facture PF-2026-0001'), findsOneWidget);
    expect(find.text('offert'), findsOneWidget);
    expect(find.byKey(const Key('platform-cash-export')), findsOneWidget);

    await tester.tap(find.byKey(const Key('platform-cash-previous')));
    await tester.pumpAndSettle();
    expect(
      billing.calls.where((call) => call['name'] == 'platform_ledger').length,
      2,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('settings offer the two-factor setup', (tester) async {
    await open(tester, width: 1280);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cockpit-more-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('platform-two-factor')), findsOneWidget);
    expect(find.text('Double authentification'), findsOneWidget);
  });

  testWidgets('settings change the offer and warn about published terms', (
    tester,
  ) async {
    final billing = _FakeBilling();
    await open(tester, width: 1280, fake: billing);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cockpit-more-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Supervision technique'.toUpperCase()), findsNothing);

    await tester.tap(find.byKey(const Key('platform-offer-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('platform-offer-trial')), '90');
    await tester.tap(find.byKey(const Key('platform-offer-save')));
    await tester.pumpAndSettle();
    expect(
      billing.calls.firstWhere((call) =>
          call['name'] == 'platform_save_billing_settings')['p_trial_days'],
      90,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('nouveau design', () {
    setUp(() => NouveauDesign.regle(actif: true));
    tearDown(() => NouveauDesign.regle(actif: false));

    Future<void> touche(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> rubrique(WidgetTester tester, String nom) => touche(
          tester,
          find.descendant(of: find.byType(NuitMenu), matching: find.text(nom)),
        );

    testWidgets('un montant illisible se dit sous le champ, puis part', (
      tester,
    ) async {
      final billing = _FakeBilling();
      await open(tester, fake: billing);
      await rubrique(tester, 'Clubs');
      await touche(tester, find.text('Équipe Beta'));
      expect(find.text('Suspendu pour impayé'), findsOneWidget);
      await touche(tester, find.byKey(const Key('platform-record-payment')));
      final montant = find.byKey(const Key('platform-payment-amount'));
      await tester.enterText(montant, 'abc');
      await touche(tester, find.byKey(const Key('platform-payment-save')));
      expect(
        find.text('Écris un montant, par exemple 79 ou 79,50.'),
        findsOneWidget,
      );
      expect(billing.recorded, isEmpty);

      await tester.enterText(montant, '79,00');
      await touche(tester, find.byKey(const Key('platform-payment-save')));
      expect(billing.recorded.single['p_club_id'], 'b');
      expect(billing.recorded.single['p_amount_cents'], 7900);
      expect(billing.recorded.single['p_method'], 'virement');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('offrir une période demande un motif', (tester) async {
      final billing = _FakeBilling();
      await open(tester, fake: billing);
      await rubrique(tester, 'Clubs');
      await touche(tester, find.text('Équipe Beta'));
      await touche(tester, find.byKey(const Key('platform-grant-period')));
      await touche(tester, find.text('3 mois'));
      await touche(tester, find.byKey(const Key('platform-grant-save')));
      expect(find.text('Écris un motif.'), findsOneWidget);
      expect(billing.calls, isEmpty);
      await tester.enterText(
        find.byKey(const Key('platform-grant-reason')),
        'Club pilote',
      );
      await touche(tester, find.byKey(const Key('platform-grant-save')));
      expect(billing.calls.single['p_months'], 3);
      expect(billing.calls.single['p_reason'], 'Club pilote');
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('la caisse compte le mois et les réglages gardent l’offre', (
      tester,
    ) async {
      final billing = _FakeBilling();
      await open(tester, fake: billing);
      await rubrique(tester, 'Plus');
      await touche(tester, find.text('Caisse'));
      expect(find.text('Frais de carte'), findsOneWidget);
      expect(find.text('77,64\u00a0€'), findsOneWidget);
      expect(find.text('Offert'), findsOneWidget);
      await rubrique(tester, 'Plus');
      await touche(tester, find.text('Réglages'));
      await touche(tester, find.byKey(const Key('platform-offer-edit')));
      final essai = find.byKey(const Key('platform-offer-trial'));
      await tester.enterText(essai, '900');
      await touche(tester, find.byKey(const Key('platform-offer-save')));
      expect(find.text('Entre 0 et 365 jours.'), findsOneWidget);
      await tester.enterText(essai, '90');
      await touche(tester, find.byKey(const Key('platform-offer-save')));
      expect(
        billing.calls.lastWhere(
          (c) => c['name'] == 'platform_save_billing_settings',
        )['p_trial_days'],
        90,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('un compte refusé ne voit aucune donnée', (tester) async {
      await open(
        tester,
        fetch: () async => throw const PlatformAccessDenied(),
      );
      expect(find.byType(NuitMenu), findsNothing);
      expect(find.textContaining('Équipe'), findsNothing);
    });

    for (final (largeur, texte) in [(320.0, 2.0), (1280.0, 1.0)]) {
      testWidgets('rien ne déborde à $largeur points, texte ×$texte', (
        tester,
      ) async {
        await open(
          tester,
          width: largeur,
          textScale: texte,
          fetch: () async => _rich,
        );
        for (final nom in ['Services', 'Clubs', 'Risques', 'Plus']) {
          await rubrique(tester, nom);
          expect(tester.takeException(), isNull, reason: nom);
        }
        await rubrique(tester, 'Clubs');
        await touche(tester, find.text('AS Abonnée'));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  testWidgets('refresh after revocation removes previously visible team data', (
    tester,
  ) async {
    var revoked = false;
    await open(
      tester,
      fetch: () async {
        if (revoked) throw const PlatformAccessDenied();
        return _snapshot;
      },
    );
    await tester.tap(find.byIcon(Icons.groups_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Équipe Alpha'), findsOneWidget);
    revoked = true;
    await tester.tap(find.byTooltip('Actualiser les données'));
    await tester.pumpAndSettle();
    expect(find.text('Accès gestionnaire requis'), findsOneWidget);
    expect(find.text('Équipe Alpha'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // Audit point 30 : un compte refusé ne voit pas les rubriques.
  for (final width in [390.0, 1280.0]) {
    testWidgets('a refused account sees no sections at $width pixels', (
      tester,
    ) async {
      await open(
        tester,
        width: width,
        fetch: () async => throw const PlatformAccessDenied(),
      );
      expect(find.text('Accès gestionnaire requis'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Caisse'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('revoked access hides the sections after a refresh', (
    tester,
  ) async {
    var revoked = false;
    await open(
      tester,
      fetch: () async {
        if (revoked) throw const PlatformAccessDenied();
        return _snapshot;
      },
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    revoked = true;
    await tester.tap(find.byTooltip('Actualiser les données'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('network failure never displays raw errors or sample metrics', (
    tester,
  ) async {
    await open(tester, fetch: () async => throw StateError('private detail'));
    expect(find.text('Données indisponibles'), findsOneWidget);
    expect(find.textContaining('private detail'), findsNothing);
    expect(find.text('Équipe Alpha'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('large text remains usable on a narrow phone', (tester) async {
    await open(tester, width: 360, textScale: 1.5);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'operator home returns to overview without requiring a team calendar',
      (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.groups_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('platform-club-search')), findsOneWidget);
    await tester.tap(find.byKey(const Key('platform-home-button')));
    await tester.pumpAndSettle();
    expect(find.text('À traiter'), findsOneWidget);
    expect(find.byKey(const Key('platform-club-search')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('signing out hides a loaded privileged snapshot immediately',
      (tester) async {
    final controller = _Controller();
    await open(tester, controller: controller);
    await tester.tap(find.byIcon(Icons.groups_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Équipe Alpha'), findsOneWidget);
    controller.signedOutForTest();
    await tester.pump();
    expect(find.text('Équipe Alpha'), findsNothing);
    expect(find.text('Vérification de l’accès…'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('background hides private data and resume rechecks access',
      (tester) async {
    var revoked = false;
    await open(tester, fetch: () async {
      if (revoked) throw const PlatformAccessDenied();
      return _snapshot;
    });
    await tester.tap(find.byIcon(Icons.groups_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Équipe Alpha'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(find.text('Équipe Alpha'), findsNothing);
    revoked = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Accès gestionnaire requis'), findsOneWidget);
    expect(find.text('Équipe Alpha'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // Le gestionnaire part copier la référence du virement dans une autre
  // fenêtre, puis revient.
  Future<void> leaveAndComeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  for (final offline in [false, true]) {
    testWidgets(
        'un paiement noté après un tour dans une autre fenêtre est confirmé '
        '(${offline ? 'réseau coupé au retour' : 'réseau normal'})',
        (tester) async {
      final billing = _FakeBilling();
      var down = false;
      await open(tester, width: 1280, fake: billing, fetch: () async {
        if (down) throw StateError('réseau');
        return _snapshot;
      });
      await tester.tap(find.byIcon(Icons.groups_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Équipe Beta'));
      await tester.pumpAndSettle();
      final record = find.byKey(const Key('platform-record-payment'));
      await tester.ensureVisible(record);
      await tester.pumpAndSettle();
      await tester.tap(record);
      await tester.pumpAndSettle();
      down = offline;
      await leaveAndComeBack(tester);

      await tester.tap(find.byKey(const Key('platform-payment-save')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(billing.recorded, hasLength(1));
      expect(find.textContaining('Paiement noté.'), findsOneWidget);
      if (!offline) {
        expect(find.textContaining('· Virement'), findsOneWidget,
            reason: 'le paiement apparaît tout de suite dans la liste');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('la Caisse garde la période choisie quand on change de fenêtre',
      (tester) async {
    await open(tester, width: 1280);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cockpit-more-cash')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('platform-cash-previous')));
    await tester.pumpAndSettle();
    String period() => tester
        .widget<Text>(find.byKey(const Key('platform-cash-period')))
        .data!;
    final chosen = period();
    await leaveAndComeBack(tester);
    expect(period(), chosen);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('dashboard shows the health panel with a green verdict',
      (tester) async {
    final withHealth = PlatformSnapshot(
      fetchedAt: _now,
      teams: _rich.teams,
      totals: _rich.totals,
      health: PlatformHealth(
        checkedAt: _now,
        failedJobs: 0,
        failedPush: 0,
        sentPush: 3,
        databaseBytes: 63 * 1048576,
        storageBytes: 126 * 1048576,
        lastBackupAt: _now.subtract(const Duration(hours: 2)),
      ),
    );
    await open(tester, width: 1280, fetch: () async => withHealth);
    expect(find.text('Vert · tout va bien'), findsOneWidget);
    expect(find.text('63 Mo'), findsOneWidget);
    expect(find.text('126 Mo'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('health turns red when the last backup is too old',
      (tester) async {
    final old = PlatformSnapshot(
      fetchedAt: _now,
      teams: _rich.teams,
      health: PlatformHealth(
        checkedAt: _now,
        lastBackupAt: _now.subtract(const Duration(hours: 50)),
      ),
    );
    await open(tester, width: 1280, fetch: () async => old);
    expect(find.text('Rouge · à regarder'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('aucune sauvegarde trouvée : alerte rouge, pas de plantage',
      (tester) async {
    final none = PlatformSnapshot(
      fetchedAt: _now,
      teams: _rich.teams,
      health: PlatformHealth(checkedAt: _now),
    );
    await open(tester, width: 1280, fetch: () async => none);
    expect(tester.takeException(), isNull);
    expect(find.text('Rouge · à regarder'), findsOneWidget);
    expect(find.text('Aucune trouvée'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('dashboard keeps only what to handle, no monitoring figures',
      (tester) async {
    await open(tester, width: 1280, fetch: () async => _rich);
    expect(find.text('Encaissé cette année'), findsNothing);
    expect(find.text('Visites des 30 derniers jours'), findsNothing);
    expect(find.byKey(const Key('platform-todo-trials')), findsOneWidget);
    expect(find.byKey(const ValueKey('platform-due-trial')), findsOneWidget);
    expect(find.byKey(const Key('platform-todo-quiet')), findsNothing);
    expect(find.text('Les clubs les plus actifs'), findsNothing);

    // A to-do opens the matching filtered club list.
    await tester.ensureVisible(find.byKey(const Key('platform-todo-trials')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('platform-todo-trials')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('platform-team-trial')), findsOneWidget);
    expect(find.byKey(const ValueKey('platform-team-paid')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final width in [390.0, 1280.0]) {
    testWidgets('club list shows every column at $width pixels',
        (tester) async {
      await open(tester, width: width, fetch: () async => _rich);
      await tester.tap(find.byIcon(Icons.groups_outlined));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('platform-team-trial'));
      expect(row, findsOneWidget);
      String rowText() => tester
          .widgetList<Text>(
              find.descendant(of: row, matching: find.byType(Text)))
          .map((text) => text.data ?? '')
          .join(' | ');
      expect(rowText(), contains('18 joueurs'));
      expect(rowText(), contains('6,5'));
      expect(rowText(), contains('25 j'));
      expect(rowText(), contains('dans 5 j'));
      expect(rowText(), contains('75,05'));
      expect(rowText(), contains('Mois gratuit'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('sorting by visits puts the most active club first',
      (tester) async {
    await open(tester, width: 1280, fetch: () async => _rich);
    await tester.tap(find.byIcon(Icons.groups_outlined));
    await tester.pumpAndSettle();
    double top(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('platform-team-$id'))).dy;
    expect(top('trial'), lessThan(top('paid')),
        reason: 'nearest due date first');
    await tester.tap(find.byKey(const Key('platform-club-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trier : Effectif').last);
    await tester.pumpAndSettle();
    expect(top('paid'), lessThan(top('trial')), reason: '25 players before 18');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('club page details amount due and seniority', (tester) async {
    await open(tester, width: 1280, fetch: () async => _rich);
    await tester.tap(find.byIcon(Icons.groups_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('platform-team-paid')));
    await tester.pumpAndSettle();
    expect(find.text('Fiche club'), findsOneWidget);
    expect(find.textContaining('Tarif 79'), findsOneWidget);
    expect(find.textContaining('1 an et 1 mois'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  PlatformServices fakeServices() => PlatformServices(
        fetchedAt: DateTime.utc(2026, 12, 16, 12),
        reports: {
          'brevo': const ServiceReport(
            status: ServiceStatus.ok,
            data: {
              'sent_today': 12,
              'daily_limit': 300,
              'sent_14d': 21,
              'delivered_14d': 7,
              'hard_bounces_14d': 14,
            },
          ),
          'site': const ServiceReport(
            status: ServiceStatus.ok,
            data: {'http_status': 200, 'latency_ms': 120},
          ),
          'cloudflare': const ServiceReport(
            status: ServiceStatus.ok,
            data: {
              'zone_status': 'active',
              'certificate_expires_at': '2027-02-16T13:31:04Z',
              'dmarc_policy': 'none',
              'dmarc_checked': true,
            },
          ),
          'domain': const ServiceReport(
            status: ServiceStatus.ok,
            data: {'expires_at': '2027-11-18T11:43:30Z'},
          ),
          'stripe': const ServiceReport(
            status: ServiceStatus.ok,
            data: {'live': false, 'failed_payments': 0, 'pending_cents': 7352},
          ),
          'github': const ServiceReport(
            status: ServiceStatus.notConfigured,
            message: 'GitHub : clé non configurée',
          ),
          'gmail': const ServiceReport(
            status: ServiceStatus.notConfigured,
            message: 'Gmail : pas encore relié',
          ),
        },
      );

  testWidgets('home tiles show real service values and say what is not linked',
      (tester) async {
    await open(tester, services: () async => fakeServices());
    expect(find.text('12 / 300'), findsOneWidget);
    expect(find.text('En ligne'), findsOneWidget);
    expect(find.text('Test'), findsOneWidget);
    // GitHub n'a pas de clé : la tuile le dit, sans inventer de valeur.
    expect(find.text('Non relié'), findsOneWidget);
  });

  testWidgets('unreachable services show Indisponible, never sample values',
      (tester) async {
    await open(tester);
    expect(find.text('Indisponible'), findsWidgets);
    expect(find.text('12 / 300'), findsNothing);
  });

  testWidgets('services tab opens a service detail and goes back',
      (tester) async {
    await open(tester, services: () async => fakeServices());
    await tester.tap(find.byIcon(Icons.widgets_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cockpit-service-mail')));
    await tester.pumpAndSettle();
    expect(find.text('Rebonds durs (14 j)'), findsOneWidget);
    expect(find.text('14'), findsWidgets);
    await tester.tap(find.byKey(const Key('cockpit-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cockpit-service-mail')), findsOneWidget);
  });

  testWidgets('more tab offers the two-factor setup to the operator',
      (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    expect(find.text('Double authentification'), findsOneWidget);
    expect(find.byKey(const Key('cockpit-more-2fa')), findsOneWidget);
  });

  testWidgets('risks tab lists expiry dates and warns about DMARC',
      (tester) async {
    await open(tester, services: () async => fakeServices());
    await tester.tap(find.byIcon(Icons.warning_amber_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Certificat du site'), findsOneWidget);
    expect(find.textContaining('16/02/2027'), findsOneWidget);
    expect(find.textContaining('18/11/2027'), findsOneWidget);
    expect(find.text('none'), findsOneWidget);
  });
}

class _Controller extends AuthController {
  _Controller() : super(_Repository()) {
    state = const AuthState(
      isLoading: false,
      hasSession: true,
      needsClub: true,
    );
  }

  void signedOutForTest() => state = const AuthState(isLoading: false);
}

class _Repository implements AuthRepository {
  @override
  bool get hasSession => true;
  @override
  bool get currentUserHasNoClub => true;

  @override
  Future<bool> isPlatformOperator() async => false;
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) async =>
      null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBilling {
  final recorded = <Map<String, dynamic>>[];
  final calls = <Map<String, dynamic>>[];
  final alerts = <String>['alert-1'];

  late final repository = PlatformBillingRepository(rpc);
  late final invoices = InvoiceRepository(
    rpc: rpc,
    selectClubInvoices: () async => const [],
  );

  Future<dynamic> rpc(String name, Map<String, dynamic> params) async {
    if (name == 'platform_club_billing') {
      return {
        'base_price_cents': 7900,
        'suspension_on': '2026-11-01T00:00:00Z',
        'auto_suspended_at': recorded.isEmpty ? '2026-11-02T04:23:00Z' : null,
        'payments': [
          for (final payment in recorded)
            {
              'amount_cents': payment['p_amount_cents'],
              'method': payment['p_method'],
              'received_on': payment['p_received_on'],
              'period_end': '2027-11-18T10:00:00Z',
            },
        ],
      };
    }
    if (name == 'platform_record_manual_payment') {
      recorded.add(params);
      return {'period_end': '2027-11-18T10:00:00Z', 'reopened': true};
    }
    if (name == 'platform_payment_alerts') {
      return {
        'alerts': [
          for (final id in alerts)
            {
              'id': id,
              'kind': 'dispute',
              'club_name': 'Équipe Beta',
              'amount_cents': 7900,
              'message':
                  'Contestation de carte (paiement non reconnu) : perdue.',
            },
        ],
        'stripe': {'events_7d': 3, 'failures_7d': 0},
        'card_payments_7d': const [],
        'pending_invoices': 0,
        'pending_credit_notes': 0,
      };
    }
    if (name == 'platform_resolve_alert') {
      alerts.remove(params['p_alert_id']);
      return null;
    }
    calls.add({'name': name, ...params});
    if (name == 'platform_grant_free_period') {
      return {
        'kind': 'gift',
        'period_end': '2027-02-18T10:00:00Z',
        'reopened': true,
      };
    }
    if (name == 'platform_ledger') {
      return {
        'from': params['p_from'],
        'to': params['p_to'],
        'entries': [
          {
            'kind': 'payment',
            'id': 'p1',
            'day': '2026-11-10',
            'club_id': 'b',
            'club_name': 'Équipe Beta',
            'amount_cents': 7900,
            'method': 'carte',
            'fee_cents': 136,
            'refunded_cents': 0,
            'document_number': 'PF-2026-0001',
            'document_status': 'issued',
          },
          {
            'kind': 'gift',
            'id': 'g1',
            'day': '2026-11-11',
            'club_id': 'a',
            'club_name': 'Équipe Alpha',
            'amount_cents': 0,
            'label': 'Club pilote',
            'period_label': '3 mois offerts, jusqu’au 11/02/2027',
          },
        ],
        'totals': {
          'collected_cents': 7900,
          'refunded_cents': 0,
          'fees_cents': 136,
          'net_cents': 7764,
          'payments': 1,
          'refunds': 0,
          'gifts': 1,
          'by_method': {'carte': 7900},
        },
      };
    }
    if (name == 'platform_billing_settings' ||
        name == 'platform_save_billing_settings') {
      return {
        'base_price_cents': params['p_base_price_cents'] ?? 7900,
        'trial_days': params['p_trial_days'] ?? 30,
      };
    }
    if (name == 'platform_list_credit_notes' ||
        name == 'platform_list_invoices') {
      return const [];
    }
    if (name == 'platform_invoice_settings') {
      return {'ready': false};
    }
    throw StateError('unexpected $name');
  }
}
