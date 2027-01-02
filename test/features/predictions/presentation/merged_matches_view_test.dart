import 'dart:async';
import 'dart:math' as math;

import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/club_event.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';
import 'package:petit_filet/features/predictions/presentation/merged_matches_view.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/nuit/gestes_nuit.dart';

/// Calendrier : ce que voit le joueur à l'ouverture et en faisant défiler.
void main() {
  Future<void> pumpCalendar(
    WidgetTester tester, {
    required int pastMatches,
    required int upcomingMatches,
    String? focusMatchId,
    List<MatchModel> extraMatches = const [],
    List<HistoricalMatchResult> history = const [],
    // Ancienneté du dernier match joué. Par défaut il date de la veille et
    // reste donc en haut ; les autres sont espacés d'une semaine.
    Duration lastPlayedAgo = const Duration(days: 1),
    bool admin = false,
    double textScale = 1,
    String? pastAddress,
    DateTime? serverNow,
  }) async {
    await tester.binding.setSurfaceSize(const Size(420, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    if (serverNow != null) {
      final local = DateTime.now();
      ServerClock.calibrate(
        serverNow: serverNow,
        sentAt: local,
        receivedAt: local,
      );
      addTearDown(ServerClock.reset);
    }
    final now = serverNow ?? DateTime.now();
    final matches = [
      for (var i = pastMatches; i >= 1; i--)
        _match(
          'past-$i',
          now.subtract(lastPlayedAgo + Duration(days: 7 * (i - 1))),
          finished: true,
          address: pastAddress,
        ),
      for (var i = 1; i <= upcomingMatches; i++)
        _match('next-$i', now.add(Duration(days: 7 * i)), finished: false),
      ...extraMatches,
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => AuthController(_FakeAuthRepository()),
          ),
          matchesControllerProvider.overrideWith(
            (ref) => _StaticMatchesController(ref, matches),
          ),
          isAdminViewProvider.overrideWithValue(admin),
          sportsManagementEnabledProvider.overrideWithValue(false),
          clubEventsProvider.overrideWith(
            (ref) => Stream.value(const <ClubEvent>[]),
          ),
          allHistoricalMatchesProvider.overrideWith(
            (ref) => Stream.value(history),
          ),
          myMatchAvailabilityProvider.overrideWith((ref, id) async => null),
          // Entre deux saisons : il manque la saison, le guide aurait à dire.
          clubStartGuideHiddenProvider.overrideWith((ref) async => false),
          clubStartProgressProvider.overrideWith(
            (ref, hasMatches) async => ClubStartProgress(
              hasLogo: true,
              hasOpenSeason: false,
              hasMatches: hasMatches,
              activeMembers: 20,
            ),
          ),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(body: MergedMatchesView(focusMatchId: focusMatchId)),
        ),
      ),
    );
    // Le positionnement se fait en plusieurs passes espacées de 60 ms.
    for (var i = 0; i < 20; i += 1) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Les lignes serrées sont trois fois plus basses que les anciennes cartes :
  /// davantage tiennent dans la zone préchargée sous l'écran. Ce qui compte,
  /// c'est que le texte ne soit pas dans la partie visible.
  void expectNotOnScreen(WidgetTester tester, String text) {
    final viewport = tester.getRect(find.byType(Scrollable).first);
    for (final element in find.text(text).evaluate()) {
      final rect = tester.getRect(find.byWidget(element.widget));
      expect(
        rect.bottom <= viewport.top || rect.top >= viewport.bottom,
        isTrue,
        reason: '« $text » ne doit pas être visible',
      );
    }
  }

  Future<void> disposeCalendar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  /// Le bandeau du mois (« Terminés » ou « À venir ») épinglé en haut.
  Rect headerRect(WidgetTester tester, String title) => tester.getRect(
        find
            .ancestor(
              of: find.text(title).hitTestable().first,
              matching: find.byWidgetPredicate(
                (w) => w is Container && w.color == NuitCouleurs.sol,
              ),
            )
            .first,
      );

  testWidgets(
      'nouveau design : la liste s’ouvre sur le bon match, sous son mois, même '
      'après des années d’archives', (tester) async {
    // Assez de matchs à venir pour que la liste puisse descendre jusque-là.
    // Les deux dernières cartes sont dans le même mois, sous le même bandeau.
    await pumpCalendar(
      tester,
      pastMatches: 120,
      upcomingMatches: 8,
      serverNow: DateTime.utc(2027, 1, 15, 12),
    );

    expect(tester.takeException(), isNull);
    // L'adversaire est en bas de la carte, quand les noms s'empilent.
    final card = tester.getRect(find.text('Clubpast1'));
    final entete = tester.getRect(find.text('Terminés').hitTestable().first);
    expect(card.top, greaterThan(entete.bottom));
    expect(card.top - entete.bottom, lessThan(200));

    // Le match d'avant est passé sous le bandeau du mois, qui le cache.
    final bandeau = tester.getRect(
      find
          .ancestor(
            of: find.text('Terminés').hitTestable().first,
            matching: find.byWidgetPredicate(
              (w) => w is Container && w.color == NuitCouleurs.sol,
            ),
          )
          .first,
    );
    expect(
      tester.getRect(find.text('Clubpast2')).bottom,
      lessThanOrEqualTo(bandeau.bottom),
    );

    await disposeCalendar(tester);
  });

  testWidgets('le premier match de janvier apparaît sous son propre bandeau',
      (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 120,
      upcomingMatches: 8,
      serverNow: DateTime.utc(2027, 1, 2, 12),
    );

    final header = headerRect(tester, 'Terminés');
    final card = tester.getRect(find.text('Clubpast1'));
    expect(card.top, greaterThanOrEqualTo(header.bottom));
    expect(card.top - header.bottom, lessThan(200));
    // Le match de décembre peut déjà être sorti du cache de la liste.
    expect(find.text('Clubpast2').hitTestable(), findsNothing);

    await disposeCalendar(tester);
  });

  testWidgets('club neuf sans match : le message « Aucun match » est visible',
      (tester) async {
    await pumpCalendar(tester, pastMatches: 0, upcomingMatches: 0);

    expect(find.text('Aucun match'), findsOneWidget);
    final opacity = tester.widget<AnimatedOpacity>(
      find.ancestor(
        of: find.text('Aucun match'),
        matching: find.byType(AnimatedOpacity),
      ),
    );
    expect(opacity.opacity, 1);

    await disposeCalendar(tester);
  });

  testWidgets(
      '« Bien démarrer » : club neuf seulement, pas un club entre deux saisons',
      (tester) async {
    await pumpCalendar(tester, pastMatches: 0, upcomingMatches: 0, admin: true);
    expect(find.byKey(const Key('club-start-guide')), findsOneWidget);
    await disposeCalendar(tester);

    await pumpCalendar(tester, pastMatches: 1, upcomingMatches: 0, admin: true);
    expect(find.byKey(const Key('club-start-guide')), findsNothing);
    await disposeCalendar(tester);
  });

  testWidgets(
      'à l’ouverture, le dernier match joué est visible juste sous son '
      'en-tête', (tester) async {
    await pumpCalendar(tester, pastMatches: 12, upcomingMatches: 12);

    final header = headerRect(tester, 'Terminés');
    final card = tester.getRect(find.text('Clubpast1'));
    // Ni caché sous l'en-tête épinglé, ni perdu plus bas dans l'écran.
    expect(card.top, greaterThanOrEqualTo(header.bottom));
    expect(card.top - header.bottom, lessThan(200));

    await disposeCalendar(tester);
  });

  // Le vote de l’Homme du match se ferme 24 h après le coup d'envoi ; le résultat
  // reste ensuite en vue 24 h. Au-delà de 48 h, le prochain match passe en
  // haut.
  testWidgets(
      'le dernier match reste en haut jusqu’à 48 h après son coup d’envoi',
      (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 12,
      upcomingMatches: 12,
      lastPlayedAgo: const Duration(hours: 47),
    );

    final header = headerRect(tester, 'Terminés');
    final card = tester.getRect(find.text('Clubpast1'));
    expect(card.top, greaterThanOrEqualTo(header.bottom));
    expect(card.top - header.bottom, lessThan(200));

    await disposeCalendar(tester);
  });

  testWidgets(
      'plus de 48 h après le coup d’envoi du dernier match, le prochain '
      'match passe en haut', (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 12,
      upcomingMatches: 12,
      lastPlayedAgo: const Duration(hours: 49),
    );

    final header = headerRect(tester, 'À venir');
    final card = tester.getRect(find.text('Clubnext1'));
    expect(card.top, greaterThanOrEqualTo(header.bottom));
    expect(card.top - header.bottom, lessThan(200));
    expectNotOnScreen(tester, 'Clubpast1');

    await disposeCalendar(tester);
  });

  testWidgets(
      'à l’ouverture, la liste reste masquée jusqu’à être placée sur le bon '
      'match, sans défiler sous les yeux', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    final matches = [
      for (var i = 12; i >= 1; i--)
        _match(
          'past-$i',
          now.subtract(Duration(days: 7 * i - 2)),
          finished: true,
        ),
      for (var i = 1; i <= 12; i++)
        _match(
          'next-$i',
          now.add(Duration(days: 7 * i - 5)),
          finished: false,
        ),
    ];
    late _DelayedMatchesController controller;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => AuthController(_FakeAuthRepository()),
          ),
          matchesControllerProvider.overrideWith(
            (ref) => controller = _DelayedMatchesController(ref),
          ),
          isAdminViewProvider.overrideWithValue(false),
          sportsManagementEnabledProvider.overrideWithValue(false),
          clubEventsProvider.overrideWith(
            (ref) => Stream.value(const <ClubEvent>[]),
          ),
          allHistoricalMatchesProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
          myMatchAvailabilityProvider.overrideWith((ref, id) async => null),
        ],
        child: const MaterialApp(home: Scaffold(body: MergedMatchesView())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    controller.emit(matches);
    await tester.pump();

    double opacity() =>
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

    // Les matchs sont là, mais pas encore à la bonne place : rien n'est
    // montré, ni le haut de la liste ni une carte dépassée.
    expect(opacity(), 0);

    for (var i = 0; i < 20; i += 1) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(opacity(), 1);
    final header = headerRect(tester, 'À venir');
    final card = tester.getRect(find.text('Clubnext1'));
    expect(card.top, greaterThanOrEqualTo(header.bottom));
    expect(card.top - header.bottom, lessThan(200));

    await disposeCalendar(tester);
  });

  // Sur téléphone, l'historique des anciennes saisons (gardé sur
  // l'appareil) arrive avant les matchs de la saison. Pendant tout ce
  // chargement, l'écran ne doit jamais montrer la liste ailleurs que sur le
  // bon match : ni le haut de l'historique, ni une carte dépassée.
  testWidgets(
      'l’historique arrivé avant les matchs ne s’affiche jamais avant que la '
      'liste soit placée sur le bon match', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    final matches = [
      for (var i = 8; i >= 1; i--)
        _match(
          'past-$i',
          now.subtract(Duration(days: 7 * i - 2)),
          finished: true,
        ),
      for (var i = 1; i <= 8; i++)
        _match(
          'next-$i',
          now.add(Duration(days: 7 * i - 5)),
          finished: false,
        ),
    ];
    final history = [
      for (var i = 0; i < 30; i++)
        HistoricalMatchResult(
          id: 'old-$i',
          date: DateTime(2014, 4, 1).add(Duration(days: 7 * i)),
          opponentName: 'Ancien$i',
          ownScore: 1,
          opponentScore: 0,
          isHome: true,
        ),
    ];
    late _DelayedMatchesController controller;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => AuthController(_FakeAuthRepository()),
          ),
          matchesControllerProvider.overrideWith(
            (ref) => controller = _DelayedMatchesController(
              ref,
              initiallyLoading: false,
            ),
          ),
          isAdminViewProvider.overrideWithValue(false),
          sportsManagementEnabledProvider.overrideWithValue(false),
          clubEventsProvider.overrideWith(
            (ref) => Stream.value(const <ClubEvent>[]),
          ),
          allHistoricalMatchesProvider.overrideWith(
            (ref) => Stream.value(history),
          ),
          myMatchAvailabilityProvider.overrideWith((ref, id) async => null),
        ],
        child: const MaterialApp(home: Scaffold(body: MergedMatchesView())),
      ),
    );

    double opacity() =>
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;
    void expectHiddenOrOnNextMatch(String moment) {
      if (opacity() == 0) return;
      final next = find.text('Clubnext1');
      expect(next, findsOneWidget, reason: 'liste visible ailleurs ($moment)');
      final header = headerRect(tester, 'À venir');
      final card = tester.getRect(next);
      expect(
        card.top - header.bottom,
        inInclusiveRange(0, 200),
        reason: 'liste visible avant d’être placée ($moment)',
      );
    }

    // L'historique est là, les matchs pas encore.
    for (var i = 0; i < 5; i += 1) {
      await tester.pump(const Duration(milliseconds: 20));
      expectHiddenOrOnNextMatch('historique seul, passe $i');
    }
    controller.emit(matches);
    for (var i = 0; i < 40; i += 1) {
      await tester.pump(const Duration(milliseconds: 50));
      expectHiddenOrOnNextMatch('après les matchs, passe $i');
    }
    expect(opacity(), 1);

    await disposeCalendar(tester);
  });

  testWidgets('un historique complété après l’affichage ne décale pas la liste',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    final matches = [
      for (var i = 8; i >= 1; i--)
        _match(
          'past-$i',
          now.subtract(Duration(days: 7 * i - 2)),
          finished: true,
        ),
      for (var i = 1; i <= 8; i++)
        _match(
          'next-$i',
          now.add(Duration(days: 7 * i - 5)),
          finished: false,
        ),
    ];
    List<HistoricalMatchResult> history(int count) => [
          for (var i = 0; i < count; i++)
            HistoricalMatchResult(
              id: 'old-$i',
              date: DateTime(2014, 4, 1).add(Duration(days: 7 * i)),
              opponentName: 'Ancien$i',
              ownScore: 1,
              opponentScore: 0,
              isHome: true,
            ),
        ];
    final historyStream = StreamController<List<HistoricalMatchResult>>();
    addTearDown(historyStream.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => AuthController(_FakeAuthRepository()),
          ),
          matchesControllerProvider.overrideWith(
            (ref) => _StaticMatchesController(ref, matches),
          ),
          isAdminViewProvider.overrideWithValue(false),
          sportsManagementEnabledProvider.overrideWithValue(false),
          clubEventsProvider.overrideWith(
            (ref) => Stream.value(const <ClubEvent>[]),
          ),
          allHistoricalMatchesProvider.overrideWith(
            (ref) => historyStream.stream,
          ),
          myMatchAvailabilityProvider.overrideWith((ref, id) async => null),
        ],
        child: const MaterialApp(home: Scaffold(body: MergedMatchesView())),
      ),
    );
    // Copie locale de l'historique, puis version complète du serveur.
    historyStream.add(history(5));
    for (var i = 0; i < 20; i += 1) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    historyStream.add(history(40));
    for (var i = 0; i < 20; i += 1) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final header = headerRect(tester, 'À venir');
    final card = tester.getRect(find.text('Clubnext1'));
    expect(card.top - header.bottom, inInclusiveRange(0, 200));

    await disposeCalendar(tester);
  });

  testWidgets(
      'dans les matchs à venir, seul l’en-tête « À venir » reste épinglé',
      (tester) async {
    await pumpCalendar(tester, pastMatches: 6, upcomingMatches: 30);

    final scrollable = find.byType(Scrollable).first;
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();

    expectNotOnScreen(tester, 'Terminés');
    // Selon la date du jour, la liste s'arrête parfois pendant qu'un mois
    // pousse le précédent : l'en-tête est alors décalé, de moins que sa hauteur.
    final entete = headerRect(tester, 'À venir');
    expect(
      (entete.top - tester.getRect(scrollable).top).abs(),
      lessThan(entete.height),
    );

    await disposeCalendar(tester);
  });

  testWidgets(
      'à la molette aussi, remonter juste après l’ouverture ne ramène pas au '
      'match du jour', (tester) async {
    await pumpCalendar(tester, pastMatches: 60, upcomingMatches: 6);
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final opened = position.pixels;
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(210, 500)));
    for (var i = 0; i < 3; i += 1) {
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -900)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(position.pixels, lessThan(opened - 2000));
    await disposeCalendar(tester);
  });

  testWidgets(
      'ouvert depuis une notification, le calendrier montre le match '
      'concerné', (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 12,
      upcomingMatches: 30,
      focusMatchId: 'next-6',
    );

    final header = headerRect(tester, 'À venir');
    final viewport = tester.getRect(find.byType(Scrollable).first);
    final card = tester.getRect(find.text('Clubnext6'));
    // La carte visée est en haut de l'écran, juste sous l'en-tête épinglé,
    // et non le dernier match joué.
    expect(card.top, greaterThanOrEqualTo(header.bottom));
    expect(card.top - header.bottom, lessThan(200));
    expect(card.bottom, lessThanOrEqualTo(viewport.bottom));
    expectNotOnScreen(tester, 'Clubpast1');

    await disposeCalendar(tester);
  });

  testWidgets(
      'un match demandé introuvable laisse le calendrier sur le dernier '
      'match joué', (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 12,
      upcomingMatches: 12,
      focusMatchId: 'match-inconnu',
    );

    final header = headerRect(tester, 'Terminés');
    final card = tester.getRect(find.text('Clubpast1'));
    expect(card.top, greaterThanOrEqualTo(header.bottom));
    expect(card.top - header.bottom, lessThan(200));

    await disposeCalendar(tester);
  });

  testWidgets(
      'un compte rendu en attente plus ancien qu’un match terminé ne fait pas '
      'apparaître « À venir » deux fois', (tester) async {
    final now = DateTime.now();
    await pumpCalendar(
      tester,
      pastMatches: 1,
      upcomingMatches: 1,
      extraMatches: [
        _match(
          'attente-1',
          now.subtract(const Duration(days: 3)),
          finished: false,
        ),
      ],
    );

    expect(find.text('Clubattente1'), findsOneWidget);
    expect(find.text('Terminés'), findsOneWidget);
    expect(find.text('À venir'), findsOneWidget);

    await disposeCalendar(tester);
  });

  testWidgets('une longue saison ne construit pas toutes les cartes d’un coup',
      (tester) async {
    await pumpCalendar(tester, pastMatches: 80, upcomingMatches: 4);

    // Le calendrier s'ouvre près des derniers matchs joués : les plus anciens
    // ne sont construits qu'en y défilant. Un mois lointain construit quand
    // même sa première carte : on compte donc, car viser un match précis
    // échoue les jours où il se retrouve seul dans son mois.
    expect(find.text('Clubpast1'), findsOneWidget);
    expect(
      find.textContaining('Clubpast', skipOffstage: false).evaluate().length,
      lessThan(40),
    );

    await disposeCalendar(tester);
  });

  testWidgets('s’ouvrir sur le bon match ne construit pas 300 vieilles cartes',
      (tester) async {
    var built = 0;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      if (!builtOnce && element.widget is CalendarCarteNuit) built++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    await pumpCalendar(
      tester,
      pastMatches: 300,
      upcomingMatches: 4,
      serverNow: DateTime.utc(2027, 1, 2, 12),
    );
    expect(find.text('Clubpast1'), findsOneWidget);
    expect(built, lessThan(120), reason: 'à l’ouverture');
    final opened = tester.getRect(find.text('Clubpast1')).top;

    // Parti loin dans l'historique, retour par l'onglet Calendrier.
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final beforeScroll = position.pixels;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 40));
    for (var i = 0; i < 30; i += 1) {
      position.jumpTo(math.max(0, position.pixels - 900));
      await tester.pump();
    }
    // Flutter peut garder la première carte de chaque mois en mémoire.
    // On vérifie le déplacement réel et l'absence de la carte à l'écran.
    expect(beforeScroll - position.pixels, greaterThan(9000));
    expect(find.text('Clubpast1').hitTestable(), findsNothing);
    built = 0;
    ProviderScope.containerOf(tester.element(find.byType(MergedMatchesView)))
        .read(matchesFocusRequestProvider.notifier)
        .state++;
    for (var i = 0; i < 20; i += 1) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Le retour repart du haut puis glisse : environ 140 cartes, pas 300.
    expect(built, lessThan(160), reason: 'au retour');
    expect(tester.getRect(find.text('Clubpast1')).top, closeTo(opened, 1));

    debugOnRebuildDirtyWidget = null;
    await disposeCalendar(tester);
  });

  testWidgets('remonter dans l’historique ne montre ni trou ni saut',
      (tester) async {
    await pumpCalendar(tester, pastMatches: 160, upcomingMatches: 4);
    final finder = find.byType(CustomScrollView);
    final view = tester.getRect(finder);
    List<(int, Rect)> visible() => [
          for (final element
              in find.textContaining(RegExp(r'^Clubpast\d+$')).evaluate())
            if (tester.getRect(find.byWidget(element.widget)) case final rect
                when rect.bottom > view.top + 40)
              if (rect.top < view.bottom)
                (
                  int.parse(
                    (element.widget as Text).data!.substring('Clubpast'.length),
                  ),
                  tester.getRect(
                    find.ancestor(
                      of: find.byWidget(element.widget),
                      matching: find.byType(CalendarCarteNuit),
                    ),
                  ),
                ),
        ];

    var highest = 0;
    for (var step = 0; step < 180; step += 1) {
      final before = {for (final (n, rect) in visible()) n: rect.top};
      final gesture = await tester.startGesture(view.center);
      await gesture.moveBy(const Offset(0, 20));
      await gesture.moveBy(const Offset(0, 180));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      final rows = visible()..sort((a, b) => b.$1.compareTo(a.$1));
      expect(rows, isNotEmpty, reason: 'pas $step');
      for (var i = 1; i < rows.length; i += 1) {
        expect(rows[i].$1, rows[i - 1].$1 - 1, reason: 'carte sautée');
        expect(
          rows[i].$2.top - rows[i - 1].$2.bottom,
          lessThan(120),
          reason: 'trou entre deux cartes',
        );
      }
      highest = rows.first.$1;
      if (highest == 160) break;
      // Les cartes déjà visibles suivent le doigt, ni plus ni moins.
      for (final (n, rect) in rows) {
        if (before[n] case final top?) {
          expect(rect.top - top, inInclusiveRange(179, 201),
              reason: 'pas $step');
        }
      }
    }
    expect(highest, 160, reason: 'le tout premier match est atteint');

    await disposeCalendar(tester);
  });

  // La police chargée ici reste pour la suite du fichier.
  testWidgets('une police chargée après l’ouverture refait les hauteurs',
      (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 6,
      upcomingMatches: 0,
      pastAddress:
          'Complexe sportif de la Ramée, terrain synthétique, Tournefeuille',
    );
    final card = tester.renderObject<RenderBox>(
      find.byType(CalendarCarteNuit).last,
    );
    final before = card.size.height;

    await vraiePolice(tester);
    await tester.pump();

    expect(card.size.height, lessThan(before));
    await disposeCalendar(tester);
  });

  // Les vieilles cartes, remplacées par des blancs trop bas, obligeaient la
  // liste à se recaler plus de dix fois d'un coup : elle restait vide.
  for (final (label, scale, address) in [
    ('texte agrandi', 1.6, null),
    ('texte agrandi et adresses', 1.6, 'Stade Jean-Bouin, 32130 Samatan'),
    ('adresses', 1.1, 'Stade Jean-Bouin, 32130 Samatan'),
  ]) {
    testWidgets('sauter au début de l’historique ne vide pas la liste : $label',
        (tester) async {
      await vraiePolice(tester);
      await pumpCalendar(
        tester,
        pastMatches: 350,
        upcomingMatches: 4,
        textScale: scale,
        pastAddress: address,
      );
      expect(find.text('Clubpast1'), findsOneWidget);
      final view = tester.getRect(find.byType(CustomScrollView));
      final position =
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 40));
      for (final target in [1200.0, 500.0, 2500.0, 0.0, 9000.0, 8000.0]) {
        position.jumpTo(target);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'saut à $target');
        final visible = find
            .textContaining(RegExp(r'^Clubpast\d+$'))
            .evaluate()
            .map((element) => tester.getRect(find.byWidget(element.widget)))
            .where((rect) => rect.bottom > view.top && rect.top < view.bottom);
        expect(visible, isNotEmpty, reason: 'saut à $target');
        // Pas de recalage : la liste reste où on l'a mise.
        expect(position.pixels, closeTo(target, 60), reason: 'saut à $target');
      }

      await disposeCalendar(tester);
    });
  }

  testWidgets(
      'juste après l’ouverture, défiler au clavier ou par un clic dans la '
      'barre n’est pas annulé', (tester) async {
    await pumpCalendar(tester, pastMatches: 100, upcomingMatches: 4);
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final opened = position.pixels;
    // Ce que font la touche « page précédente » et le clic dans la barre.
    unawaited(
      position.moveTo(
        opened - 600,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeInOut,
      ),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(opened - 600, 1));

    await disposeCalendar(tester);
  });

  testWidgets('un club qui n’a que des matchs passés s’ouvre sur le dernier',
      (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 0,
      upcomingMatches: 0,
      history: [
        for (var i = 0; i < 60; i++)
          HistoricalMatchResult(
            id: 'old-$i',
            date: DateTime(2024, 9, 1).add(Duration(days: 7 * i)),
            opponentName: 'Ancien$i',
            ownScore: 1,
            opponentScore: 0,
            isHome: true,
          ),
      ],
    );

    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );
    expect(find.text('Ancien59').hitTestable(), findsOneWidget);
    expect(find.text('Ancien0'), findsNothing);

    await disposeCalendar(tester);
  });

  testWidgets(
      'un match annulé ne s’ouvre pas et annonce son annulation, avant comme '
      'après sa date', (tester) async {
    final now = DateTime.now();
    await pumpCalendar(
      tester,
      pastMatches: 2,
      upcomingMatches: 2,
      extraMatches: [
        _match(
          'cancelled-past',
          now.subtract(const Duration(days: 2)),
          finished: false,
          cancelled: true,
        ),
        _match(
          'cancelled-next',
          now.add(const Duration(days: 2)),
          finished: false,
          cancelled: true,
        ),
      ],
    );

    final labels = find.textContaining('Annulé', skipOffstage: false);
    expect(labels, findsNWidgets(2));
    expect(
      find.ancestor(of: labels, matching: find.byType(InkWell)),
      findsNothing,
    );

    await disposeCalendar(tester);
  });

  testWidgets(
      'ouvert depuis la notification « Match annulé », le calendrier montre '
      'le match annulé au milieu des autres', (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 12,
      upcomingMatches: 30,
      focusMatchId: 'cancelled',
      extraMatches: [
        _match(
          'cancelled',
          DateTime.now().add(const Duration(days: 7 * 6 + 3)),
          finished: false,
          cancelled: true,
        ),
      ],
    );

    final header = headerRect(tester, 'À venir');
    final card = tester.getRect(find.text('Clubcancelled'));
    expect(card.top, greaterThanOrEqualTo(header.bottom));
    expect(card.top - header.bottom, lessThan(200));
    expect(find.textContaining('Annulé'), findsOneWidget);
    // Les autres matchs restent affichés autour de lui.
    expect(find.text('Clubnext7'), findsOneWidget);

    await disposeCalendar(tester);
  });

  testWidgets(
      'un match en attente de résultat est une carte, comme les autres '
      'matchs', (tester) async {
    await pumpCalendar(
      tester,
      pastMatches: 1,
      upcomingMatches: 1,
      extraMatches: [
        _match(
          'attente-1',
          DateTime.now().subtract(const Duration(days: 3)),
          finished: false,
        ),
      ],
    );

    expect(find.text('Résultat en attente'), findsWidgets);
    final row = find.ancestor(
      of: find.text('Clubattente1'),
      matching: find.byType(CalendarCarteNuit),
    );
    expect(row, findsOneWidget);
    final joue = find.ancestor(
      of: find.text('Clubpast1'),
      matching: find.byType(CalendarCarteNuit),
    );
    expect(
      tester.getSize(row).height,
      lessThan(tester.getSize(joue).height + 60),
    );

    await disposeCalendar(tester);
  });
}

MatchModel _match(
  String id,
  DateTime kickoffAt, {
  required bool finished,
  bool cancelled = false,
  String? address,
}) =>
    MatchModel(
      id: id,
      seasonId: 's1',
      opponentId: 'o-$id',
      kickoffAt: kickoffAt,
      isHome: true,
      plannedDurationMinutes: 90,
      status: cancelled
          ? 'annule'
          : finished
              ? 'termine'
              : 'a_venir',
      ownScore: finished ? 2 : null,
      opponentScore: finished ? 1 : null,
      resultValidatedAt:
          finished ? kickoffAt.add(const Duration(hours: 2)) : null,
      // Le calendrier n'affiche que le premier mot du nom de l'adversaire.
      opponentName: 'Club${id.replaceAll('-', '')}',
      seasonName: '2026-2027',
      address: address,
    );

class _StaticMatchesController extends MatchesController {
  _StaticMatchesController(Ref ref, List<MatchModel> matches)
      : super(_UnusedMatchesRepository(), ref) {
    state = MatchesState(
      matches: matches,
      includesAllSeasons: true,
      isLoading: false,
    );
  }

  @override
  Future<void> load({
    String? seasonId,
    bool allSeasons = false,
    bool forceRefresh = false,
  }) async {}
}

class _UnusedMatchesRepository implements MatchesRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  final _events = StreamController<supabase.AuthState>.broadcast();

  @override
  Stream<supabase.AuthState> get authStateChanges => _events.stream;

  @override
  bool get hasSession => false;

  @override
  Future<Never> fetchProfile({bool retryAfterSignIn = false}) =>
      Completer<Never>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Comme dans l'appli : la liste des matchs arrive après le premier affichage.
class _DelayedMatchesController extends MatchesController {
  _DelayedMatchesController(Ref ref, {bool initiallyLoading = true})
      : super(_UnusedMatchesRepository(), ref) {
    state = MatchesState(isLoading: initiallyLoading);
  }

  void emit(List<MatchModel> matches) =>
      state = MatchesState(matches: matches, isLoading: false);

  @override
  Future<void> load({
    String? seasonId,
    bool allSeasons = false,
    bool forceRefresh = false,
  }) async {}
}
