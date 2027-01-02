import 'dart:async';

import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:petit_filet/app/router/browser_back.dart';
import 'package:petit_filet/app/router/browser_history.dart';
import 'package:petit_filet/app/router/auth_redirect.dart';
import 'package:petit_filet/app/router/deferred_route_page.dart';
import 'package:petit_filet/app/router/fiche_match_differee.dart';
import 'package:petit_filet/app/router/initial_app_location.dart';
import 'package:petit_filet/app/router/not_found_page.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/admin/presentation/club_kits_page.dart'
    deferred as club_kits;
import 'package:petit_filet/features/admin/presentation/club_settings_page.dart'
    deferred as club_settings;
import 'package:petit_filet/features/admin/presentation/club_subscription_page.dart';
import 'package:petit_filet/features/players/presentation/club_roster_page.dart';
import 'package:petit_filet/features/matches/presentation/history_entry_page.dart'
    deferred as history_entry;
import 'package:petit_filet/features/admin/presentation/admin_menu_page.dart'
    deferred as admin_menu;
import 'package:petit_filet/features/admin/presentation/admin_notification_page.dart'
    deferred as admin_notification;
import 'package:petit_filet/features/admin/presentation/admin_page.dart'
    deferred as admin_administration;
import 'package:petit_filet/features/admin/presentation/club_teams_stadiums_page.dart'
    deferred as admin_stadiums;
import 'package:petit_filet/features/auth/presentation/auth_loading_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_register_page.dart';
import 'package:petit_filet/features/auth/presentation/choose_club_page.dart';
import 'package:petit_filet/features/auth/presentation/confirm_email_page.dart';
import 'package:petit_filet/features/auth/presentation/legal_document_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_sign_in_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/forced_password_change_page.dart';
import 'package:petit_filet/features/auth/presentation/accept_updated_terms_page.dart';
import 'package:petit_filet/features/badges/presentation/armoire_page.dart'
    deferred as armoire;
import 'package:petit_filet/features/badges/presentation/badge_admin_page.dart'
    deferred as badge_admin;
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/presentation/historical_match_detail_page.dart';
import 'package:petit_filet/features/matches/presentation/match_details_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_page.dart';
import 'package:petit_filet/features/matches/presentation/upcoming_match_prediction_page.dart';
import 'package:petit_filet/features/more/presentation/more_page.dart';
import 'package:petit_filet/features/notifications/presentation/notifications_page.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:petit_filet/features/players/data/player_stat_ranking.dart';
import 'package:petit_filet/features/players/presentation/player_card_page.dart';
import 'package:petit_filet/features/players/presentation/player_stat_ranking_page.dart';
import 'package:petit_filet/features/players/presentation/players_registry_page.dart'
    deferred as players_registry;
import 'package:petit_filet/features/predictions/presentation/pronos_hub_page.dart';
import 'package:petit_filet/features/profile/presentation/profile_page.dart';
import 'package:petit_filet/features/platform/presentation/platform_control_page.dart'
    deferred as platform_control;
import 'package:petit_filet/features/license/presentation/license_page.dart'
    deferred as license_page;
import 'package:petit_filet/features/season_wrapped/presentation/ceremony_page.dart'
    deferred as ceremony_page;
import 'package:petit_filet/features/season_wrapped/presentation/season_wrapped_page.dart'
    deferred as season_wrapped;
import 'package:petit_filet/features/sports_management/presentation/admin_guests_page.dart'
    deferred as admin_guests;
import 'package:petit_filet/features/sports_management/presentation/admin_squad_plan_page.dart'
    deferred as squad_plan;
import 'package:petit_filet/features/sports_management/presentation/admin_waitlist_page.dart'
    deferred as admin_waitlist;
import 'package:petit_filet/features/sports_management/presentation/match_report_page.dart'
    deferred as match_report;
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';
import 'package:petit_filet/features/unavailability/presentation/unavailability_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/features/home/presentation/home_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

@visibleForTesting
bool shouldUseNoTransitionPageForWebKitHistory({
  required bool isWeb,
  required TargetPlatform platform,
}) {
  return isWeb &&
      (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS);
}

/// Destination de l'ancienne adresse `/matches/<id>/live` : l'onglet
/// Direct de la fiche du match.
@visibleForTesting
String liveRedirectLocation(String matchId) => Uri(
      path: '/matches/$matchId/lineup',
      queryParameters: const {'section': 'live'},
    ).toString();

/// [matchId] : la fiche de ce match, où peut arriver la bulle de l'accueil ou
/// un score en vol. [browserMoved] : le navigateur vient de changer de page.
Page<void> _browserSafeMatchPage({
  required GoRouterState state,
  required Widget child,
  String? matchId,
  bool Function()? browserMoved,
}) {
  // Flutter issue #114324: iOS WebKit can briefly redraw the route that is
  // being left after the native browser history swipe has already revealed
  // the destination. A real NoTransitionPage avoids that extra PageRoute.
  final webKit = shouldUseNoTransitionPageForWebKitHistory(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
  );
  if (webKit && (matchId == null)) {
    return NoTransitionPage<void>(key: state.pageKey, child: child);
  }
  return matchId == null
      ? MaterialPage<void>(key: state.pageKey, child: child)
      : pageFicheMatch(
          state,
          matchId: matchId,
          net: webKit,
          retourNet: () => webKit && (browserMoved?.call() ?? false),
          child: child,
        );
}

/// Un écran neuf par match. Une notification touchée alors qu'un autre match
/// était ouvert réutilisait l'écran en place : il gardait l'ancien match, son
/// effectif et son compte rendu sous l'adresse du nouveau.
Key _matchKey(GoRouterState state) =>
    ValueKey<String?>(state.pathParameters['matchId']);

/// `null` tant que les modules du club chargent ; sinon le module « Badges »
/// est-il actif ? Réglages illisibles : non.
bool? _badgesRoutingState(Ref ref) =>
    ref.read(clubModuleStateProvider(ClubModule.badges)) ??
    (ref.read(clubModulesProvider).hasError ? false : null);

/// go_router ne rejoue pas les redirections d'une page ouverte par-dessus une
/// autre : « Prochain match » touché avant l'arrivée des réglages du club
/// restait pour toujours sur l'écran de chargement, sans bouton pour en sortir.
@visibleForTesting
void resumeWaitingPage(
  GoRouter router,
  String? Function(Uri uri, String matchedLocation) redirect,
) {
  final configuration = router.routerDelegate.currentConfiguration;
  if (configuration.isEmpty) return;
  final page = configuration.last;
  if (page is! ImperativeRouteMatch) return;
  final waiting = page.matches.uri;
  if (waiting.path != '/auth/loading') return;
  final destination = redirect(waiting, waiting.path);
  if (destination != null) router.pushReplacement<void>(destination);
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<AuthState>(
    authControllerProvider,
    (_, __) => refreshNotifier.refresh(),
  );
  ref.listen(
    featureFlagsControllerProvider,
    (_, __) => refreshNotifier.refresh(),
  );
  ref.listen(clubModulesProvider, (_, __) => refreshNotifier.refresh());
  ref.onDispose(refreshNotifier.dispose);

  String? redirect(Uri uri, String matchedLocation) => resolveAuthRedirect(
        authState: ref.read(authControllerProvider),
        uri: uri,
        matchedLocation: matchedLocation,
        sportsManagementEnabled: ref.read(sportsManagementRoutingStateProvider),
        badgesEnabled: _badgesRoutingState(ref),
        // Réglages pas encore lus ou illisibles : la page s'affiche, et le
        // routeur repasse ici dès qu'ils arrivent.
        moduleEnabled: (module) =>
            ref.read(clubModuleStateProvider(module)) ?? true,
      );

  late final BrowserBackObserver backObserver;
  final router = GoRouter(
    initialLocation: initialAppLocation(),
    overridePlatformDefaultLocation: kIsWeb,
    refreshListenable: refreshNotifier,
    // Adresse inconnue : vraie page « Page introuvable », en français.
    errorBuilder: (context, state) => NotFoundPage(
      location: state.uri.toString(),
      signedIn: ref.read(authControllerProvider).isAuthenticated,
    ),
    redirect: (_, state) => redirect(state.uri, state.matchedLocation),
    routes: [
      GoRoute(path: '/', redirect: (_, __) => '/accueil'),
      GoRoute(path: '/home', redirect: (_, __) => '/accueil'),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(
          location: state.uri.toString(),
          navigationShell: navigationShell,
        ),
        branches: [
          StatefulShellBranch(
            initialLocation: '/accueil',
            routes: [
              GoRoute(
                path: '/accueil',
                pageBuilder: (_, __) => const NoTransitionPage(
                  key: ValueKey<String>('home-root'),
                  child: HomePage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            initialLocation: '/matches',
            routes: [
              GoRoute(
                path: '/matches',
                // `?match=<id>` ouvre le calendrier sur la carte de ce match :
                // c'est là que se répond la disponibilité.
                pageBuilder: (_, state) {
                  final focusMatchId = state.uri.queryParameters['match'];
                  return NoTransitionPage(
                    key: const ValueKey<String>('matches-root'),
                    // Arriver sur la carte du match depuis « Match annulé »
                    // ou « Match reporté » les marque lues.
                    child: NotificationSeenMarker(
                      matchId: focusMatchId,
                      kinds: focusMatchId == null
                          ? const []
                          : const ['match_cancelled', 'match_rescheduled_date'],
                      child: PronosHubPage(
                        initialCategory: 'matches',
                        focusMatchId: focusMatchId,
                      ),
                    ),
                  );
                },
              ),
              GoRoute(
                path: '/matches/:matchId',
                pageBuilder: (context, state) {
                  final matchId = state.pathParameters['matchId'] ?? '';
                  return _browserSafeMatchPage(
                    state: state,
                    matchId: matchId,
                    browserMoved: () => backObserver.browserJustMoved,
                    child: MatchDetailsPage(
                      key: _matchKey(state),
                      matchId: matchId,
                      envol: envolDe(state),
                    ),
                  );
                },
              ),
              GoRoute(
                path: '/matches/history/:matchId',
                pageBuilder: (context, state) => _browserSafeMatchPage(
                  state: state,
                  matchId: state.pathParameters['matchId'] ?? '',
                  browserMoved: () => backObserver.browserJustMoved,
                  child: HistoricalMatchDetailPage(
                    key: _matchKey(state),
                    matchId: state.pathParameters['matchId'] ?? '',
                    initialMatch: state.extra is HistoricalMatchResult
                        ? state.extra as HistoricalMatchResult
                        : null,
                  ),
                ),
              ),
              // Ancienne adresse du direct (liens partagés) : elle menait à
              // « Page introuvable ». Le direct se suit depuis l'onglet
              // Direct de la fiche du match.
              GoRoute(
                path: '/matches/:matchId/live',
                redirect: (_, state) =>
                    liveRedirectLocation(state.pathParameters['matchId'] ?? ''),
              ),
              GoRoute(
                path: '/matches/:matchId/lineup',
                pageBuilder: (_, state) => FicheMatchDifferee.page(
                  state,
                  // Voir [_browserSafeMatchPage].
                  retourNet: () =>
                      shouldUseNoTransitionPageForWebKitHistory(
                        isWeb: kIsWeb,
                        platform: defaultTargetPlatform,
                      ) &&
                      backObserver.browserJustMoved,
                ),
              ),
              GoRoute(
                path: '/matches/:matchId/vote',
                // Le vote est une feuille ouverte par le bas sur la fiche du
                // match ; cette adresse sert aux liens de notification.
                builder: (context, state) => MatchDetailsPage(
                  key: _matchKey(state),
                  matchId: state.pathParameters['matchId'] ?? '',
                  openMotmVote: true,
                ),
              ),
              GoRoute(
                path: '/matches/:matchId/finalize',
                builder: (context, state) => DeferredRoutePage(
                  key: _matchKey(state),
                  load: match_report.loadLibrary,
                  builder: (_) => match_report.MatchReportPage(
                    matchId: state.pathParameters['matchId'] ?? '',
                  ),
                ),
              ),
              GoRoute(
                path: '/matches/:matchId/prediction',
                builder: (context, state) => UpcomingMatchPredictionPage(
                  key: _matchKey(state),
                  matchId: state.pathParameters['matchId'] ?? '',
                ),
              ),
              GoRoute(
                path: '/matches/:matchId/composition',
                builder: (context, state) => DeferredRoutePage(
                  key: _matchKey(state),
                  load: squad_plan.loadLibrary,
                  builder: (_) => squad_plan.AdminSquadPlanPage(
                    initialMatchId: state.pathParameters['matchId'],
                    initialStep: state.uri.queryParameters['step'],
                  ),
                ),
              ),
              GoRoute(
                path: '/matches/:matchId/guests',
                builder: (context, state) => DeferredRoutePage(
                  key: _matchKey(state),
                  load: admin_guests.loadLibrary,
                  builder: (_) => admin_guests.AdminGuestsPage(
                    initialMatchId: state.pathParameters['matchId'],
                  ),
                ),
              ),
              GoRoute(
                path: '/admin',
                builder: (_, __) => DeferredRoutePage(
                  load: admin_menu.loadLibrary,
                  builder: (_) => admin_menu.AdminMenuPage(),
                ),
              ),
              // Ancien lien conservé pour ne pas casser les favoris.
              GoRoute(path: '/admin/settings', redirect: (_, __) => '/more'),
              GoRoute(
                path: '/admin/stadiums',
                builder: (_, state) => DeferredRoutePage(
                  load: admin_stadiums.loadLibrary,
                  builder: (_) => admin_stadiums.ClubTeamsStadiumsPage(
                    initialTab: admin_stadiums.ClubTeamsStadiumsPage.tabFrom(
                      state.uri.queryParameters['onglet'],
                    ),
                  ),
                ),
              ),
              // Ancien lien conservé : les stades sont un onglet de la page
              // Équipes et stades.
              GoRoute(
                path: '/admin/venues',
                redirect: (_, __) => '/admin/stadiums?onglet=stades',
              ),
              GoRoute(
                path: '/admin/administration',
                builder: (_, __) => DeferredRoutePage(
                  load: admin_administration.loadLibrary,
                  builder: (_) => admin_administration.AdminPage(),
                ),
              ),
              GoRoute(
                path: '/admin/season',
                builder: (_, state) => DeferredRoutePage(
                  load: admin_administration.loadLibrary,
                  builder: (_) => admin_administration.AdminSeasonPage(
                    resumesEntry: state.uri.queryParameters['retour'] == '1',
                  ),
                ),
              ),
              GoRoute(
                path: '/admin/matches',
                builder: (_, __) => const _AuMilieu(MatchesPage()),
              ),
              GoRoute(
                path: '/admin/composition',
                builder: (_, __) => DeferredRoutePage(
                  load: squad_plan.loadLibrary,
                  builder: (_) => squad_plan.AdminSquadPlanPage(),
                ),
              ),
              GoRoute(
                path: '/admin/guests',
                builder: (_, __) => DeferredRoutePage(
                  load: admin_guests.loadLibrary,
                  builder: (_) => admin_guests.AdminGuestsPage(),
                ),
              ),
              GoRoute(
                path: '/admin/waitlist',
                builder: (_, __) => DeferredRoutePage(
                  load: admin_waitlist.loadLibrary,
                  builder: (_) => admin_waitlist.AdminWaitlistPage(),
                ),
              ),
              GoRoute(
                path: '/waitlist',
                builder: (_, __) => DeferredRoutePage(
                  load: admin_waitlist.loadLibrary,
                  builder: (_) =>
                      admin_waitlist.AdminWaitlistPage(editable: false),
                ),
              ),
              GoRoute(
                path: '/admin/badges',
                builder: (_, __) => DeferredRoutePage(
                  load: badge_admin.loadLibrary,
                  builder: (_) => badge_admin.BadgeAdminPage(),
                ),
              ),
              GoRoute(
                path: '/admin/notification',
                builder: (_, __) => DeferredRoutePage(
                  load: admin_notification.loadLibrary,
                  builder: (_) => admin_notification.AdminNotificationPage(),
                ),
              ),
              GoRoute(
                path: '/admin/club',
                builder: (_, state) => DeferredRoutePage(
                  load: club_settings.loadLibrary,
                  builder: (_) => club_settings.ClubSettingsPage(
                    openSection: state.uri.queryParameters['rubrique'],
                  ),
                ),
              ),
              GoRoute(
                path: '/admin/licence',
                builder: (_, __) => DeferredRoutePage(
                  load: license_page.loadLibrary,
                  builder: (_) => license_page.LicensePage(),
                ),
              ),
              GoRoute(
                path: '/admin/club/maillots',
                builder: (_, __) => DeferredRoutePage(
                  load: club_kits.loadLibrary,
                  builder: (_) => club_kits.ClubKitsPage(),
                ),
              ),
              GoRoute(
                path: '/admin/abonnement',
                builder: (_, state) => ClubSubscriptionPage(
                  paymentReturn: paymentReturnFrom(
                    state.uri.queryParameters['paiement'],
                  ),
                  checkoutId: state.uri.queryParameters['operation'],
                ),
              ),
              GoRoute(
                path: '/admin/history',
                builder: (_, __) => DeferredRoutePage(
                  load: history_entry.loadLibrary,
                  builder: (_) => history_entry.HistoryEntryPage(),
                ),
              ),
              GoRoute(path: '/more', builder: (_, __) => const MorePage()),
              GoRoute(
                path: '/effectif',
                builder: (_, __) => const ClubRosterPage(),
              ),
              GoRoute(
                path: '/players',
                builder: (_, __) => DeferredRoutePage(
                  load: players_registry.loadLibrary,
                  builder: (_) =>
                      _AuMilieu(players_registry.PlayersRegistryPage()),
                ),
              ),
              GoRoute(
                path: '/profile',
                builder: (_, __) => const ProfilePage(),
              ),
              GoRoute(
                path: '/armoire',
                builder: (_, __) => DeferredRoutePage(
                  load: armoire.loadLibrary,
                  builder: (_) => armoire.ArmoirePage(),
                ),
              ),
              GoRoute(
                path: '/notifications',
                builder: (_, __) => const NotificationsPage(),
              ),
              GoRoute(
                path: '/notification-settings',
                builder: (_, __) => const NotificationSettingsPage(),
              ),
              GoRoute(
                path: '/unavailability',
                builder: (_, __) => const UnavailabilityPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            initialLocation: '/stats',
            routes: [
              GoRoute(
                path: '/stats',
                pageBuilder: (context, state) {
                  final section = state.uri.queryParameters['section'];
                  return NoTransitionPage(
                    key: ValueKey<String>('stats:$section'),
                    child: StatsHubPage(initialSection: section),
                  );
                },
                // Fiche et classement sont des sous-pages des Statistiques :
                // on les ouvre avec go(), donc l'adresse du navigateur suit
                // (lien partageable) et le retour ramène au tableau.
                routes: [
                  GoRoute(
                    path: 'joueur',
                    // Fiche neuve pour chaque joueur : ouverte depuis un
                    // classement, elle gardait la position et les choix de
                    // la fiche précédente.
                    builder: (context, state) {
                      final playerKey = playerCardKeyFromUri(state.uri);
                      return PlayerCardPage(
                        key: ValueKey(playerKey),
                        playerKey: playerKey,
                        avatarPelouse: state.extra is Map
                            ? Avatar.fromJson(state.extra)
                            : null,
                      );
                    },
                    routes: [
                      GoRoute(
                        path: 'classement',
                        builder: (context, state) => PlayerStatRankingPage(
                          stat: PlayerStat.fromSlug(
                            state.uri.queryParameters['stat'],
                          ),
                          initialPeriod: statisticsPeriodFromKey(
                            state.uri.queryParameters['periode'],
                          ),
                          playerKey: playerCardKeyFromUri(state.uri),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/pronos',
        redirect: (context, state) {
          final category = state.uri.queryParameters['category'];
          if (category == 'matches' || category == null) return '/matches';
          return '/stats?section=rankings';
        },
      ),
      // Hors de la barre de navigation : le bilan de saison est un passage
      // ponctuel, ouvert depuis le calendrier pendant l'intersaison.
      GoRoute(
        path: '/wrapped',
        builder: (context, state) {
          final preview = state.uri.queryParameters['apercu'] == '1';
          return DeferredRoutePage(
            load: season_wrapped.loadLibrary,
            builder: (_) => NotificationSeenMarker(
              kinds: preview ? const [] : const ['year_wrapped'],
              child: season_wrapped.SeasonWrappedPage(preview: preview),
            ),
          );
        },
      ),
      GoRoute(
        path: '/wrapped/ceremony',
        builder: (context, state) => DeferredRoutePage(
          load: ceremony_page.loadLibrary,
          builder: (_) => NotificationSeenMarker(
            kinds: const ['year_ceremony'],
            child: ceremony_page.SeasonCeremonyPage(),
          ),
        ),
      ),
      GoRoute(path: '/predictions', redirect: (_, __) => '/matches'),
      GoRoute(path: '/calendrier', redirect: (_, __) => '/matches'),
      GoRoute(
        path: '/predictions/leaderboard',
        redirect: (_, __) => '/stats?section=rankings',
      ),
      GoRoute(
        path: '/statistics',
        redirect: (_, __) => '/stats?section=players',
      ),
      GoRoute(
        path: '/auth/loading',
        builder: (_, __) => const AuthLoadingPage(),
      ),
      GoRoute(
        path: '/auth/sign-in',
        builder: (_, state) => AuthSignInPage(
          initialIdentifier: switch (state.extra) {
            final String identifier => identifier,
            _ => null,
          },
        ),
      ),
      GoRoute(
        path: '/control',
        builder: (_, __) => DeferredRoutePage(
          load: platform_control.loadLibrary,
          builder: (_) => platform_control.PlatformControlPage(),
        ),
      ),
      GoRoute(
        path: '/auth/register',
        builder: (_, state) => AuthRegisterPage(
          initialInviteCode: state.uri.queryParameters['code'],
          startInCreateMode: state.uri.queryParameters['mode'] == 'create',
        ),
      ),
      GoRoute(
        path: '/auth/choose-club',
        builder: (_, state) => ChooseClubPage(
          initialInviteCode: state.uri.queryParameters['code'],
        ),
      ),
      GoRoute(
        path: '/auth/confirm-email',
        builder: (_, state) {
          final token = state.uri.queryParameters['token'];
          // Un nouveau lien relance la confirmation, même page déjà ouverte.
          return ConfirmEmailPage(key: ValueKey(token), token: token);
        },
      ),
      GoRoute(
        path: '/legal/:slug',
        builder: (_, state) {
          final slug = state.pathParameters['slug'] ?? '';
          // Chaque texte s'ouvre en haut de page.
          return LegalDocumentPage(key: ValueKey(slug), slug: slug);
        },
      ),
      GoRoute(
        path: '/auth/new-password',
        builder: (_, __) => const ForcedPasswordChangePage(),
      ),
      GoRoute(
        path: '/auth/accept-terms',
        builder: (_, __) => const AcceptUpdatedTermsPage(),
      ),
    ],
  );

  keepLastPage(router);
  refreshNotifier.addListener(() => resumeWaitingPage(router, redirect));
  shareUnsavedChanges(anyUnsavedChanges);
  backObserver = BrowserBackObserver(router);
  WidgetsBinding.instance.addObserver(backObserver);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(backObserver));
  return router;
});

class _RouterRefreshNotifier extends ChangeNotifier {
  bool _scheduled = false;
  bool _disposed = false;

  /// Riverpod prévient les écouteurs d'un changement avant d'invalider les
  /// providers qui en dépendent. Relancer les redirections tout de suite
  /// faisait lire au routeur, à l'instant où la connexion aboutit, les
  /// réglages du club d'avant la session (« gestion sportive coupée ») : la
  /// page Effectif ouverte ou rafraîchie partait vers les pronos. Une
  /// microtâche laisse ces providers se mettre à jour d'abord.
  void refresh() {
    if (_scheduled) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Ces listes n'ont que leur ancienne page : sur un grand écran, elles gardent
/// au moins une largeur de lecture.
class _AuMilieu extends StatelessWidget {
  const _AuMilieu(this.page);

  final Widget page;

  @override
  Widget build(BuildContext context) => NuitPlace.grandeFenetre(context)
      ? NuitAuMilieu(largeur: NuitMesures.largeurMax, child: page)
      : page;
}
