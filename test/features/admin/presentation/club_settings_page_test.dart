import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/admin/presentation/club_settings_page.dart';
import 'package:petit_filet/features/badges/data/badge_inbox_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_trophy_button.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeClubRepository repository;
  late int invoiceReads;

  setUp(() {
    repository = _FakeClubRepository();
    invoiceReads = 0;
    ClubRules.reset();
  });
  tearDown(() {
    ClubIdentity.reset();
    ClubRules.reset();
    AppTheme.resetClubColors();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(900, 3000),
    String? opened,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubModulesProvider.overrideWith(
            (ref) async => const ClubModules.allEnabled(),
          ),
          clubRepositoryProvider.overrideWithValue(repository),
          hasUnseenBadgeProvider.overrideWith((ref) => false),
          clubSubscriptionProvider.overrideWith(
            (ref) async => const ClubSubscription(
              state: ClubSubscriptionState.trialEnding,
              trialEndsAt: null,
              trialDaysLeft: 5,
              currentPeriodEnd: null,
              billablePlayers: 24,
              basePriceCents: 7900,
              yearlyAmountCents: 7900,
            ),
          ),
          clubInvoicesProvider.overrideWith((ref) async {
            invoiceReads++;
            return const [];
          }),
          clubCreditNotesProvider.overrideWith((ref) async => const []),
          clubStorageUsageProvider.overrideWith(
            (ref) async => const ClubStorageUsage(
              usedBytes: 50 * 1024 * 1024,
              quotaBytes: 200 * 1024 * 1024,
            ),
          ),
        ],
        child: MaterialApp(home: ClubSettingsPage(openSection: opened)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSection(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey('club-section-$key'));
    await tester.ensureVisible(finder);
    // On touche l'en-tête : le centre d'une section ouverte tombe sur une
    // de ses lignes (et basculait un interrupteur au passage).
    await tester.tapAt(tester.getTopLeft(finder) + const Offset(40, 24));
    await tester.pumpAndSettle();
  }

  /// Tape une valeur dans un petit champ numérique et valide au clavier.
  Future<void> enterNumber(WidgetTester tester, Key key, String text) async {
    final field = find.byKey(key);
    await tester.ensureVisible(field);
    await tester.enterText(
        find.descendant(of: field, matching: find.byType(TextField)), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  testWidgets('identité et maillots reste replié avant ouverture',
      (tester) async {
    await pumpPage(tester);
    expect(find.byKey(const Key('club-settings-name')), findsNothing);
    expect(find.byKey(const ValueKey('club-kits-entry')), findsNothing);
    await openSection(tester, 'identity');
    expect(find.byKey(const Key('club-settings-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('club-kits-entry')), findsOneWidget);
  });

  testWidgets('depuis la facture, les coordonnées sont déjà ouvertes',
      (tester) async {
    await pumpPage(tester, opened: 'contact');
    expect(find.byKey(const Key('club-contact-address')), findsOneWidget);
    expect(find.byKey(const Key('club-settings-name')), findsNothing);
  });

  testWidgets('la page montre le nom, le code et les fonctionnalités', (
    tester,
  ) async {
    await pumpPage(tester);
    await openSection(tester, 'identity');

    expect(find.widgetWithText(TextField, 'Nom du club'), findsOneWidget);
    await openSection(tester, 'members');
    expect(find.text('ABCDEFGH'), findsOneWidget);
    await openSection(tester, 'matches');
    await openSection(tester, 'predictions');
    await openSection(tester, 'rewards');
    await openSection(tester, 'live');
    for (final module in ClubModule.values) {
      expect(find.text(module.label), findsOneWidget);
    }
  });

  testWidgets('l’abonnement n’est plus dans les réglages, la saison oui', (
    tester,
  ) async {
    await pumpPage(tester);

    // L'abonnement a son propre écran, ouvert depuis Paramètres.
    expect(
        find.byKey(const ValueKey('club-section-subscription')), findsNothing);
    expect(find.byKey(const ValueKey('club-section-season')), findsNothing);
  });

  testWidgets('l’admin enregistre les coordonnées du club', (tester) async {
    repository.contact = const ClubContact(email: 'ancien@club.fr');
    await pumpPage(tester);

    await openSection(tester, 'contact');
    expect(find.text('ancien@club.fr'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('club-contact-email')),
      '  contact@fc-tests.fr ',
    );
    await tester.enterText(
      find.byKey(const Key('club-contact-phone')),
      '05 61 00 00 00',
    );
    await tester.enterText(
      find.byKey(const Key('club-contact-address')),
      '3 rue du Stade, 31000 Toulouse',
    );
    await tester.pump();
    final save = find.byKey(const Key('club-settings-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(repository.contact.email, 'contact@fc-tests.fr');
    expect(repository.contact.phone, '05 61 00 00 00');
    expect(repository.contact.postalAddress, '3 rue du Stade, 31000 Toulouse');
    expect(find.text('Réglages enregistrés.'), findsOneWidget);
  });

  testWidgets('l’adresse enregistrée relit les factures de l’écran d’avant',
      (tester) async {
    await pumpPage(tester, opened: 'contact');
    final previousPage =
        ProviderScope.containerOf(tester.element(find.byType(ClubSettingsPage)))
            .listen(clubInvoicesProvider, (_, __) {});
    addTearDown(previousPage.close);
    await tester.pumpAndSettle();
    expect(invoiceReads, 1);

    await tester.enterText(
      find.byKey(const Key('club-contact-address')),
      '3 rue du Stade, 31000 Toulouse',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('club-settings-save')));
    await tester.pumpAndSettle();
    expect(invoiceReads, 2);
  });

  testWidgets('la touche « Suivant » enchaîne les champs de contact', (
    tester,
  ) async {
    await pumpPage(tester);
    await openSection(tester, 'contact');

    TextInputAction? actionOf(String key) =>
        tester.widget<TextField>(find.byKey(Key(key))).textInputAction;

    expect(actionOf('club-contact-email'), TextInputAction.next);
    expect(actionOf('club-contact-phone'), TextInputAction.next);
    expect(actionOf('club-contact-address'), TextInputAction.next);
  });

  testWidgets('un e-mail de club invalide est refusé sans envoi', (
    tester,
  ) async {
    await pumpPage(tester);

    await openSection(tester, 'contact');
    await tester.enterText(
      find.byKey(const Key('club-contact-email')),
      'pas-un-mail',
    );
    await tester.pump();
    final save = find.byKey(const Key('club-settings-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(repository.contactUpdates, 0);
    expect(
      find.text('L’adresse e-mail du club n’est pas valide.'),
      findsOneWidget,
    );
  });

  testWidgets('désactiver une fonctionnalité l’enregistre côté serveur', (
    tester,
  ) async {
    await pumpPage(tester);

    await openSection(tester, 'matches');
    await tester.tap(find.byKey(const ValueKey('club-module-weather')));
    await tester.pumpAndSettle();

    expect(repository.modules['weather'], isFalse);
    final tile = tester.widget<PfSwitchTile>(
      find.byKey(const ValueKey('club-module-weather')),
    );
    expect(tile.value, isFalse);
  });

  testWidgets('le nom du club est enregistré', (tester) async {
    await pumpPage(tester);
    await openSection(tester, 'identity');

    await tester.enterText(
      find.byKey(const Key('club-settings-name')),
      'FC Renommé',
    );
    await tester.pump();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repository.club.name, 'FC Renommé');
    expect(find.text('Réglages enregistrés.'), findsOneWidget);
  });

  testWidgets('un seul bouton enregistre nom, adresse et coordonnées', (
    tester,
  ) async {
    await pumpPage(tester);
    // Rien de modifié : pas de bouton.
    expect(find.byKey(const Key('club-settings-save')), findsNothing);

    await openSection(tester, 'identity');
    await tester.enterText(
      find.byKey(const Key('club-settings-name')),
      'FC Renommé',
    );
    await openSection(tester, 'contact');
    await tester.enterText(
      find.byKey(const Key('club-contact-email')),
      'contact@fc-tests.fr',
    );
    await openSection(tester, 'matches');
    await tester.enterText(
      find.byKey(const Key('club-settings-home-address')),
      '12 avenue des Sports, Lille',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('club-settings-save')));
    await tester.pumpAndSettle();

    expect(repository.club.name, 'FC Renommé');
    expect(repository.contact.email, 'contact@fc-tests.fr');
    expect(repository.homeAddress, '12 avenue des Sports, Lille');
    expect(find.text('Réglages enregistrés.'), findsOneWidget);
    // Tout est enregistré : le bouton disparaît.
    expect(find.byKey(const Key('club-settings-save')), findsNothing);
  });

  testWidgets('un nom trop court est refusé sans appel au serveur', (
    tester,
  ) async {
    await pumpPage(tester);
    await openSection(tester, 'identity');

    await tester.enterText(find.byKey(const Key('club-settings-name')), 'X');
    await tester.pump();
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();

    expect(repository.identityUpdates, 0);
    expect(find.textContaining('entre 2 et 80'), findsOneWidget);
  });

  testWidgets('adresse du terrain propre au club et effaçable', (tester) async {
    repository.homeAddress = 'Rue du Stade, Toulouse';
    await pumpPage(tester);
    await openSection(tester, 'matches');

    final field = find.byKey(const Key('club-settings-home-address'));
    expect(
      tester.widget<TextField>(field).controller!.text,
      'Rue du Stade, Toulouse',
    );

    await tester.ensureVisible(field);
    await tester.enterText(field, '  12 avenue des Sports, Lille  ');
    await tester.pump();
    final save = find.byKey(const Key('club-settings-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.homeAddress, '12 avenue des Sports, Lille');

    await tester.enterText(field, '');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.homeAddress, isNull);
    expect(find.text('Réglages enregistrés.'), findsOneWidget);
  });

  testWidgets('à 320 px, « Convoqués par défaut » n’est pas coupé en deux',
      (tester) async {
    await pumpPage(tester, size: const Size(320, 3000));
    await openSection(tester, 'squad');
    final label = find.text('Convoqués par défaut');
    await tester.ensureVisible(label);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final width = tester.getSize(label).width;
    final text = tester.widget<Text>(label);
    for (final word in ['Convoqués', 'défaut']) {
      final painter = TextPainter(
        text: TextSpan(
          text: word,
          style: DefaultTextStyle.of(tester.element(label))
              .style
              .merge(text.style),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(painter.width, lessThanOrEqualTo(width + 0.5), reason: word);
      painter.dispose();
    }
    // Le champ numérique reste entièrement dans l'écran.
    final field = find.byKey(const Key('club-usual-squad-size-field'));
    expect(tester.getTopRight(field).dx, lessThanOrEqualTo(320));
  });

  testWidgets('le quota habituel est réglable de 1 à 30', (tester) async {
    await pumpPage(tester);
    await openSection(tester, 'squad');
    const key = Key('club-usual-squad-size-field');
    expect(find.widgetWithText(TextField, '14'), findsOneWidget);

    await enterNumber(tester, key, '15');
    expect(repository.usualSquadSize, 15);

    // Hors bornes : ramené au maximum.
    await enterNumber(tester, key, '99');
    expect(repository.usualSquadSize, 30);
  });

  testWidgets('changer le code demande confirmation puis affiche le nouveau', (
    tester,
  ) async {
    await pumpPage(tester);
    await openSection(tester, 'members');

    await tester.tap(find.text('Changer le code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ne fonctionneront plus'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Changer le code'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<SelectableText>(
            find.byKey(const Key('club-settings-invite-code')),
          )
          .data,
      'NEWCODE2',
    );
  });

  testWidgets('le bouton des badges disparaît quand le club les désactive', (
    tester,
  ) async {
    repository.modules['badges'] = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubModulesProvider.overrideWith((ref) => repository.fetchModules()),
          clubRepositoryProvider.overrideWithValue(repository),
          hasUnseenBadgeProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: Scaffold(body: BadgeTrophyButton())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets(
    'la page affiche les règles du club et enregistre un changement',
    (tester) async {
      await pumpPage(tester);

      await openSection(tester, 'predictions');
      expect(find.text('Fermeture des pronostics'), findsOneWidget);

      await enterNumber(
        tester,
        const ValueKey('club-rule-prediction_close_minutes-field'),
        '20',
      );

      expect(repository.ruleValues['prediction_close_minutes'], 20);
      expect(find.widgetWithText(TextField, '20'), findsOneWidget);
      expect(
        ClubRules.predictionCloseBeforeKickoff,
        const Duration(minutes: 20),
      );
    },
  );

  testWidgets('le mode de liste d’attente se choisit parmi trois options', (
    tester,
  ) async {
    repository.ruleValues['waitlist_mode'] = 0;
    await pumpPage(tester);
    await openSection(tester, 'squad');

    expect(find.text('Historique'), findsOneWidget);
    // Pas de compteur +/- pour ce réglage.
    expect(
      find.byKey(const ValueKey('club-rule-waitlist_mode-plus')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey('club-rule-waitlist_mode-select')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Par choix'), findsOneWidget);
    await tester.tap(find.text('Ordre d’arrivée').last);
    await tester.pumpAndSettle();

    expect(repository.ruleValues['waitlist_mode'], 1);
    expect(ClubRules.waitlistMode, WaitlistMode.arrivalOrder);
  });

  testWidgets('la priorité des +1 se règle indépendamment des modes', (
    tester,
  ) async {
    repository.ruleValues.addAll({
      'waitlist_mode': 0,
      'waitlist_priority_enabled': 1,
    });
    repository.templates['waitlist_priority_enabled'] = const ClubRule(
      key: 'waitlist_priority_enabled',
      label: 'Priorité des +1',
      description: 'Prendre en compte les crédits dans les convocations.',
      unit: 'bool',
      group: 'Liste d’attente',
      defaultValue: 1,
      min: 0,
      max: 1,
      value: 1,
    );
    await pumpPage(tester);
    await openSection(tester, 'squad');
    final toggle = find.byKey(
      const ValueKey('club-rule-waitlist_priority_enabled'),
    );
    expect(toggle, findsOneWidget);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(repository.ruleValues['waitlist_priority_enabled'], 0);
    expect(ClubRules.waitlistPriorityEnabled, isFalse);
    expect(ClubRules.waitlistMode, WaitlistMode.lastSeasonAttendance);
  });

  testWidgets('les +1 sont automatiques et les anciens créneaux sont masqués', (
    tester,
  ) async {
    repository.ruleValues.addAll({
      'waitlist_mode': 0,
      'waitlist_cutoff_days': 1,
      'waitlist_cutoff_hour': 12,
    });
    await pumpPage(tester);
    await openSection(tester, 'squad');

    expect(find.textContaining('Au coup d’envoi'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('club-info-rule-waitlist_mode')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Au coup d’envoi'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('club-rule-waitlist_cutoff_days')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('club-rule-waitlist_cutoff_hour')),
      findsNothing,
    );
    // Les trois règles de convocation restent disponibles.
    await tester.tap(find.text('Fermer'));
    expect(
      find.byKey(const ValueKey('club-rule-waitlist_mode-select')),
      findsOneWidget,
    );
  });

  testWidgets('l’aide courte est lisible sans rien ouvrir', (tester) async {
    await pumpPage(tester);
    await openSection(tester, 'matches');
    // Interrupteur : la description est affichée sous le libellé.
    expect(find.text(ClubModule.weather.description), findsOneWidget);
    expect(find.byIcon(Icons.info_outlined), findsNothing);

    // Réglage chiffré : la première phrase, et un appui ouvre le texte entier.
    await openSection(tester, 'predictions');
    final help =
        find.byKey(const ValueKey('club-info-rule-prediction_close_minutes'));
    await tester.ensureVisible(help);
    await tester.tap(help);
    await tester.pumpAndSettle();
    expect(find.text('Fermer'), findsOneWidget);
    expect(find.textContaining('Valeur par défaut'), findsOneWidget);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Valeur par défaut'), findsNothing);
  });

  testWidgets('retirer le logo rétablit l’écusson neutre', (tester) async {
    repository.club = Club(
      id: repository.club.id,
      name: repository.club.name,
      shortName: repository.club.shortName,
      inviteCode: repository.club.inviteCode,
      logoPath: 'club-logos/club-1/1.png',
    );
    await pumpPage(tester);
    await openSection(tester, 'identity');

    await tester.ensureVisible(find.byKey(const Key('club-logo-remove')));
    await tester.tap(find.byKey(const Key('club-logo-remove')));
    await tester.pumpAndSettle();

    expect(repository.club.logoPath, isNull);
    expect(ClubIdentity.logoUrl, isNull);
    expect(find.byKey(const Key('club-logo-remove')), findsNothing);
  });

  testWidgets('aucun choix de couleur de club n’est proposé', (tester) async {
    await pumpPage(tester);
    await openSection(tester, 'identity');

    expect(find.text('Couleur principale'), findsNothing);
    expect(find.text('Couleur secondaire'), findsNothing);
    expect(AppTheme.primary, AppTheme.defaultPrimary);
  });

  testWidgets('le bouton des badges reste visible quand le module est activé',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubModulesProvider.overrideWith(
            (ref) async => const ClubModules.allEnabled(),
          ),
          clubRepositoryProvider.overrideWithValue(repository),
          hasUnseenBadgeProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: Scaffold(body: BadgeTrophyButton())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(IconButton), findsOneWidget);
  });

  void addRule(
    String key,
    String label,
    String unit,
    int defaultValue,
    int min,
    int max,
  ) {
    repository.templates[key] = ClubRule(
      key: key,
      label: label,
      description: 'Description de $label.',
      unit: unit,
      group: 'Tests',
      defaultValue: defaultValue,
      min: min,
      max: max,
      value: defaultValue,
    );
    repository.ruleValues[key] = defaultValue;
  }

  testWidgets('la recherche ouvre uniquement les sections pertinentes',
      (tester) async {
    await pumpPage(tester);
    final search = find.byKey(const Key('club-settings-search'));
    expect(search, findsOneWidget);

    await tester.enterText(search, 'pronostic');
    await tester.pumpAndSettle();

    expect(find.text('Fermeture des pronostics'), findsOneWidget);
    expect(find.byKey(const ValueKey('club-section-identity')), findsNothing);
    expect(find.text('Pronostics'), findsOneWidget);

    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('club-section-identity')), findsOneWidget);
  });

  testWidgets('une notification se coupe par un interrupteur, à sa place', (
    tester,
  ) async {
    addRule(
        'notify_live_goals', 'Notification : buts en direct', 'bool', 1, 0, 1);
    addRule('notify_admin_signups', 'Notification : nouvelle inscription',
        'bool', 1, 0, 1);
    await pumpPage(tester);
    await openSection(tester, 'live');

    final finder = find.byKey(const ValueKey('club-rule-notify_live_goals'));
    await tester.ensureVisible(finder);
    expect(tester.widget<PfSwitchTile>(finder).value, isTrue);
    // Pas de compteur +/- pour un oui/non.
    expect(
      find.byKey(const ValueKey('club-rule-notify_live_goals-plus')),
      findsNothing,
    );
    await tester.tap(finder);
    await tester.pumpAndSettle();
    expect(repository.ruleValues['notify_live_goals'], 0);
    expect(tester.widget<PfSwitchTile>(finder).value, isFalse);

    // L'alerte d'inscription est rangée avec les membres.
    await openSection(tester, 'members');
    expect(
      find.byKey(const ValueKey('club-rule-notify_admin_signups')),
      findsOneWidget,
    );
  });

  testWidgets('le club peut jouer sans cotes', (tester) async {
    addRule('odds_mode', 'Cotes des pronostics', 'mode', 0, 0, 1);
    await pumpPage(tester);
    await openSection(tester, 'predictions');

    expect(find.text('Calculées automatiquement'), findsOneWidget);
    final select = find.byKey(const ValueKey('club-rule-odds_mode-select'));
    await tester.ensureVisible(select);
    await tester.tap(select);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sans cotes (barème seul)').last);
    await tester.pumpAndSettle();

    expect(repository.ruleValues['odds_mode'], 1);
    expect(ClubRules.oddsDisabled, isTrue);
  });

  testWidgets(
      'lecteur d’écran : chaque interrupteur annonce son état, '
      'chaque champ son nom', (tester) async {
    final semantics = tester.ensureSemantics();
    addRule('odds_h2h_memory_days', 'Cotes : mémoire des confrontations',
        'jours', 900, 90, 3600);
    addRule(
        'notify_live_goals', 'Notification : buts en direct', 'bool', 1, 0, 1);
    await pumpPage(tester);

    await openSection(tester, 'predictions');
    final field =
        find.byKey(const ValueKey('club-rule-odds_h2h_memory_days-field'));
    await tester.ensureVisible(field);
    // Le champ est annoncé avec le nom du réglage.
    expect(
      find.descendant(
        of: field,
        matching: find.bySemanticsLabel('Cotes : mémoire des confrontations'),
      ),
      findsOneWidget,
    );

    await openSection(tester, 'live');
    final tile = find.byKey(const ValueKey('club-rule-notify_live_goals'));
    await tester.ensureVisible(tile);
    expect(
      tester.getSemantics(
        find.descendant(of: tile, matching: find.byType(Switch)),
      ),
      matchesSemantics(
        label: 'Notification : buts en direct',
        hint: 'Description de Notification : buts en direct.',
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('les longues durées avancent par grands pas', (tester) async {
    addRule('odds_h2h_memory_days', 'Cotes : mémoire des confrontations',
        'jours', 900, 90, 3600);
    await pumpPage(tester);
    await openSection(tester, 'predictions');

    await enterNumber(
      tester,
      const ValueKey('club-rule-odds_h2h_memory_days-field'),
      '990',
    );
    expect(repository.ruleValues['odds_h2h_memory_days'], 990);
  });

  testWidgets('un réglage est grisé quand sa fonctionnalité est désactivée', (
    tester,
  ) async {
    addRule('live_pilot_mode', 'Live : qui le pilote', 'mode', 0, 0, 1);
    repository.modules['live_mode'] = false;
    await pumpPage(tester);
    await openSection(tester, 'matches');

    await openSection(tester, 'live');
    final select =
        find.byKey(const ValueKey('club-rule-live_pilot_mode-select'));
    await tester.ensureVisible(select);
    expect(tester.widget<DropdownButton<int>>(select).onChanged, isNull);

    // Réactiver le mode live rend le réglage modifiable.
    await tester
        .ensureVisible(find.byKey(const ValueKey('club-module-live_mode')));
    await tester.tap(find.byKey(const ValueKey('club-module-live_mode')));
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<int>>(select).onChanged, isNotNull);
  });
  testWidgets('30 options visibles, persistées, avec dépendances',
      (tester) async {
    for (final feature in ClubFeature.values) {
      addRule(feature.key, feature.key, 'bool', feature.defaultEnabled ? 1 : 0,
          0, 1);
    }
    await pumpPage(tester);
    for (final section in [
      'squad',
      'matches',
      'composition',
      'live',
      'rewards'
    ]) {
      await openSection(tester, section);
      for (final feature
          in ClubFeature.values.where((f) => f.section == section)) {
        // Relances J-3 / J-1 : jamais envoyées par le serveur, donc masquées.
        final dead = feature == ClubFeature.notifyAvailabilityJ3 ||
            feature == ClubFeature.notifyAvailabilityJ1;
        expect(find.byKey(ValueKey('club-rule-${feature.key}')),
            dead ? findsNothing : findsOneWidget);
      }
      // Chaque catégorie se vérifie réellement à l’écran, puis se replie.
      // Le ListView peut détruire ses enfants très éloignés du viewport.
      await openSection(tester, section);
    }
    await openSection(tester, 'live');
    final scorer = find.byKey(const ValueKey('club-rule-live_scorers'));
    final assist = find.byKey(const ValueKey('club-rule-live_assists'));
    await tester.ensureVisible(scorer);
    await tester.tap(scorer);
    await tester.pumpAndSettle();
    expect(repository.ruleValues['live_scorers'], 0);
    expect(tester.widget<PfSwitchTile>(assist).onChanged, isNull);
    expect(repository.ruleValues['live_assists'], 1); // conservé, pas effacé
    await tester.ensureVisible(scorer);
    await tester.tap(scorer);
    await tester.pumpAndSettle();
    expect(tester.widget<PfSwitchTile>(assist).onChanged, isNotNull);
    expect(ClubRules.enabled(ClubFeature.liveAssists), isTrue);
  });
}

class _FakeClubRepository implements ClubRepository {
  Club club = const Club(
    id: 'club-1',
    name: 'FC Tests',
    shortName: 'FCT',
    inviteCode: 'ABCDEFGH',
  );
  final Map<String, bool> modules = {};
  int identityUpdates = 0;
  String? homeAddress;
  int usualSquadSize = 14;
  final Map<String, int> ruleValues = {'prediction_close_minutes': 15};

  /// Règles décrites comme le serveur les renvoie (libellé, unité, bornes).
  final Map<String, ClubRule> templates = {};

  List<ClubRule> _rules() => [
        for (final entry in ruleValues.entries)
          if (templates[entry.key] case final template?)
            ClubRule(
              key: template.key,
              label: template.label,
              description: template.description,
              unit: template.unit,
              group: template.group,
              defaultValue: template.defaultValue,
              min: template.min,
              max: template.max,
              value: entry.value,
            )
          else if (entry.key == 'waitlist_mode')
            ClubRule(
              key: entry.key,
              label: 'Liste d’attente : qui passe en premier',
              description: 'Quand il y a trop de disponibles.',
              unit: 'mode',
              group: 'Liste d’attente',
              defaultValue: 0,
              min: 0,
              max: 2,
              value: entry.value,
            )
          else
            ClubRule(
              key: entry.key,
              label: 'Fermeture des pronostics',
              description: 'Minutes avant le coup d’envoi.',
              unit: 'min',
              group: 'Pronostics',
              defaultValue: 15,
              min: 0,
              max: 240,
              value: entry.value,
            ),
      ];

  @override
  Future<List<ClubRule>> fetchRules() async => _rules();

  @override
  Future<List<ClubRule>> setRule(String key, int? value) async {
    ruleValues[key] = value ??
        templates[key]?.defaultValue ??
        (key == 'waitlist_mode' ? 0 : 15);
    return _rules();
  }

  @override
  Future<Club> fetchMyClub() async => club;

  @override
  Future<String?> fetchHomeAddress() async => homeAddress;

  @override
  Future<String?> updateHomeAddress(String? address) async {
    homeAddress = address;
    return address;
  }

  @override
  Future<int> fetchUsualSquadSize() async => usualSquadSize;

  @override
  Future<int> updateUsualSquadSize(int value) async {
    usualSquadSize = value;
    return value;
  }

  @override
  Future<ClubModules> fetchModules() async => ClubModules(Map.of(modules));

  @override
  Future<ClubModules> setModule(
    ClubModule module, {
    required bool enabled,
  }) async {
    modules[module.key] = enabled;
    return ClubModules(Map.of(modules));
  }

  @override
  Future<Club> updateIdentity({
    required String name,
    required String shortName,
  }) async {
    identityUpdates += 1;
    club = Club(
      id: club.id,
      name: name,
      shortName: shortName,
      inviteCode: club.inviteCode,
    );
    return club;
  }

  @override
  Future<Club> updateColors({
    required String primary,
    required String secondary,
  }) async {
    club = Club(
      id: club.id,
      name: club.name,
      shortName: club.shortName,
      inviteCode: club.inviteCode,
      primaryColor: primary,
      secondaryColor: secondary,
    );
    return club;
  }

  @override
  String? logoUrl(Club club) =>
      club.logoPath == null ? null : 'https://exemple.test/${club.logoPath}';

  @override
  Future<Club> removeLogo() async {
    club = Club(
      id: club.id,
      name: club.name,
      shortName: club.shortName,
      inviteCode: club.inviteCode,
      primaryColor: club.primaryColor,
      secondaryColor: club.secondaryColor,
    );
    return club;
  }

  @override
  Future<String> regenerateInviteCode() async => 'NEWCODE2';

  ClubContact contact = const ClubContact();
  int contactUpdates = 0;

  @override
  Future<ClubContact> fetchContact() async => contact;

  @override
  Future<ClubContact> updateContact(ClubContact value) async {
    contactUpdates += 1;
    contact = value;
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
