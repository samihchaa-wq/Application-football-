// L'accueil d'un faux club, avec les gens et les matchs des maquettes. Le
// terrain est le dessin simple : celui en 3D n'existe que dans un navigateur.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/badges/data/badge_inbox_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/match_live/data/match_live_repository.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';
import 'package:petit_filet/features/sports_management/data/internal_match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/data/player_identity_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_match_finalization_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';
import 'package:petit_filet/features/sports_management/domain/player_position_profiles.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/presentation/match_lineup_page.dart';
import 'package:petit_filet/features/weather/data/match_weather_repository.dart';
import 'package:petit_filet/features/weather/domain/match_weather.dart';

import 'effectif_outils.dart';

const tilleuls = 'Stade des Tilleuls, 4 rue du Lavoir';
const moulin = 'Stade Émile-Roux, 12 route du Moulin';

/// L'appli croit être à cette heure-là, jusqu'à la fin de l'essai.
void onEst(DateTime quand) {
  final la = DateTime.now();
  ServerClock.calibrate(serverNow: quand, sentAt: la, receivedAt: la);
  addTearDown(ServerClock.reset);
}

/// Un match à [dans] d'ici, ou à [quand] pile. [scoreDirect] : celui du
/// direct, sans compte rendu.
MatchModel unMatch(
  String id,
  Duration dans,
  String autre, {
  bool chezNous = true,
  int? nous,
  int? eux,
  int? journee,
  String adresse = tilleuls,
  String? direct,
  (int, int)? scoreDirect,
  DateTime? rdv,
  String? maillot,
  String type = 'championnat',
  DateTime? quand,
}) =>
    MatchModel(
      id: id,
      seasonId: 's',
      opponentId: 'o',
      kickoffAt: quand ?? ServerClock.now().add(dans),
      isHome: chezNous,
      plannedDurationMinutes: 90,
      status: nous == null ? 'a_venir' : 'termine',
      ownScore: nous,
      opponentScore: eux,
      opponentName: autre,
      matchType: type,
      championshipRound: journee,
      address: adresse,
      meetingAt: rdv,
      jerseyNote: maillot,
      liveState: direct,
      liveOwnScore: scoreDirect?.$1,
      liveOpponentScore: scoreDirect?.$2,
    );

/// Où en est le direct : « not_started », « running », « halftime »,
/// « finished ».
MatchLiveStateBundle unDirect(
  String etat, {
  int nous = 0,
  int eux = 0,
  int mi = 1,
  int secondes = 0,
}) =>
    MatchLiveStateBundle.fromRpc({
      'session_exists': etat != 'not_started',
      'state': etat,
      'planned_duration_minutes': 90,
      'half': mi,
      'elapsed_seconds': secondes,
      'running_since': etat == 'running'
          ? ServerClock.now().toUtc().toIso8601String()
          : null,
      'score_as_grinta': nous,
      'score_adverse': eux,
      'events': const <Object>[],
    });

/// La liste des matchs. [aRelire] : ce que répond la prochaine lecture ; null,
/// le réseau est coupé.
class ListeDesMatchs extends StateNotifier<MatchesState>
    implements MatchesController {
  ListeDesMatchs(List<MatchModel> matchs, {bool charge = false, String? panne})
      : super(MatchesState(matches: matchs, isLoading: charge, error: panne));

  List<MatchModel>? aRelire;
  int relue = 0;

  @override
  Future<void> load({
    String? seasonId,
    bool allSeasons = false,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) return;
    relue++;
    if (aRelire case final matchs?) state = MatchesState(matches: matchs);
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Direct extends MatchLiveStateController {
  _Direct(this.source);

  final ValueListenable<MatchLiveStateBundle> source;

  @override
  Future<MatchLiveStateBundle> build(String matchId) async {
    void suit() => state = AsyncData(source.value);
    source.addListener(suit);
    ref.onDispose(() => source.removeListener(suit));
    return source.value;
  }
}

class _LectureDuDirect implements MatchLiveRepository {
  _LectureDuDirect(this.source);

  final ValueListenable<MatchLiveStateBundle> source;

  @override
  Future<MatchLiveStateBundle> fetchLiveState(String matchId) async =>
      source.value;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth extends StateNotifier<AuthState> implements AuthController {
  _Auth() : super(const AuthState(isLoading: false));

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// La page du match [id], ouverte sur l'onglet [section], avec la barre du bas.
GoRouter pageDuMatch(String id, String section) => GoRouter(
      initialLocation: '/matches/$id/lineup?section=$section',
      routes: [
        ShellRoute(
          builder: (_, state, child) => Scaffold(
            body: SafeArea(child: child),
            bottomNavigationBar:
                ShellBottomNav(selectedIndex: 1, onSelect: (_) {}),
          ),
          routes: [
            GoRoute(
              path: '/matches',
              builder: (_, __) => const SizedBox(),
              routes: [
                GoRoute(
                  path: ':matchId/lineup',
                  builder: (_, state) => MatchLineupPage(
                    matchId: state.pathParameters['matchId']!,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );

/// Les données de l'accueil et de la fiche d'un match. [presents] sur [places]
/// places. [guide] : le club est tout neuf, et son administrateur regarde.
/// [absence] : le joueur s'est déclaré indisponible. [pronos] : là où le prono
/// se lit et s'enregistre. [details] : ce qu'on sait de l'adversaire.
/// [effectif] : qui joue, vu par un responsable si [admin]. [compo] : qui est
/// placé, ou [entreNous]. [postes] : où chacun a déjà joué. [temps] : la
/// météo du match. [coupe] : pas de réseau, les infos du match et la réponse ne
/// se lisent pas.
List<Override> reglagesAccueil(
  ListeDesMatchs liste, {
  ValueListenable<MatchLiveStateBundle>? direct,
  ClubStartProgress? guide,
  ClubSubscription? abonnement,
  SportMotmVote? vote,
  int presents = 14,
  int places = 16,
  bool repond = false,
  Duration ouvreDans = const Duration(days: -1),
  (DateTime, DateTime)? absence,
  List<MatchEncounter> rencontres = const [],
  bool meteo = true,
  PredictionsRepository? pronos,
  MatchDetailsData? details,
  UnEffectif? effectif,
  UneCompo? compo,
  UneCompoEntreNous? entreNous,
  Map<String, String> postes = const {},
  bool admin = false,
  MatchWeather? temps,
  bool Function()? coupe,
}) {
  final enDirect = direct ?? ValueNotifier(unDirect('not_started'));
  MatchModel de(String id) => liste.state.matches.firstWhere((m) => m.id == id);
  return [
    authControllerProvider.overrideWith((ref) => _Auth()),
    isAdminViewProvider
        .overrideWithValue(admin || guide != null || abonnement != null),
    if (effectif != null) ...[
      sportWaitlistRepositoryProvider.overrideWithValue(effectif),
      matchCompositionRepositoryProvider.overrideWithValue(compo ?? UneCompo()),
      internalMatchCompositionRepositoryProvider
          .overrideWithValue(entreNous ?? UneCompoEntreNous()),
      playerPositionArchiveProvider.overrideWith(
        (ref) async => {
          for (final MapEntry(key: nom, value: poste) in postes.entries)
            'sp-$nom': PlayerPositionProfile(
              displayName: nom,
              appearances: 9,
              totalWeight: 9,
              samples: [PlayerPositionSample(poste, 9)],
            ),
        },
      ),
      sportMatchFinalizationRepositoryProvider
          .overrideWithValue(UnRenduVide(effectif)),
    ],
    clubSubscriptionProvider.overrideWith((ref) async => abonnement),
    clubStartGuideHiddenProvider.overrideWith((ref) async => guide == null),
    if (guide != null)
      clubStartProgressProvider.overrideWith((ref, _) async => guide),
    matchesControllerProvider.overrideWith((ref) => liste),
    allHistoricalMatchesProvider
        .overrideWith((ref) => Stream.value(const <HistoricalMatchResult>[])),
    sportsManagementEnabledProvider.overrideWithValue(true),
    sportsManagementRoutingStateProvider.overrideWithValue(true),
    clubModuleEnabledProvider.overrideWith(
      (ref, module) => meteo || module != ClubModule.weather,
    ),
    clubModulesProvider
        .overrideWith((ref) async => const ClubModules.allEnabled()),
    onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
    unreadNotificationCountProvider.overrideWith((ref) async => 12),
    hasUnseenBadgeProvider.overrideWith((ref) async => false),
    ceremonyStateProvider.overrideWith(
      (ref) async => CeremonyState.fromJson(const {
        'enabled': true,
        'year': 2027,
        'phase': 'voting',
        'categories': [
          {'key': 'ballon', 'label': 'Ballon d’or', 'candidates': <Object>[]},
        ],
      }),
    ),
    matchLiveStateProvider.overrideWith(() => _Direct(enDirect)),
    matchLiveRepositoryProvider.overrideWithValue(_LectureDuDirect(enDirect)),
    myMatchAvailabilityProvider.overrideWith((ref, id) async {
      if (coupe?.call() ?? false) throw 'pas de réseau';
      return MatchAvailability(
        matchId: id,
        participantId: 'moi',
        seasonPlayerId: 'sp',
        isEligible: true,
        status: repond
            ? MatchAvailabilityStatus.available
            : MatchAvailabilityStatus.noResponse,
        privateComment: null,
        updatedAt: null,
        availabilityState: 'open',
        opensAt: ServerClock.now().add(ouvreDans),
        kickoffAt: de(id).kickoffAt,
        canRespond: ouvreDans.isNegative && absence == null,
        compositionState: 'draft',
        unavailabilityStartsOn: absence?.$1,
        unavailabilityEndsOn: absence?.$2,
      );
    }),
    matchAvailabilityBoardProvider.overrideWith(
      (ref, id) async => MatchAvailabilityBoard.fromRpc({
        'match_id': id,
        'kickoff_at': de(id).kickoffAt.toIso8601String(),
        'availability_opens_at':
            ServerClock.now().add(ouvreDans).toIso8601String(),
        'squad_size_limit': effectif?.limite ?? places,
        'convocation_state': 'published',
        'players': effectif?.joueurs ??
            [
              for (var i = 0; i < presents; i++)
                {
                  'participant_id': i == 0 && repond ? 'moi' : 'p$i',
                  'first_name': 'Joueur $i',
                  'last_name': 'X',
                  'status': 'available',
                  'convocation_status': 'convoked',
                },
            ],
      }),
    ),
    if (temps != null)
      matchWeatherProvider.overrideWith((ref, id) => Stream.value(temps)),
    avatarsDuMatchProvider.overrideWith((ref, id) async => const {}),
    matchKitSnapshotProvider.overrideWith((ref, id) async => null),
    if (pronos != null)
      predictionsRepositoryProvider.overrideWithValue(pronos)
    else
      inlineMatchPredictionProvider.overrideWith((ref, id) async => null),
    sportMotmVoteProvider
        .overrideWith((ref, id) async => id == vote?.matchId ? vote : null),
    matchDetailsProvider.overrideWith(
      (ref, id) =>
          details == null ? Future.error('sans fiche') : Future.value(details),
    ),
    publishedMatchCompositionProvider.overrideWith(
      (ref, id) async => compo?.fetchPublishedComposition(id),
    ),
    matchGoalActionsProvider.overrideWith((ref, id) async => const []),
    matchCoreProvider.overrideWith(
      (ref, id) async => MatchCore(
        kickoffAt: de(id).kickoffAt,
        address: de(id).address,
        opponentId: 'o',
        status: 'a_venir',
        location: de(id).isHome ? 'domicile' : 'exterieur',
        opponentName: de(id).opponentName ?? '',
        meetingAt: de(id).meetingAt,
        matchType: de(id).matchType,
        championshipRound: de(id).championshipRound,
        jerseyNote: de(id).jerseyNote,
        availabilityOpensAt: ServerClock.now().add(ouvreDans),
      ),
    ),
    matchDetailedInfoProvider.overrideWith((ref, id) async {
      if (coupe?.call() ?? false) throw 'pas de réseau';
      final info = await ref.watch(matchInfoProvider(id).future);
      return MatchInfo(
        kickoffAt: info.kickoffAt,
        address: info.address,
        meetingAt: info.meetingAt,
        matchType: info.matchType,
        championshipRound: info.championshipRound,
        jerseyNote: info.jerseyNote,
        lastEncounters: rencontres,
      );
    }),
  ];
}
