import 'dart:io';
import 'dart:ui' as ui;

import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/admin/presentation/club_settings_page.dart';
import 'package:petit_filet/features/badges/data/badge_inbox_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_trophy_button.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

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

  /// La page des coordonnées, ouverte depuis les réglages.
  Future<void> ouvreCoordonnees(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('club-contact-entry')));
    await tester.pumpAndSettle();
  }

  /// Un appui sur « Plus » ou « Moins », puis le temps d'enregistrer.
  Future<void> pas(WidgetTester tester, Key reglage, String sens) async {
    final touche = find.descendant(
      of: find.byKey(reglage),
      matching: find.byTooltip(sens),
    );
    await tester.ensureVisible(touche);
    await tester.tap(touche);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  Finder regle(String cle) => find.byKey(ValueKey('club-rule-$cle'));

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

  testWidgets('depuis la facture, les coordonnées sont déjà ouvertes',
      (tester) async {
    await pumpPage(tester, opened: 'contact');
    expect(find.byKey(const Key('club-contact-address')), findsOneWidget);
    expect(find.byKey(const Key('club-settings-name')), findsNothing);
  });

  testWidgets('la page montre le code et les fonctionnalités', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.text('ABCDEFGH'), findsOneWidget);
    for (final module in ClubModule.values) {
      // Toujours là pour tous les clubs : ces deux-là ne se règlent plus.
      final fixe =
          module == ClubModule.weather || module == ClubModule.statistics;
      expect(
        find.byKey(ValueKey('club-module-${module.key}')),
        fixe ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('la date de fin du code est dite, et le code expiré aussi', (
    tester,
  ) async {
    ServerClock.calibrate(
      serverNow: DateTime.utc(2026, 12, 13, 12),
      sentAt: DateTime.now(),
      receivedAt: DateTime.now(),
    );
    addTearDown(ServerClock.reset);
    for (final (fin, mot) in [
      (DateTime.utc(2026, 12, 30, 10), 'Valable jusqu’au 30 décembre 2026.'),
      (DateTime.utc(2027, 1, 1, 10), 'Valable jusqu’au 1er janvier 2027.'),
      (
        DateTime.utc(2026, 12, 1, 10),
        'Ce code a expiré le 1er décembre 2026.',
      ),
    ]) {
      repository.club = Club(
        id: 'club-1',
        name: 'FC Tests',
        shortName: 'FCT',
        inviteCode: 'ABCDEFGH',
        inviteCodeExpiresAt: fin,
      );
      await pumpPage(tester);
      expect(find.textContaining(mot), findsOneWidget);
      // Avec un code expiré, seul un nouveau code sert à quelque chose.
      expect(
        find.text('Copier le lien d’inscription'),
        mot.contains('expiré') ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('l’admin enregistre les coordonnées du club', (tester) async {
    repository.contact = const ClubContact(email: 'ancien@club.fr');
    await pumpPage(tester);

    await ouvreCoordonnees(tester);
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
    await tester.tap(find.byKey(const Key('club-settings-save')));
    await tester.pumpAndSettle();

    expect(repository.contact.email, 'contact@fc-tests.fr');
    expect(repository.contact.phone, '05 61 00 00 00');
    expect(repository.contact.postalAddress, '3 rue du Stade, 31000 Toulouse');
    expect(find.text('Coordonnées du club enregistrées.'), findsOneWidget);
  });

  testWidgets('l’adresse enregistrée relit les factures de l’écran d’avant',
      (tester) async {
    await pumpPage(tester, opened: 'contact');
    final previousPage = ProviderScope.containerOf(
      tester.element(find.byType(ClubSettingsPage, skipOffstage: false)),
    ).listen(clubInvoicesProvider, (_, __) {});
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
    await ouvreCoordonnees(tester);

    TextInputAction? actionOf(String key) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(TextField),
          ),
        )
        .textInputAction;

    expect(actionOf('club-contact-email'), TextInputAction.next);
    expect(actionOf('club-contact-phone'), TextInputAction.next);
    expect(actionOf('club-contact-address'), TextInputAction.next);
  });

  testWidgets('un e-mail de club invalide est refusé sans envoi', (
    tester,
  ) async {
    await pumpPage(tester);

    await ouvreCoordonnees(tester);
    await tester.enterText(
      find.byKey(const Key('club-contact-email')),
      'pas-un-mail',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('club-settings-save')));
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

    final tile = find.byKey(const ValueKey('club-module-predictions'));
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(repository.modules['predictions'], isFalse);
    expect(tester.widget<NuitInterrupteur>(tile).valeur, isFalse);
  });

  testWidgets('adresse du terrain propre au club et effaçable', (tester) async {
    repository.homeAddress = 'Rue du Stade, Toulouse';
    await pumpPage(tester);
    expect(find.text('Rue du Stade, Toulouse'), findsOneWidget);

    Future<void> ecris(String adresse) async {
      await tester.tap(find.byKey(const ValueKey('club-address-entry')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('club-settings-home-address')),
        adresse,
      );
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
    }

    await ecris('  12 avenue des Sports, Lille  ');
    expect(repository.homeAddress, '12 avenue des Sports, Lille');

    await ecris('');
    expect(repository.homeAddress, isNull);
    expect(find.text('Aucune adresse'), findsOneWidget);
  });

  testWidgets('à 320 px, « Convoqués par défaut » n’est pas coupé en deux',
      (tester) async {
    // La vraie écriture : celle des essais est deux fois plus large.
    await tester.runAsync(() async {
      final police = File('assets/fonts/SofiaSansCondensed-Regular.ttf');
      final octets =
          Future.value(ByteData.view(police.readAsBytesSync().buffer));
      await (FontLoader('SofiaSansCondensed')..addFont(octets)).load();
    });
    await pumpPage(tester, size: const Size(320, 3000));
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
    // Les boutons restent entièrement dans l'écran.
    final field = find.byKey(const Key('club-usual-squad-size'));
    expect(tester.getTopRight(field).dx, lessThanOrEqualTo(320));
  });

  testWidgets('le quota habituel est réglable de 1 à 30', (tester) async {
    const key = Key('club-usual-squad-size');
    await pumpPage(tester);
    expect(
      find.descendant(of: find.byKey(key), matching: find.text('14')),
      findsOneWidget,
    );
    await pas(tester, key, 'Plus');
    expect(repository.usualSquadSize, 15);
    await pas(tester, key, 'Moins');
    expect(repository.usualSquadSize, 14);

    final compteur = tester.widget<NuitPas>(find.byKey(key));
    expect((compteur.min, compteur.max), (1, 30));
  });

  testWidgets('au maximum, « Plus » ne change plus rien', (tester) async {
    repository.usualSquadSize = 30;
    await pumpPage(tester);
    await pas(tester, const Key('club-usual-squad-size'), 'Plus');
    expect(repository.usualSquadSize, 30);
  });

  testWidgets('changer le code demande confirmation puis affiche le nouveau', (
    tester,
  ) async {
    await pumpPage(tester);

    await tester.tap(find.text('Changer le code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ne fonctionneront plus'), findsOneWidget);
    expect(find.text('ABCDEFGH'), findsOneWidget);

    await tester.tap(find.text('Changer le code').last);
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

    expect(find.byType(NuitIcone), findsNothing);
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

    expect(find.byType(NuitIcone), findsOneWidget);
  });

  testWidgets('une règle changée est enregistrée et s’applique aussitôt',
      (tester) async {
    addRule(ClubRules.featuresOpenDaysKey, 'Ouverture', 'jours', 5, 1, 14);
    await pumpPage(tester);

    await pas(
      tester,
      const ValueKey('club-rule-${ClubRules.featuresOpenDaysKey}'),
      'Plus',
    );
    expect(repository.ruleValues[ClubRules.featuresOpenDaysKey], 6);
    expect(ClubRules.featuresOpenDays, 6);
  });

  testWidgets('le mode de liste d’attente se choisit parmi trois options', (
    tester,
  ) async {
    repository.ruleValues['waitlist_mode'] = 0;
    await pumpPage(tester);

    expect(tester.widget<NuitLigne>(regle('waitlist_mode')).etat, 'Historique');
    await tester.tap(regle('waitlist_mode'));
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
    repository.ruleValues['waitlist_mode'] = 0;
    addRule('waitlist_priority_enabled', 'Priorité des +1', 'bool', 1, 0, 1);
    await pumpPage(tester);
    await tester.tap(regle('waitlist_priority_enabled'));
    await tester.pumpAndSettle();
    expect(repository.ruleValues['waitlist_priority_enabled'], 0);
    expect(ClubRules.waitlistPriorityEnabled, isFalse);
    expect(ClubRules.waitlistMode, WaitlistMode.lastSeasonAttendance);
  });

  testWidgets('les anciens créneaux de la liste d’attente restent masqués', (
    tester,
  ) async {
    repository.ruleValues.addAll({
      'waitlist_mode': 0,
      'waitlist_cutoff_days': 1,
      'waitlist_cutoff_hour': 12,
    });
    await pumpPage(tester);
    expect(regle('waitlist_mode'), findsOneWidget);
    expect(regle('waitlist_cutoff_days'), findsNothing);
    expect(regle('waitlist_cutoff_hour'), findsNothing);
  });

  testWidgets(
      'lecteur d’écran : chaque interrupteur annonce son nom et son état',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpPage(tester);
    final tile = find.byKey(const ValueKey('club-module-badges'));
    expect(
      find.descendant(
        of: tile,
        matching: find.bySemanticsLabel(RegExp('^Badges')),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .getSemantics(
            find.descendant(
              of: tile,
              matching: find.bySemanticsLabel(RegExp('^Badges')),
            ),
          )
          .flagsCollection
          .isToggled,
      ui.Tristate.isTrue,
    );
    semantics.dispose();
  });

  testWidgets('sans le direct, « Qui pilote le live » n’est pas proposé', (
    tester,
  ) async {
    addRule('live_pilot_mode', 'Live : qui le pilote', 'mode', 0, 0, 1);
    repository.modules['live_mode'] = false;
    await pumpPage(tester);
    expect(regle('live_pilot_mode'), findsNothing);

    // Réactiver le direct ramène le réglage.
    await tester.tap(find.byKey(const ValueKey('club-module-live_mode')));
    await tester.pumpAndSettle();
    expect(regle('live_pilot_mode'), findsOneWidget);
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
