import 'dart:async';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/home/presentation/home_zone.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/home/presentation/home_page.dart';
import 'package:petit_filet/features/home/presentation/home_subscription_notice.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';

class FakeAuth extends StateNotifier<AuthState> implements AuthController {
  FakeAuth() : super(const AuthState(isLoading: false));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class Fake extends StateNotifier<MatchesState> implements MatchesController {
  Fake(List<MatchModel> m, {String? error})
      : super(MatchesState(matches: m, error: error));
  int loads = 0;
  @override
  Future<void> load(
      {String? seasonId,
      bool allSeasons = false,
      bool forceRefresh = false}) async {
    loads++;
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

final now = DateTime.now();
MatchModel m(String id, DateTime t, bool home, int? a, int? b, String opp,
        String status,
        {String type = 'championnat', String? address, String? live}) =>
    MatchModel(
        id: id,
        seasonId: 's',
        opponentId: 'o',
        kickoffAt: t,
        isHome: home,
        plannedDurationMinutes: 90,
        status: status,
        ownScore: a,
        opponentScore: b,
        opponentName: opp,
        matchType: type,
        address: address,
        liveState: live);

Map<String, dynamic> cand(String n, {bool win = false}) => {
      'participant_id': n,
      'display_name': n,
      'is_winner': win,
      'goals': 0,
      'assists': 0,
    };
SportMotmVote vote(String state, {bool voted = false}) =>
    SportMotmVote.fromJson({
      'match_id': '1',
      'opponent_name': 'x',
      'state': state,
      'can_vote': state == 'open',
      'has_voted': voted,
      'is_eligible_voter': true,
      'candidates': [cand('Pipo', win: true), cand('Karim')],
    });

/// « 10 joueurs sur 14 places », sur le bouton Effectif.
final joueurs = find.bySemanticsLabel(RegExp('10 joueurs sur 14 places'));

/// Le bouton [nom] est-il rouge : à faire maintenant ?
bool rouge(WidgetTester t, String nom) {
  final icone = find.descendant(
    of: find
        .ancestor(of: find.text(nom), matching: find.byType(NuitAppui))
        .first,
    matching: find.byType(Container),
  );
  return t.widgetList<Container>(icone).any((c) {
    final d = c.decoration;
    return d is BoxDecoration && d.color == NuitCouleurs.rouge;
  });
}

Future<void> pumpHome(
  WidgetTester tester,
  List<MatchModel> matches, {
  SportMotmVote? vote,
  Size size = const Size(390, 844),
  double scale = 1,
  Duration availabilityOpensIn = const Duration(days: -1),
  bool canRespond = true,
  String convocationState = 'published',
  String? matchesError,
  Fake? fake,
  bool predictionSaved = false,
  bool admin = false,
  ClubSubscription? subscription,
  Set<ClubModule> modulesOff = const {},
  List<HistoricalMatchResult> history = const [],
}) async {
  tester.view
    ..physicalSize = Size(size.width * 2, size.height * 2)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final players = [
    for (var i = 0; i < 10; i++)
      {
        'participant_id': 'p$i',
        'first_name': 'J$i',
        'last_name': 'X',
        'status': 'available',
        'convocation_status': 'convoked',
      },
  ];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        isAdminViewProvider.overrideWithValue(admin),
        clubSubscriptionProvider.overrideWith((ref) async => subscription),
        clubStartProgressProvider.overrideWith(
          (ref, hasMatches) async => ClubStartProgress(
            hasLogo: false,
            hasOpenSeason: false,
            hasMatches: hasMatches,
            activeMembers: 1,
          ),
        ),
        authControllerProvider.overrideWith(
          (ref) => FakeAuth(),
        ),
        matchesControllerProvider
            .overrideWith((ref) => fake ?? Fake(matches, error: matchesError)),
        allHistoricalMatchesProvider
            .overrideWith((ref) => Stream.value(history)),
        sportsManagementEnabledProvider.overrideWithValue(true),
        onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
        clubEventsProvider.overrideWith((ref) => Stream.value(const [])),
        clubModuleEnabledProvider
            .overrideWith((ref, mod) => !modulesOff.contains(mod)),
        myMatchAvailabilityProvider.overrideWith(
          (ref, id) async => MatchAvailability(
            matchId: id,
            participantId: 'me',
            seasonPlayerId: 'sp',
            isEligible: true,
            status: MatchAvailabilityStatus.noResponse,
            privateComment: null,
            updatedAt: null,
            availabilityState: 'open',
            opensAt: now.add(availabilityOpensIn),
            kickoffAt: now.add(const Duration(hours: 3)),
            canRespond: canRespond,
            compositionState: 'draft',
          ),
        ),
        matchAvailabilityBoardProvider.overrideWith(
          (ref, id) async => MatchAvailabilityBoard.fromRpc({
            'match_id': id,
            'kickoff_at': now.add(const Duration(hours: 3)).toIso8601String(),
            'availability_opens_at':
                now.subtract(const Duration(days: 1)).toIso8601String(),
            'squad_size_limit': 14,
            'convocation_state': convocationState,
            'players': players,
          }),
        ),
        matchKitSnapshotProvider.overrideWith((ref, id) async => null),
        avatarsDuMatchProvider.overrideWith((ref, id) async => const {}),
        sportMotmVoteProvider.overrideWith((ref, id) async => vote),
        inlineMatchPredictionProvider.overrideWith(
          (ref, id) async => MatchPredictionItem(
            matchId: id,
            opponentName: 'TOAC Foot',
            kickoffAt: now.add(const Duration(days: 4)),
            status: 'a_venir',
            scoreOwn: 1,
            scoreOpponent: 0,
            isFilled: predictionSaved,
            oddsWin: 2,
            oddsDraw: 3,
            oddsLoss: 4,
            actualScoreOwn: null,
            actualScoreOpponent: null,
          ),
        ),
      ],
      child: MediaQuery(
        data: MediaQueryData(
          size: size,
          devicePixelRatio: 2,
          textScaler: TextScaler.linear(scale),
        ),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const HomePage(),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const addr = 'Complexe sportif du TOAC - 20 Chemin de Garric - 31200';
  const lastAddr = 'Stade du dernier match - 31000 Toulouse';
  final past = now.subtract(const Duration(days: 8));

  testWidgets(
      'dernier match : score au milieu, adversaire en premier à '
      'l’extérieur, Homme du match', (tester) async {
    await pumpHome(
      tester,
      [
        m('1', past, false, 2, 0, 'FC Booster', 'termine', address: lastAddr),
        m('2', now.add(const Duration(days: 4)), false, null, null, 'TOAC Foot',
            'a_venir',
            address: addr),
      ],
      vote: vote('closed'),
    );
    expect(find.text('Dernier match'), findsOneWidget);
    expect(find.text(lastAddr), findsOneWidget);
    // À l'extérieur, le score suit l'ordre des noms : eux d'abord.
    expect(find.text('0 – 2'), findsOneWidget);
    expect(find.textContaining('Homme du match'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'prochain match : heure et adresse visibles, plus de compte à '
      'rebours', (tester) async {
    await pumpHome(tester, [
      m('1', past, true, 2, 0, 'FC Booster', 'termine'),
      m('2', now.add(const Duration(days: 4)), true, null, null, 'TOAC Foot',
          'a_venir',
          address: addr),
    ]);
    expect(find.text('Prochain match'), findsOneWidget);
    expect(find.text(addr), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d{2}h\d{2}')), findsWidgets);
    expect(find.textContaining('Dans '), findsNothing);
    expect(find.text('Prono'), findsOneWidget);
    expect(joueurs, findsOneWidget);
  });

  testWidgets('le bouton Prono reste rouge tant que le prono n’est pas fait',
      (tester) async {
    for (final fait in [false, true]) {
      await pumpHome(
        tester,
        [
          m('2', now.add(const Duration(days: 4)), true, null, null,
              'TOAC Foot', 'a_venir'),
        ],
        predictionSaved: fait,
      );
      expect(rouge(tester, 'Info'), isFalse);
      expect(rouge(tester, 'Prono'), !fait);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('pronos pas encore ouverts : pas de bouton Prono',
      (tester) async {
    await pumpHome(
      tester,
      [
        m('1', past, true, 2, 0, 'FC Booster', 'termine'),
        m('2', now.add(const Duration(days: 20)), true, null, null, 'TOAC Foot',
            'a_venir'),
      ],
      availabilityOpensIn: const Duration(days: 12),
    );
    expect(find.text('Prochain match'), findsOneWidget);
    expect(find.text('Prono'), findsNothing);
    expect(joueurs, findsOneWidget);
  });

  testWidgets('vote ouvert : un bouton pour voter', (tester) async {
    await pumpHome(
      tester,
      [m('1', past, true, 1, 1, 'FC Booster', 'termine')],
      vote: vote('open'),
    );
    expect(find.text('Voter pour l’HDM'), findsOneWidget);
    expect(find.text('Pas de match programmé'), findsOneWidget);
  });

  testWidgets('vote coupé par le club : l’accueil le cache', (tester) async {
    await pumpHome(
      tester,
      [m('1', past, true, 1, 1, 'FC Booster', 'termine')],
      vote: vote('open'),
      modulesOff: {ClubModule.manOfTheMatch},
    );
    expect(find.textContaining('Voter'), findsNothing);
  });

  testWidgets('tri dernier/prochain : heure du serveur, pas celle du téléphone',
      (tester) async {
    // Le téléphone retarde de 10 jours sur le serveur : un match « dans 4
    // jours » pour lui est déjà joué pour le serveur.
    final base = DateTime.now();
    ServerClock.calibrate(
      serverNow: base.add(const Duration(days: 10)),
      sentAt: base,
      receivedAt: base,
    );
    addTearDown(ServerClock.reset);
    await pumpHome(tester, [
      m('1', now.add(const Duration(days: 4)), false, null, null, 'TOAC Foot',
          'a_venir'),
    ]);
    expect(find.text('Pas de match programmé'), findsOneWidget);
  });

  group('matchs passés ajoutés par le club', () {
    HistoricalMatchResult added(int daysAgo, int own, int opponent) =>
        HistoricalMatchResult(
          id: 'h$daysAgo',
          date: now.subtract(Duration(days: daysAgo)),
          opponentName: 'US Revel',
          ownScore: own,
          opponentScore: opponent,
          isHome: true,
          matchType: 'championnat',
        );

    testWidgets('club qui commence en cours de saison', (tester) async {
      await pumpHome(
        tester,
        const [],
        history: [added(16, 0, 2), added(9, 3, 1), added(2, 2, 2)],
        vote: vote('open'),
      );
      expect(find.text('Aucun match pour le moment.'), findsNothing);
      expect(find.text('Dernier match'), findsOneWidget);
      expect(find.text('2 – 2'), findsOneWidget);
      // Pas de vote de l'Homme du match sur un match passé.
      expect(find.textContaining('Voter'), findsNothing);
      expect(find.text('Pas de match programmé'), findsOneWidget);
    });

    testWidgets('le plus récent des deux est le dernier', (tester) async {
      final played = m('1', past, true, 4, 0, 'FC Booster', 'termine');
      await pumpHome(tester, [played], history: [added(20, 1, 1)]);
      expect(find.text('4 – 0'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await pumpHome(tester, [played], history: [added(1, 1, 1)]);
      expect(find.text('1 – 1'), findsOneWidget);
    });
  });

  testWidgets('aucun match : message simple', (tester) async {
    await pumpHome(tester, []);
    expect(find.text('Aucun match pour le moment.'), findsOneWidget);
    expect(find.text('Bien démarrer'), findsNothing);
  });

  testWidgets('nouvel admin sans match : le guide de départ dès l’accueil',
      (tester) async {
    for (final (size, scale) in const [
      (Size(390, 844), 1.0),
      (Size(320, 568), 2.0),
    ]) {
      await pumpHome(tester, [], admin: true, size: size, scale: scale);
      expect(find.text('Bien démarrer'), findsOneWidget);
      expect(find.text('Créer la saison'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('premier match créé : le guide reste, il manque les joueurs',
      (tester) async {
    await pumpHome(
      tester,
      [
        m('1', now.add(const Duration(days: 1)), true, null, null, 'US Revel',
            'a_venir'),
      ],
      admin: true,
    );
    expect(find.text('Inviter les joueurs'), findsOneWidget);
    expect(find.text('Prochain match'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin avec un match joué : l’accueil habituel, sans le guide',
      (tester) async {
    await pumpHome(
      tester,
      [m('1', past, true, 2, 1, 'TOAC Foot', 'termine')],
      admin: true,
    );
    expect(find.text('Bien démarrer'), findsNothing);
  });

  testWidgets('réseau coupé : on le dit et on peut réessayer', (tester) async {
    final fake = Fake(const [], error: 'Connexion impossible.');
    await pumpHome(tester, const [], fake: fake);
    expect(find.text('Aucun match pour le moment.'), findsNothing);
    expect(find.textContaining('charger les matchs.'), findsOneWidget);
    final avant = fake.loads;
    await tester.tap(find.text('Réessayer'));
    await tester.pump();
    expect(fake.loads, avant + 1);
  });

  testWidgets('match en cours : En direct, sans compte des joueurs',
      (tester) async {
    await pumpHome(tester, [
      m('1', past, true, 2, 0, 'FC Booster', 'termine'),
      m('2', now.subtract(const Duration(minutes: 30)), true, null, null,
          'FC Rouffiac', 'a_venir',
          live: 'running'),
    ]);
    expect(find.text('En direct'), findsOneWidget);
    expect(joueurs, findsNothing);
  });

  testWidgets('adresse longue : la toucher la montre en entier',
      (tester) async {
    const long = 'Complexe sportif du TOAC - 20 Chemin de Garric - 31200 - '
        'Toulouse - Entrée par le parking visiteurs';
    await pumpHome(
      tester,
      [
        m('1', past, true, 2, 0, 'FC Booster', 'termine', address: long),
        m('2', now.add(const Duration(days: 4)), true, null, null, 'TOAC Foot',
            'a_venir',
            address: long),
      ],
      size: const Size(375, 667),
    );
    // Même raccourcie, elle est lue en entier, et la toucher l'ouvre.
    final adresse = find.bySemanticsLabel(RegExp(RegExp.escape(long)));
    expect(adresse, findsWidgets);
    await tester.tap(adresse.first);
    await tester.pumpAndSettle();
    expect(find.textContaining(long), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('petit écran et texte agrandi : rien ne déborde', (tester) async {
    await pumpHome(
      tester,
      [
        m('1', past, false, 0, 3, 'Association Sportive Toulouse Métropole',
            'termine'),
        m('2', now.add(const Duration(days: 1)), false, null, null,
            'Racing Club Saint-Jean Blagnac Football Loisir', 'a_venir',
            address: addr),
      ],
      vote: vote('open'),
      size: const Size(360, 640),
      scale: 1.3,
    );
    expect(tester.takeException(), isNull);
  });

  group('rappel d’abonnement', () {
    ClubSubscription sub(
      ClubSubscriptionState state, {
      int days = 0,
      DateTime? end,
      DateTime? suspension,
    }) =>
        ClubSubscription(
          state: state,
          trialEndsAt: null,
          trialDaysLeft: days,
          currentPeriodEnd: end,
          billablePlayers: 0,
          basePriceCents: 7900,
          yearlyAmountCents: 7900,
          suspensionOn: suspension,
        );
    final matches = [m('1', past, true, 2, 0, 'FC Booster', 'termine')];
    const notice = Key('home-subscription-notice');

    test('un message seulement quand il faut agir', () {
      final today = DateTime.utc(2026, 12, 22, 12);
      final suspension = DateTime.utc(2026, 12, 28, 12);
      String? message(ClubSubscription value) =>
          HomeSubscriptionNotice.messageFor(value, today);

      expect(message(sub(ClubSubscriptionState.trial, days: 20)), isNull);
      expect(message(sub(ClubSubscriptionState.canceled)), isNull);
      expect(
        message(sub(ClubSubscriptionState.active,
            end: today.add(const Duration(days: 40)))),
        isNull,
      );
      expect(
        message(sub(ClubSubscriptionState.active,
            end: today.add(const Duration(days: 5)))),
        'L’abonnement se termine le 27/12/2026.',
      );
      expect(
        message(sub(ClubSubscriptionState.active,
            end: today.subtract(const Duration(days: 2)),
            suspension: suspension)),
        'L’abonnement est terminé depuis le 20/12/2026. Sans paiement, '
        'l’accès du club sera suspendu à partir du 28/12/2026.',
      );
      expect(message(sub(ClubSubscriptionState.trialEnding, days: 3)),
          'Essai gratuit : encore 3 jours.');
      expect(message(sub(ClubSubscriptionState.trialEnding, days: 1)),
          'Dernier jour d’essai gratuit.');
      expect(
        message(sub(ClubSubscriptionState.toPay, suspension: suspension)),
        'L’essai gratuit est terminé. Sans paiement, l’accès du club sera '
        'suspendu à partir du 28/12/2026.',
      );
      expect(
        message(sub(ClubSubscriptionState.pastDue, suspension: suspension)),
        startsWith('Un paiement reste à régulariser. Sans paiement'),
      );
    });

    testWidgets('l’administrateur le voit, pas le joueur', (tester) async {
      await pumpHome(tester, matches,
          admin: true, subscription: sub(ClubSubscriptionState.toPay));
      expect(find.byKey(notice), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await pumpHome(tester, matches,
          subscription: sub(ClubSubscriptionState.toPay));
      expect(find.byKey(notice), findsNothing);
    });
  });

  test('séries de l’équipe : victoires et matchs sans défaite d’affilée', () {
    MatchModel g(int day, int a, int b, {String type = 'championnat'}) =>
        m('$day', DateTime(2026, 1, day), true, a, b, 'X', 'termine',
            type: type);
    final streaks = teamStreaks([
      g(1, 0, 2),
      g(2, 1, 1),
      g(3, 3, 0),
      g(4, 2, 1),
      g(5, 0, 5, type: 'entre_nous'), // ignoré
    ]);
    expect(streaks.wins, 2);
    expect(streaks.unbeaten, 3);
    expect(teamStreaks(const []).wins, 0);
  });

  group('les boutons du match', () {
    testWidgets('réponses ouvertes : les quatre écrans et la réponse',
        (tester) async {
      await pumpHome(tester, [
        m('1', past, true, 3, 1, 'FC Booster', 'termine', address: lastAddr),
        m('2', now.add(const Duration(days: 4)), true, null, null, 'TOAC Foot',
            'a_venir',
            address: addr),
      ]);
      expect(tester.takeException(), isNull);
      for (final t in ['Info', 'Effectif', 'Compo', 'Prono', 'Présent']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text(addr), findsOneWidget);
      expect(find.text('3 – 1'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('10 joueurs sur 14 places')),
          findsOneWidget);
    });

    testWidgets('pas encore ouvert : seul Info, et quand ça ouvre',
        (tester) async {
      await pumpHome(
        tester,
        [
          m('2', now.add(const Duration(days: 9)), true, null, null,
              'TOAC Foot', 'a_venir',
              address: addr),
        ],
        availabilityOpensIn: const Duration(days: 3),
        canRespond: false,
      );
      expect(find.text('Info'), findsOneWidget);
      expect(find.text('Compo'), findsNothing);
      expect(find.text('Présent'), findsNothing);
      expect(find.textContaining('Les présences et les pronos ouvrent le '),
          findsOneWidget);
    });

    testWidgets('aucun match, et réseau coupé', (tester) async {
      await pumpHome(tester, const []);
      expect(find.text('Aucun match pour le moment.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      final fake = Fake(const [], error: 'x');
      await pumpHome(tester, const [], fake: fake);
      final avant = fake.loads;
      await tester.tap(find.text('Réessayer'));
      expect(fake.loads, avant + 1);
    });

    testWidgets('petit téléphone, texte très agrandi : rien ne déborde',
        (tester) async {
      await pumpHome(
        tester,
        [
          m('1', past, false, 0, 2, 'Association Sportive de la Vallée',
              'termine',
              address: lastAddr),
          m('2', now.add(const Duration(days: 4)), false, null, null,
              'Association Sportive et Culturelle de la Vallée', 'a_venir',
              address: addr),
        ],
        vote: vote('open'),
        size: const Size(320, 568),
        scale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(
          find.text('Voter pour l’HDM', skipOffstage: false), findsOneWidget);
    });
  });
}
