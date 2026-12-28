import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/badge_inbox_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/notifications_page.dart';
import 'package:petit_filet/features/preferences/data/preferences_repository.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Le navigateur ne sait ni s'abonner ni se désabonner dans un test : cette
/// doublure tient l'état de l'abonnement à sa place, et compte les appels
/// pour qu'un désabonnement rejoué ou oublié se voie.
class _FakePushSubscriptions implements PushSubscriptionsRepository {
  _FakePushSubscriptions({
    required this.subscribed,
    this.failOnDisable = false,
  });

  bool subscribed;
  final bool failOnDisable;
  int disableCalls = 0;
  int enableCalls = 0;
  int resyncCalls = 0;

  @override
  Future<bool> isSupported() async => true;

  @override
  Future<bool> resync() async {
    resyncCalls += 1;
    return subscribed;
  }

  @override
  Future<bool> isSubscribed() async => subscribed;

  /// Réponse retenue : s'abonner prend une à deux secondes sur un téléphone.
  Completer<void>? gate;

  @override
  Future<bool> enable() async {
    enableCalls += 1;
    await gate?.future;
    subscribed = true;
    return true;
  }

  @override
  Future<void> disable() async {
    disableCalls += 1;
    if (failOnDisable) throw StateError('réseau indisponible');
    subscribed = false;
  }
}

Future<void> _pumpNotifications(
  WidgetTester tester,
  _FakePushSubscriptions repository, {
  bool supported = true,
  ClubModules modules = const ClubModules.allEnabled(),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pushSubscriptionsRepositoryProvider.overrideWithValue(repository),
        // Relit la doublure à chaque invalidation : c'est ce qui prouve que
        // la carte se met à jour après l'action, et pas seulement que
        // l'action a été appelée.
        pushStatusProvider.overrideWith(
          (ref) async => (
            supported: supported,
            subscribed: supported && repository.subscribed,
          ),
        ),
        appPreferencesProvider.overrideWith(
          (ref) async => const AppPreferences(),
        ),
        clubModulesProvider.overrideWith((ref) async => modules),
        // Le reste de l'écran est réservé aux administrateurs : le garder
        // fermé isole la carte des notifications de cet appareil.
        isAdminViewProvider.overrideWithValue(false),
        // La barre du haut porte deux boutons qui interrogent le serveur.
        // Sans ces doublures, le test échouerait pour une raison sans rapport
        // avec le bouton qu'il vérifie.
        hasUnseenBadgeProvider.overrideWith((ref) async => false),
        seasonWrappedStateProvider.overrideWith(
          (ref) async => const SeasonWrappedState.unavailable(),
        ),
        notificationInboxRepositoryProvider.overrideWithValue(
          _EmptyInbox(),
        ),
      ],
      child: const MaterialApp(
        home: NotificationSettingsPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// L'interrupteur appelé [nom].
Finder reglage(String nom) =>
    find.byWidgetPredicate((w) => w is NuitInterrupteur && w.texte == nom);

final appareil = reglage('Recevoir les notifications');

bool allume(WidgetTester t, Finder f) => t.widget<NuitInterrupteur>(f).valeur;

bool actif(WidgetTester t, Finder f) =>
    t.widget<NuitInterrupteur>(f).onChange != null;

void main() {
  // Éteindre la cloche retient le choix sur l'appareil.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('notifications de cet appareil', () {
    testWidgets('un appareil abonné : interrupteur allumé', (tester) async {
      final repository = _FakePushSubscriptions(subscribed: true);
      await _pumpNotifications(tester, repository);

      expect(allume(tester, appareil), isTrue);
    });

    testWidgets(
      'l’éteindre désabonne l’appareil',
      (tester) async {
        final repository = _FakePushSubscriptions(subscribed: true);
        await _pumpNotifications(tester, repository);

        await tester.tap(appareil);
        await tester.pumpAndSettle();

        expect(repository.disableCalls, 1);
        expect(repository.subscribed, isFalse);
        // Choix du joueur : le bandeau du haut ne le contredira pas.
        expect(await readPushOptOut(), isTrue);
        expect(
          find.text('Notifications désactivées sur cet appareil.'),
          findsOneWidget,
        );
        // Sans cette bascule, il resterait allumé alors que
        // l'appareil n'est plus abonné.
        expect(allume(tester, appareil), isFalse);
      },
    );

    testWidgets(
      'un échec de désabonnement est annoncé, pas masqué',
      (tester) async {
        final repository = _FakePushSubscriptions(
          subscribed: true,
          failOnDisable: true,
        );
        await _pumpNotifications(tester, repository);

        await tester.tap(appareil);
        await tester.pumpAndSettle();

        expect(repository.disableCalls, 1);
        expect(repository.subscribed, isTrue);
        expect(
          find.text('Impossible de désactiver les notifications.'),
          findsOneWidget,
        );
        // L'appareil est toujours abonné : l'interrupteur ne prétend pas
        // le contraire.
        expect(allume(tester, appareil), isTrue);
      },
    );

    testWidgets(
      'l’allumer abonne l’appareil',
      (tester) async {
        final repository = _FakePushSubscriptions(subscribed: false);
        await _pumpNotifications(tester, repository);

        expect(allume(tester, appareil), isFalse);
        await tester.tap(appareil);
        await tester.pumpAndSettle();

        expect(repository.enableCalls, 1);
        expect(allume(tester, appareil), isTrue);
      },
    );
  });

  testWidgets(
    'chaque notification réglable a son interrupteur, allumé au départ',
    (tester) async {
      await _pumpNotifications(
        tester,
        _FakePushSubscriptions(subscribed: true),
      );

      for (final title in const [
        'Rappel pronostic',
        'Vote de l’Homme du match',
        'Composition en ligne',
        'Badge débloqué',
      ]) {
        expect(allume(tester, reglage(title)), isTrue, reason: title);
      }
    },
  );

  testWidgets(
    'fonctions coupées par le club : leur réglage disparaît',
    (tester) async {
      await _pumpNotifications(
        tester,
        _FakePushSubscriptions(subscribed: true),
        modules: const ClubModules({
          'predictions': false,
          'man_of_the_match': false,
          'badges': false,
        }),
      );

      expect(find.text('Rappel pronostic'), findsNothing);
      expect(find.text('Vote Homme du match'), findsNothing);
      expect(find.text('Badge débloqué'), findsNothing);
      expect(find.text('Composition en ligne'), findsOneWidget);
    },
  );

  group('réglages quand cet appareil ne reçoit rien', () {
    const optionalTitles = [
      'Rappel pronostic',
      'Vote de l’Homme du match',
      'Composition en ligne',
      'Badge débloqué',
    ];

    testWidgets(
      'appareil désabonné : réglages éteints, inactifs, et la raison affichée',
      (tester) async {
        await _pumpNotifications(
          tester,
          _FakePushSubscriptions(subscribed: false),
        );

        expect(find.textContaining('Coupées sur cet appareil'), findsOneWidget);
        for (final title in optionalTitles) {
          // Le réglage du compte reste activé, mais rien n'arrivera ici :
          // un réglage allumé le ferait croire.
          expect(allume(tester, reglage(title)), isFalse, reason: title);
          expect(actif(tester, reglage(title)), isFalse, reason: title);
        }
      },
    );

    testWidgets(
      'réabonner l’appareil rallume les réglages',
      (tester) async {
        final repository = _FakePushSubscriptions(subscribed: false);
        await _pumpNotifications(tester, repository);

        await tester.tap(appareil);
        await tester.pumpAndSettle();

        expect(find.textContaining('Coupées sur cet appareil'), findsNothing);
        for (final title in optionalTitles) {
          expect(allume(tester, reglage(title)), isTrue, reason: title);
          expect(actif(tester, reglage(title)), isTrue, reason: title);
        }
      },
    );

    testWidgets(
      'appareil incapable de recevoir : réglages éteints, raison dite',
      (tester) async {
        await _pumpNotifications(
          tester,
          _FakePushSubscriptions(subscribed: false),
          supported: false,
        );

        expect(find.text('Indisponibles sur cet appareil'), findsOneWidget);
        for (final title in optionalTitles) {
          expect(actif(tester, reglage(title)), isFalse, reason: title);
        }
      },
    );
  });

  // Le bandeau « Notifications désactivées » du calendrier restait affiché, et
  // l'écran quitté levait une erreur.
  testWidgets('quitter l’écran pendant l’activation met le reste à jour',
      (tester) async {
    final repository = _FakePushSubscriptions(subscribed: false);
    final gate = repository.gate = Completer<void>();
    var reads = 0;
    final container = ProviderContainer(
      overrides: [
        pushSubscriptionsRepositoryProvider.overrideWithValue(repository),
        pushStatusProvider.overrideWith((ref) async {
          reads += 1;
          return (supported: true, subscribed: repository.subscribed);
        }),
        appPreferencesProvider.overrideWith(
          (ref) async => const AppPreferences(),
        ),
        clubModulesProvider.overrideWith(
          (ref) async => const ClubModules.allEnabled(),
        ),
        isAdminViewProvider.overrideWithValue(false),
        hasUnseenBadgeProvider.overrideWith((ref) async => false),
        seasonWrappedStateProvider.overrideWith(
          (ref) async => const SeasonWrappedState.unavailable(),
        ),
        notificationInboxRepositoryProvider.overrideWithValue(_EmptyInbox()),
      ],
    );
    addTearDown(container.dispose);
    // Le bandeau du calendrier, resté monté sous l'écran des réglages.
    final banner = container.listen(pushStatusProvider, (_, __) {});
    addTearDown(banner.close);
    Widget app(Widget home) => UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: home),
        );
    await tester.pumpWidget(app(const NotificationSettingsPage()));
    await tester.pumpAndSettle();
    await tester.tap(appareil);
    await tester.pump();
    expect(repository.enableCalls, 1);
    await tester.pumpWidget(app(const Text('Calendrier')));
    final before = reads;
    gate.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(reads, before + 1);
    expect(banner.read().valueOrNull?.subscribed, isTrue);
  });

  testWidgets('la coupure générale n’est plus proposée aux administrateurs',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushSubscriptionsRepositoryProvider.overrideWithValue(
            _FakePushSubscriptions(subscribed: true),
          ),
          pushStatusProvider.overrideWith(
            (ref) async => (supported: true, subscribed: true),
          ),
          appPreferencesProvider.overrideWith(
            (ref) async => const AppPreferences(),
          ),
          isAdminViewProvider.overrideWithValue(true),
          notificationsPausedProvider.overrideWith((ref) async => false),
          adminAvailabilityChangeNotificationProvider.overrideWith(
            (ref) async => true,
          ),
          hasUnseenBadgeProvider.overrideWith((ref) async => false),
          seasonWrappedStateProvider.overrideWith(
            (ref) async => const SeasonWrappedState.unavailable(),
          ),
          notificationInboxRepositoryProvider.overrideWithValue(_EmptyInbox()),
        ],
        child: const MaterialApp(
          home: NotificationSettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Désactiver toutes les notifications'), findsNothing);
    expect(find.textContaining('du club'), findsNothing);
  });
  testWidgets(
      'un club déjà en pause peut seulement réactiver ses notifications',
      (tester) async {
    bool? lastEnabled;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsPausedProvider.overrideWith((ref) async => true),
          setNotificationsPausedProvider.overrideWithValue((enabled) async {
            lastEnabled = enabled;
          }),
          pushSubscriptionsRepositoryProvider.overrideWithValue(
            _FakePushSubscriptions(subscribed: true),
          ),
          pushStatusProvider.overrideWith(
            (ref) async => (supported: true, subscribed: true),
          ),
          appPreferencesProvider.overrideWith(
            (ref) async => const AppPreferences(),
          ),
          isAdminViewProvider.overrideWithValue(true),
          adminAvailabilityChangeNotificationProvider.overrideWith(
            (ref) async => true,
          ),
          hasUnseenBadgeProvider.overrideWith((ref) async => false),
          seasonWrappedStateProvider.overrideWith(
            (ref) async => const SeasonWrappedState.unavailable(),
          ),
          notificationInboxRepositoryProvider.overrideWithValue(_EmptyInbox()),
        ],
        child: const MaterialApp(
          home: NotificationSettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final resume = find.text('Réactiver les notifications du club');
    await tester.scrollUntilVisible(
      resume,
      160,
      scrollable: find.byType(Scrollable).first,
    );
    // L'admin sait que la pause fait perdre les messages, pas les retarder.
    expect(
      find.textContaining('les membres ne retrouveront pas ces messages'),
      findsOneWidget,
    );
    await tester.tap(resume);
    await tester.pumpAndSettle();
    expect(lastEnabled, isFalse);
    expect(find.text('Désactiver toutes les notifications'), findsNothing);
  });
}

/// Historique vide : l'onglet Historique reste monté derrière les réglages.
class _EmptyInbox implements NotificationInboxRepository {
  @override
  Future<List<NotificationHistoryEntry>> fetchHistory() async => const [];

  @override
  Future<int> unreadCount() async => 0;

  @override
  Future<int> markAllRead() async => 0;

  @override
  Future<void> delete(int id) async {}

  @override
  Future<int> deleteAll() async => 0;

  @override
  Future<int> markReadFor(List<String> kinds, {String? matchId}) async => 0;
}
