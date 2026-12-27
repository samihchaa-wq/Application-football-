import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/fiche_match_differee.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/home/presentation/home_last_notification.dart';
import 'package:petit_filet/features/home/presentation/home_page.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/data/historical_match_detail_repository.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/historical_match_detail_page.dart';
import 'package:petit_filet/features/matches/presentation/match_details_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability.dart';
import 'package:petit_filet/features/sports_management/domain/availability_reminder_models.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/presentation/match_lineup_page.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/reperes_nuit.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'match_fini_outils.dart';
import 'photo_outils.dart';

class _Auth extends StateNotifier<AuthState> implements AuthController {
  _Auth() : super(const AuthState(isLoading: false));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Matchs extends StateNotifier<MatchesState> implements MatchesController {
  _Matchs(List<MatchModel> m) : super(MatchesState(matches: m));
  @override
  Future<void> load({
    String? seasonId,
    bool allSeasons = false,
    bool forceRefresh = false,
  }) async {}
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// La liste des matchs du responsable arrive une seconde après sa fiche ;
/// l'effectif, lui, n'arrive jamais.
class _Listes implements SportWaitlistRepository {
  @override
  Future<List<AdminSportMatch>> fetchUpcomingMatches() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    return [
      AdminSportMatch(id: 'm2', opponentName: 'Adverse', kickoffAt: _quand),
    ];
  }

  @override
  Future<MatchConvocations> fetchMatchConvocations(String matchId) =>
      Completer<MatchConvocations>().future;
  @override
  Future<AvailabilityReminderSummary> fetchReminderSummary(String matchId) =>
      Completer<AvailabilityReminderSummary>().future;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Compos implements MatchCompositionRepository {
  @override
  Future<MatchComposition?> fetchAdminComposition(String matchId) =>
      Completer<MatchComposition?>().future;
  @override
  Future<FinishedBenchHistory> fetchFinishedBenchHistory(String matchId) =>
      Completer<FinishedBenchHistory>().future;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _la = DateTime.now();
final _quand = _la.add(const Duration(days: 3));
final _joue = _la.subtract(const Duration(days: 6));
const _adresse = 'Stade du Moulin, 12 rue des Peupliers, 00000 Valbrume';

MatchModel _match(String id, DateTime quand, {int? nous, int? eux}) =>
    MatchModel(
      id: id,
      seasonId: 's',
      opponentId: 'o',
      kickoffAt: quand,
      isHome: false,
      plannedDurationMinutes: 90,
      status: nous == null ? 'a_venir' : 'termine',
      ownScore: nous,
      opponentScore: eux,
      opponentName: 'Racing Club des Hauts-de-Brume',
      matchType: 'championnat',
      address: _adresse,
    );

/// [lent] : la fiche du match n'arrive pas tout de suite. [passe] : le dernier
/// match a été ajouté après coup par le club.
List<Override> _donnees({
  Duration lent = Duration.zero,
  bool passe = false,
  MatchAvailabilityStatus reponse = MatchAvailabilityStatus.available,
  bool indisponible = false,
  bool responsable = false,
  Duration ouverture = const Duration(days: -1),
}) =>
    [
      isAdminViewProvider.overrideWithValue(responsable),
      sportWaitlistRepositoryProvider.overrideWithValue(_Listes()),
      matchCompositionRepositoryProvider.overrideWithValue(_Compos()),
      myClubAccessProvider.overrideWith((ref) async => const ClubAccess()),
      clubSubscriptionProvider.overrideWith((ref) async => null),
      clubStartProgressProvider.overrideWith(
        (ref, hasMatches) async => ClubStartProgress(
          hasLogo: false,
          hasOpenSeason: true,
          hasMatches: hasMatches,
          activeMembers: 12,
        ),
      ),
      authControllerProvider.overrideWith((ref) => _Auth()),
      statisticsPeriodProvider.overrideWith(
        (ref, period) async => StatisticsPeriodData(
          period: period,
          label: 'Saison',
          players: const [],
        ),
      ),
      matchesControllerProvider.overrideWith(
        (ref) => _Matchs([
          _match('m1', _joue, nous: 2, eux: 1),
          _match('m2', _quand),
        ]),
      ),
      allHistoricalMatchesProvider.overrideWith(
        (ref) => Stream.value([
          if (passe)
            HistoricalMatchResult(
              id: 'h1',
              date: _la.subtract(const Duration(days: 2)),
              hasTime: true,
              opponentName: 'FC Pont-Merlan',
              ownScore: 0,
              opponentScore: 0,
              isHome: true,
              address: _adresse,
              matchType: 'amical',
            ),
        ]),
      ),
      historicalMatchDetailProvider.overrideWith((ref, id) async => null),
      matchDetailsProvider.overrideWith((ref, id) async {
        if (lent > Duration.zero) await Future<void>.delayed(lent);
        return MatchDetailsData(
          matchId: id,
          opponentId: 'o',
          opponentName: 'Racing Club des Hauts-de-Brume',
          isInternal: false,
          kickoffAt: _joue,
          status: 'termine',
          resultValidatedAt: _joue.add(const Duration(hours: 3)),
          location: 'exterieur',
          address: _adresse,
          matchType: 'championnat',
          championshipRound: null,
          scoreOwn: 2,
          scoreOpponent: 1,
          oddsWin: null,
          oddsDraw: null,
          oddsLoss: null,
          predictionParticipantCount: 0,
          headToHead: const [],
          predictions: const [],
        );
      }),
      publishedMatchCompositionProvider.overrideWith(
        (ref, id) async => id == 'm1'
            ? MatchComposition.tryFromRpc(
                compoDuMatch(id, finie: true, hdm: 'Tiago'),
              )
            : null,
      ),
      matchGoalActionsProvider.overrideWith(
        (ref, id) async => [
          for (final (i, b) in butsDuMatch.indexed)
            MatchGoalAction.fromJson(b, i),
        ],
      ),
      sportsManagementRoutingStateProvider.overrideWithValue(true),
      sportsManagementEnabledProvider.overrideWithValue(true),
      onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
      clubEventsProvider.overrideWith((ref) => Stream.value(const [])),
      clubModuleEnabledProvider
          .overrideWith((ref, module) => module != ClubModule.weather),
      clubModulesProvider
          .overrideWith((ref) async => const ClubModules.allEnabled()),
      myMatchAvailabilityProvider.overrideWith(
        (ref, id) async => MatchAvailability(
          matchId: id,
          participantId: 'p0',
          seasonPlayerId: 'sp',
          isEligible: true,
          status: reponse,
          privateComment: null,
          updatedAt: null,
          availabilityState: 'open',
          opensAt: _la.add(ouverture),
          kickoffAt: _quand,
          canRespond: ouverture.isNegative && !indisponible,
          compositionState: 'draft',
          unavailabilityStartsOn: indisponible ? _la : null,
          unavailabilityEndsOn:
              indisponible ? _la.add(const Duration(days: 8)) : null,
        ),
      ),
      matchAvailabilityBoardProvider.overrideWith(
        (ref, id) async => MatchAvailabilityBoard.fromRpc({
          'match_id': id,
          'kickoff_at': _quand.toIso8601String(),
          'availability_opens_at':
              _la.subtract(const Duration(days: 1)).toIso8601String(),
          'squad_size_limit': 14,
          'convocation_state': 'published',
          'players': [
            for (var i = 0; i < 12; i++)
              {
                'participant_id': 'p$i',
                'first_name': 'Joueur$i',
                'last_name': 'X',
                'status': 'available',
                'convocation_status': 'convoked',
              },
          ],
        }),
      ),
      matchKitSnapshotProvider.overrideWith((ref, id) async => null),
      avatarsDuMatchProvider.overrideWith((ref, id) async => const {}),
      lastNotificationProvider.overrideWith((ref) async => null),
      sportMotmVoteProvider.overrideWith((ref, id) async => null),
      inlineMatchPredictionProvider.overrideWith((ref, id) async => null),
      myArmoireProvider.overrideWith(
        (ref) async => const Armoire(validated: [], inProgress: [], locked: []),
      ),
      matchCoreProvider.overrideWith((ref, id) async {
        if (lent > Duration.zero) await Future<void>.delayed(lent);
        return MatchCore(
          kickoffAt: _quand,
          address: _adresse,
          opponentId: 'o',
          status: 'a_venir',
          location: 'exterieur',
          opponentName: 'Racing Club des Hauts-de-Brume',
          availabilityOpensAt: _la.add(ouverture),
        );
      }),
      matchDetailedInfoProvider.overrideWith(
        (ref, id) async {
          final info = await ref.watch(matchInfoProvider(id).future);
          return MatchInfo(
            kickoffAt: info.kickoffAt,
            address: info.address,
            matchType: info.matchType,
            lastEncounters: [
              MatchEncounter(
                ownScore: 2,
                opponentScore: 1,
                date: _la.subtract(const Duration(days: 200)),
              ),
            ],
          );
        },
      ),
    ];

/// [iphone] : Safari, où les pages n'ont pas de glissement.
GoRouter _routeur({bool iphone = false}) => GoRouter(
      initialLocation: '/accueil',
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
                  path: '/accueil',
                  pageBuilder: (_, __) =>
                      const NoTransitionPage(child: HomePage()),
                ),
              ],
            ),
            StatefulShellBranch(
              initialLocation: '/matches',
              routes: [
                GoRoute(
                  path: '/matches',
                  builder: (_, __) => const Text('Le calendrier'),
                ),
                GoRoute(
                  path: '/matches/:matchId',
                  pageBuilder: (_, state) => pageFicheMatch(
                    state,
                    matchId: state.pathParameters['matchId']!,
                    net: iphone,
                    child: MatchDetailsPage(
                      matchId: state.pathParameters['matchId']!,
                    ),
                  ),
                ),
                GoRoute(
                  path: '/matches/history/:matchId',
                  pageBuilder: (_, state) => pageFicheMatch(
                    state,
                    matchId: state.pathParameters['matchId']!,
                    net: iphone,
                    child: HistoricalMatchDetailPage(
                      matchId: state.pathParameters['matchId']!,
                    ),
                  ),
                ),
                GoRoute(
                  path: '/matches/:matchId/lineup',
                  pageBuilder: (_, state) => FicheMatchDifferee.page(state),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/stats',
                  builder: (_, __) => const Text('Les stats'),
                ),
              ],
            ),
          ],
        ),
      ],
    );

/// L'accueil est ouvert et a tout reçu. La pelouse des essais ne peint pas sa
/// date dans l'herbe : on lui prête celle du match.
Future<DepartNuit> _accueil(
  WidgetTester t,
  List<Override> donnees, {
  bool peinte = true,
  double hauteur = 845,
  bool iphone = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  ClubIdentity.set(name: 'Étoile Sportive de Valbrume', shortName: 'ESV');
  telephone(t, hauteur);
  await t.pumpWidget(
    appli(
      const SizedBox(),
      reglages: donnees,
      routeur: _routeur(iphone: iphone),
    ),
  );
  await attends(t, 20);
  expect(FicheMatchDifferee.prete, isTrue,
      reason: 'L’accueil prépare la fiche');
  final depart = DepartNuit.de(t.element(find.byType(Pelouse)));
  expect(depart, isNotNull, reason: 'L’accueil ne prête pas sa bulle');
  final l = _quand.toClub();
  if (peinte) {
    depart!.motsPeints = () => [
          for (final (i, mot) in [
            const [
              'Lundi',
              'Mardi',
              'Mercredi',
              'Jeudi',
              'Vendredi',
              'Samedi',
              'Dimanche',
            ][l.weekday - 1],
            nuitJourDeMatch(l),
            '${'${l.hour}'.padLeft(2, '0')}h${'${l.minute}'.padLeft(2, '0')}',
          ].indexed)
            (mot: mot, milieu: Offset(185, 230.0 + 34 * i), taille: 33),
        ];
  }
  return depart!;
}

Finder _dans(Type page, Finder f) =>
    find.descendant(of: find.byType(page), matching: f);

/// Touche « Info » sur l'accueil, jusqu'à la première image du trajet.
Future<void> _part(WidgetTester t) async {
  await t.tap(find.text('Info').first);
  await t.pump();
  await t.pump();
}

ArriveeNuit? _arrivee(WidgetTester t, [Type page = MatchLineupPage]) =>
    ArriveeNuit.de(t.element(_dans(page, find.byType(NuitPage))));

/// Ce que contient ce morceau, là où on le voit.
Finder _morceau(Type page, PieceNuit piece) => find
    .descendant(
      of: _dans(
        page,
        find.byWidgetPredicate((w) => w is MorceauNuit && w.piece == piece),
      ),
      matching: find.byType(Material),
    )
    .first;

/// Touche la bulle du dernier match, jusqu'à la première image du trajet.
Future<void> _toucheLeDernier(WidgetTester t) async {
  await t.tap(find.text('Dernier match'));
  await t.pump();
  await t.pump();
}

int _allume(WidgetTester t) =>
    t.widget<ShellBottomNav>(find.byType(ShellBottomNav)).selectedIndex;

/// Où l'on voit [f], trajet compris.
Matcher _ici(Rect r) => rectMoreOrLessEquals(r, epsilon: .6);

void main() {
  for (final (nom, donnees, morceaux) in [
    ('avec sa réponse', _donnees(), ['Présent', 'Absent', _adresse]),
    (
      'avant l’ouverture',
      _donnees(ouverture: const Duration(days: 2)),
      [_adresse],
    ),
    ('indisponible', _donnees(indisponible: true), [_adresse]),
    (
      'pour un responsable',
      _donnees(responsable: true),
      ['Présent', 'Absent', _adresse],
    ),
  ]) {
    photographie('L’accueil devient la fiche du match, $nom', (t) async {
      await _accueil(t, donnees);
      Finder accueil(String texte) => _dans(HomePage, find.text(texte)).first;
      Finder fiche(String texte) => _dans(MatchLineupPage, find.text(texte));
      // Sur le petit téléphone, l'adresse n'est pas coupée au même endroit sur
      // les deux écrans : elle s'efface, puis réapparaît.
      if (t.view.physicalSize.width < 780) morceaux.remove(_adresse);
      final avant = {
        for (final m in morceaux) m: t.getRect(accueil(m)),
      };
      await photo(t, 'passage-$nom-accueil');

      await _part(t);
      expect(_arrivee(t), isNotNull);
      for (final m in morceaux) {
        // Au premier instant, celui de la fiche est là où était l'autre.
        expect(
          t.getRect(fiche(m)).topLeft,
          offsetMoreOrLessEquals(avant[m]!.topLeft, epsilon: 1.5),
          reason: m,
        );
      }
      await photo(t, 'passage-$nom-000');
      for (final ms in [140, 280, 420, 540]) {
        await t.pump(Duration(milliseconds: ms == 540 ? 120 : 140));
        await photo(t, 'passage-$nom-$ms');
      }
      await attends(t, 5);
      final apres = {for (final m in morceaux) m: t.getRect(fiche(m))};
      await photo(t, 'passage-$nom-fiche');

      // Ouverte d'ailleurs, la fiche est exactement la même.
      final contexte = t.element(find.byType(MatchLineupPage));
      GoRouter.of(contexte).go('/matches/m2/lineup?section=info');
      await attends(t, 8);
      expect(_arrivee(t), isNull);
      for (final m in morceaux) {
        expect(t.getRect(fiche(m)), _ici(apres[m]!), reason: m);
      }
    });
  }

  photographie('Retour : la fiche redevient l’accueil', (t) async {
    final depart = await _accueil(t, _donnees());
    final pelouse = t.element(find.byType(Pelouse));
    final present = t.getRect(_dans(HomePage, find.text('Présent')).first);
    await _part(t);
    await attends(t, 6);

    await t.tap(find.bySemanticsLabel('Retour'));
    await t.pump();
    await t.pump();
    expect(depart.avance.status, AnimationStatus.reverse);
    await photo(t, 'passage-retour-000');
    await t.pump(const Duration(milliseconds: 280));
    await photo(t, 'passage-retour-280');
    await attends(t, 5);
    expect(find.byType(MatchLineupPage), findsNothing);
    expect(t.element(find.byType(Pelouse)), same(pelouse));
    expect(
      t.getRect(_dans(HomePage, find.text('Présent')).first),
      _ici(present),
    );
  });

  photographie('Par le menu : Calendrier, puis Accueil, sans rejouer le trajet',
      (t) async {
    final depart = await _accueil(t, _donnees());
    await _part(t);
    await attends(t, 6);
    Finder menu(String nom) => find.descendant(
        of: find.byType(ShellBottomNav), matching: find.text(nom));
    await t.tap(menu('Calendrier'));
    await attends(t, 6);
    expect(find.text('Le calendrier'), findsOneWidget);
    await t.tap(menu('Accueil'));
    await t.pump();
    await t.pump();
    expect(find.text('Prochain match'), findsOneWidget);
    expect(depart.avance.status, AnimationStatus.dismissed);
    await attends(t, 6);
    expect(find.byType(MatchLineupPage), findsNothing);
  });

  photographie('Changer d’onglet, puis revenir : l’accueil', (t) async {
    await _accueil(t, _donnees());
    await _part(t);
    await attends(t, 6);
    await t.tap(_dans(MatchLineupPage, find.text('Effectif')).first);
    await attends(t, 8);
    expect(
      GoRouterState.of(t.element(find.byType(MatchLineupPage)))
          .uri
          .queryParameters['section'],
      'effectif',
    );
    await t.tap(find.bySemanticsLabel('Retour'));
    await attends(t, 8);
    expect(find.byType(MatchLineupPage), findsNothing);
    expect(find.text('Prochain match'), findsOneWidget);
  });

  photographie('Le menu allume Calendrier dès que la fiche s’ouvre', (t) async {
    await _accueil(t, _donnees());
    expect(_allume(t), 0);
    await _part(t);
    expect(_allume(t), 1);
    await attends(t, 6);
    await t.tap(find.bySemanticsLabel('Retour'));
    await t.pump();
    await t.pump();
    expect(_allume(t), 0);
    await attends(t, 6);
  });

  photographie('Sans ses données, la fiche s’ouvre comme les autres',
      (t) async {
    await _accueil(t, _donnees(lent: const Duration(minutes: 1)));
    await _part(t);
    expect(_arrivee(t), isNull);
    await t.pump(const Duration(minutes: 1));
  });

  photographie('Moins d’animations : aucun trajet', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _accueil(t, _donnees());
    await _part(t);
    expect(_arrivee(t), isNull);
  });

  for (final (nom, passe, page, score) in [
    ('', false, MatchDetailsPage, '1 – 2'),
    (' passé', true, HistoricalMatchDetailPage, '0 – 0'),
  ]) {
    photographie('La bulle du dernier match$nom monte et devient sa fenêtre',
        (t) async {
      if (!nouveau) return;
      await _accueil(t, _donnees(passe: passe));
      await t.ensureVisible(find.text(score));
      await t.pump();
      final bulle = t.getRect(_morceau(HomePage, PieceNuit.dernier));
      final depart = t.getCenter(find.text(score));
      await photo(t, 'montee$nom-accueil');

      await _toucheLeDernier(t);
      expect(_arrivee(t, page), isA<MonteeNuit>());
      expect(_allume(t), 1, reason: 'Calendrier');
      final fenetre = _morceau(page, PieceNuit.fenetre);
      Offset tiret() => t.getCenter(_dans(page, find.text('–')).first);
      expect(
        t.getRect(fenetre).topLeft,
        offsetMoreOrLessEquals(bulle.topLeft, epsilon: .6),
      );
      expect(
        t.getRect(fenetre).width,
        moreOrLessEquals(bulle.width, epsilon: .6),
      );
      // Le tiret n'est pas tout à fait au milieu : « 1 » est plus étroit.
      expect(tiret(), offsetMoreOrLessEquals(depart, epsilon: 4));
      await photo(t, 'montee$nom-000');
      var avant = 0;
      for (final ms in [60, 120, 180, 240, 320, 420, 520, 610]) {
        await t.pump(Duration(milliseconds: ms - avant));
        avant = ms;
        await photo(t, 'montee$nom-$ms');
      }
      expect(find.text('Dernier match'), findsOneWidget);
      await attends(t, 20);
      expect(find.text('Dernier match'), findsNothing);
      final apres = (t.getRect(fenetre), tiret());
      await photo(t, 'montee$nom-fiche');

      // Ouverte d'ailleurs, la fiche est exactement la même.
      final contexte = t.element(find.byType(page));
      GoRouter.of(contexte).go(passe ? '/matches/history/h1' : '/matches/m1');
      await attends(t, 8);
      expect(_arrivee(t, page), isNull);
      expect(t.getRect(fenetre), _ici(apres.$1));
      expect(tiret(), offsetMoreOrLessEquals(apres.$2, epsilon: .1));
      await t.pump(const Duration(days: 2));
    });
  }

  photographie('Retour : la fenêtre redescend dans la bulle du dernier match',
      (t) async {
    if (!nouveau) return;
    final depart = await _accueil(t, _donnees());
    final pelouse = t.element(find.byType(Pelouse));
    await t.ensureVisible(find.text('1 – 2'));
    await t.pump();
    final bulle = t.getRect(_morceau(HomePage, PieceNuit.dernier));
    await _toucheLeDernier(t);
    await attends(t, 20);

    await t.tap(find.bySemanticsLabel('Retour'));
    await t.pump();
    await t.pump();
    expect(depart.avance.status, AnimationStatus.reverse);
    expect(_allume(t), 0, reason: 'Accueil');
    await photo(t, 'montee-retour-000');
    var avant = 0;
    for (final ms in [120, 240, 320, 420, 520, 610]) {
      await t.pump(Duration(milliseconds: ms - avant));
      avant = ms;
      await photo(t, 'montee-retour-$ms');
    }
    expect(
      t.getRect(_morceau(MatchDetailsPage, PieceNuit.fenetre)).topLeft,
      offsetMoreOrLessEquals(bulle.topLeft, epsilon: 1),
    );
    await attends(t, 5);
    expect(find.byType(MatchDetailsPage), findsNothing);
    expect(t.element(find.byType(Pelouse)), same(pelouse));
    expect(t.getRect(_morceau(HomePage, PieceNuit.dernier)), _ici(bulle));
    await t.pump(const Duration(days: 2));
  });

  photographie('La couronne attend que la page soit posée pour tomber',
      (t) async {
    if (!nouveau) return;
    await _accueil(t, _donnees(), hauteur: 1400);
    double vue() => t
        .widget<Opacity>(
          find
              .descendant(
                of: find.byType(CouronneNuit),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    await _toucheLeDernier(t);
    for (var i = 0; i < 6; i++) {
      expect(vue(), 0, reason: '${100 * i} ms');
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 30));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(vue(), 1);
    await t.pump(const Duration(milliseconds: 500));
    // Au retour, elle ne repart pas.
    await t.tap(find.bySemanticsLabel('Retour'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(vue(), 1);
    await attends(t, 6);
    await t.pump(const Duration(days: 2));
  });

  photographie('Dernier match : sans ses données, il s’ouvre comme les autres',
      (t) async {
    if (!nouveau) return;
    await _accueil(t, _donnees(lent: const Duration(minutes: 1)));
    await t.ensureVisible(find.text('Dernier match'));
    await t.pump();
    await _toucheLeDernier(t);
    expect(_arrivee(t, MatchDetailsPage), isNull);
    await t.pump(const Duration(minutes: 1));
    await t.pump(const Duration(days: 2));
  });

  photographie('Dernier match : moins d’animations, aucun trajet', (t) async {
    if (!nouveau) return;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _accueil(t, _donnees());
    await t.ensureVisible(find.text('Dernier match'));
    await t.pump();
    await _toucheLeDernier(t);
    expect(_arrivee(t, MatchDetailsPage), isNull);
    await t.pump(const Duration(days: 2));
  });

  photographie('iPhone : le dernier match monte, sans autre glissement',
      (t) async {
    if (!nouveau) return;
    await _accueil(t, _donnees(), iphone: true);
    await t.ensureVisible(find.text('Dernier match'));
    await t.pump();
    await _toucheLeDernier(t);
    expect(_arrivee(t, MatchDetailsPage), isA<MonteeNuit>());
    await attends(t, 8);
    // Ouvert d'ailleurs : la page est là, puis partie, d'un coup.
    final routeur = GoRouter.of(t.element(find.byType(MatchDetailsPage)))
      ..go('/matches');
    await attends(t, 8);
    unawaited(routeur.push('/matches/m1'));
    await t.pump();
    await t.pump();
    expect(find.text('Le calendrier'), findsNothing);
    routeur.pop();
    await t.pump();
    await t.pump();
    expect(find.byType(MatchDetailsPage), findsNothing);
    await t.pump(const Duration(days: 2));
  });
}
