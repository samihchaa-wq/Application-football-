import 'package:petit_filet/core/widgets/desktop_zoom.dart';
import 'dart:async';

import 'package:petit_filet/app/router/app_router.dart';
import 'package:petit_filet/app/router/page_title.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/l10n/french_localizations.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/push/push_client.dart';
import 'package:petit_filet/core/sync/resume_refresh_policy.dart';
import 'package:petit_filet/core/sync/shared_data_sync.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/nuit/nuit_messages.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_accessibility_scope.dart';
import 'package:petit_filet/core/widgets/connection_lost_banner.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/club/presentation/club_access_sync.dart';
import 'package:petit_filet/features/club/presentation/club_configuration_status_banner.dart';
import 'package:petit_filet/features/club/presentation/club_identity_sync.dart';
import 'package:petit_filet/features/club/presentation/club_rules_sync.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/push_device_banner.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PetitFiletApp extends ConsumerStatefulWidget {
  const PetitFiletApp({super.key});

  @override
  ConsumerState<PetitFiletApp> createState() => _PetitFiletAppState();
}

class _PetitFiletAppState extends ConsumerState<PetitFiletApp>
    with WidgetsBindingObserver {
  /// Moment où l'application est passée en arrière-plan, `null` au premier
  /// plan.
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Nouvelles couleurs de club : le thème est recalculé.
    AppTheme.colorsRevision.addListener(_onClubColorsChanged);
    NouveauDesign.changements.addListener(_onClubColorsChanged);
    // Session restaurée au lancement ou nouvelle connexion : l'abonnement
    // aux notifications de cet appareil est recollé au compte connecté.
    ref.listenManual<bool>(
      authControllerProvider.select((state) => state.isAuthenticated),
      (previous, next) {
        if (next && previous != true) unawaited(_resyncPushSubscription());
      },
      fireImmediately: true,
    );
    // Notification reçue pendant que l'application est ouverte : la cloche
    // se met à jour sans attendre le prochain retour au premier plan.
    pushListenReceived(() {
      if (mounted) ref.invalidate(unreadNotificationCountProvider);
    });
    // L'icône de l'application porte le même chiffre que la cloche (zéro
    // hors connexion : la pastille du compte précédent disparaît).
    ref.listenManual<AsyncValue<int>>(unreadNotificationCountProvider, (
      _,
      next,
    ) {
      final count = next.valueOrNull;
      if (count != null) unawaited(pushSetAppBadge(count));
    }, fireImmediately: true);
  }

  /// La cloche des notifications reflète l'abonnement du navigateur, que le
  /// serveur peut avoir perdu (autre compte connecté sur ce téléphone, appareil
  /// remplacé…). Le réenregistrer à chaque ouverture évite qu'elle reste verte
  /// alors que plus rien n'arrive. Sans abonnement, rien n'est demandé.
  Future<void> _resyncPushSubscription() async {
    try {
      await ref.read(pushSubscriptionsRepositoryProvider).resync();
    } catch (_) {
      // Au mieux : l'échec ne change rien pour l'utilisateur, le prochain
      // lancement réessaiera.
    }
  }

  void _onClubColorsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppTheme.colorsRevision.removeListener(_onClubColorsChanged);
    NouveauDesign.changements.removeListener(_onClubColorsChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _backgroundedAt ??= DateTime.now();
      return;
    }
    if (state != AppLifecycleState.resumed) return;

    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    // Sur le web, cliquer hors de la page puis revenir (barre d'adresse,
    // autre fenêtre) ou baisser le volet de notifications donne aussi
    // « resumed », sans passage par l'arrière-plan. L'application n'a pas
    // été suspendue : le temps réel est resté branché, rien n'est relu.
    // Avant, chacun de ces retours relisait le club, les modules, les règles
    // et tout le calendrier.
    if (!shouldRefreshOnResume(wasBackgrounded: backgroundedAt != null)) {
      return;
    }
    final awayFor = DateTime.now().difference(backgroundedAt!);

    _reconnect();
    // Le joueur revient peut-être des réglages du téléphone.
    ref.invalidate(pushStatusProvider);

    if (!shouldFullyRefreshOnResume(awayFor)) return;

    // Longue absence : une application installée sur iPhone reprend souvent
    // sans relancer, ce retour compte alors comme une ouverture.
    unawaited(ref.read(sharedDataRefreshCoordinatorProvider).refreshAll());
    if (ref.read(authControllerProvider).isAuthenticated) {
      unawaited(_resyncPushSubscription());
    }
  }

  /// Après une absence ou une coupure de réseau.
  void _reconnect() {
    // Reconnecte le signal Realtime : un iPhone peut suspendre le websocket
    // pendant l'arrière-plan. La reconnexion relit la révision courante ; si
    // elle a bougé pendant l'absence, le rafraîchissement ciblé habituel se
    // déclenche (sharedDataSyncListenerProvider). Rien n'a changé : rien
    // n'est rechargé.
    ref.invalidate(sharedDataSignalProvider);
    // Les préférences de club peuvent avoir changé pendant la suspension du
    // websocket iOS, même après une courte absence.
    refreshClubConfiguration(ref.invalidate);
    ref.invalidate(featureFlagsControllerProvider);
    // Le club a pu être suspendu, ou rouvert, pendant l'absence : sans cette
    // relecture un joueur restait sur « Accès suspendu » après le paiement.
    ref.invalidate(myClubAccessProvider);
    // La cloche peut avoir reçu des notifications pendant l'absence.
    ref.invalidate(unreadNotificationCountProvider);
  }

  @override
  Widget build(BuildContext context) {
    // Maintient l'abonnement global tant que l'application est montée.
    ref.watch(sharedDataSyncListenerProvider);
    // Tient à jour le nom du club affiché dans toute l'application.
    ref.watch(clubIdentitySyncProvider);
    // Idem pour les règles horaires du club.
    ref.watch(clubRulesSyncProvider);
    ref.watch(clubLiveModeSyncProvider);
    // Relit tout quand un club suspendu rouvre.
    ref.watch(clubAccessSyncProvider);

    ref.listen<bool>(
      authControllerProvider.select((state) => state.isAuthenticated),
      (previous, next) {
        if (previous != next) {
          ref.invalidate(featureFlagsControllerProvider);
        }
      },
    );

    final router = ref.watch(appRouterProvider);
    final onlineAsync = ref.watch(onlineStatusProvider);
    final isOnline = onlineAsync.valueOrNull ?? true;
    // Retour du réseau : ce qui avait échoué pendant la coupure restait en
    // erreur (« Réessayer ») tant que personne n'y touchait.
    ref.listen<AsyncValue<bool>>(onlineStatusProvider, (previous, next) {
      if (previous?.valueOrNull == false && next.valueOrNull == true) {
        _reconnect();
        unawaited(ref.read(sharedDataRefreshCoordinatorProvider).refreshAll());
      }
    });
    final isAuthenticated = ref.watch(
      authControllerProvider.select((state) => state.isAuthenticated),
    );
    // Club suspendu : son écran d'explication suffit. Le serveur ne donne plus
    // les réglages du club, et « Réessayer » n'y changerait rien.
    final showsClubBanners = isAuthenticated &&
        isOnline &&
        ref.watch(myClubAccessProvider).valueOrNull?.suspended != true;
    final baseTheme = AppTheme.light;

    return MaterialApp.router(
      title: ClubIdentity.appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: frenchLocalizationsDelegates,
      theme: baseTheme.copyWith(
        scaffoldBackgroundColor: AppTheme.background,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
      ),
      routerConfig: router,
      builder: (context, child) {
        // Le réglage d'accessibilité du système / du navigateur doit être
        // respecté : un facteur fixe l'écrasait purement et simplement, et
        // « très grand texte » ne changeait pas un pixel (échec WCAG 1.4.4).
        // On garde le confort de lecture de base en plancher, et un plafond
        // pour ne pas casser les mises en page denses.
        final systemScale = MediaQuery.textScalerOf(context).scale(1);
        // Le nouveau design est dessiné à sa vraie taille : pas de plancher.
        final taille = NouveauDesign.actif
            ? systemScale.clamp(1.0, 1.60)
            : (systemScale * 1.10).clamp(1.10, 1.60);
        return DesktopZoom(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(taille),
            ),
            child: PfAccessibilityScope(
              child: ColoredBox(
                color: AppTheme.background,
                // Au-dessus de tout ce qui se redessine quand le club change :
                // un message envoyé juste après y trouve encore sa place.
                child: MessagesNuit(
                  child: Column(
                    children: [
                      if (!isOnline)
                        ConnectionLostBanner(
                          onRetry:
                              ref.read(connectivityServiceProvider).recheck,
                        ),
                      PageTitleSync(router: router),
                      // Hors ligne, un seul bandeau (« Connexion perdue ») : les autres
                      // diraient la même chose en trois fois et mangent l'écran.
                      if (showsClubBanners)
                        const ClubConfigurationStatusBanner(),
                      if (showsClubBanners)
                        ListenableBuilder(
                          listenable: router.routerDelegate,
                          builder: (context, _) => pushBannerAllowedOn(
                            currentRoutePath(router),
                          )
                              ? PushDeviceBanner(
                                  navigatorContext: () => router.routerDelegate
                                      .navigatorKey.currentContext,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ScreensBelowBanners(
                        // Quand le nom du club arrive ou change, les écrans déjà
                        // affichés sont redessinés avec le bon nom.
                        child: ListenableBuilder(
                          listenable: Listenable.merge([
                            ClubIdentity.revision,
                            ClubRules.revision,
                            AppTheme.colorsRevision,
                            NouveauDesign.changements,
                          ]),
                          builder: (context, _) => KeyedSubtree(
                            key: ValueKey(
                              'club-identity-${ClubIdentity.revision.value}-'
                              '${ClubRules.revision.value}-'
                              '${AppTheme.colorsRevision.value}-'
                              '${NouveauDesign.actif}',
                            ),
                            child: child ?? const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Zone des écrans, sous les bandeaux de l'application.
///
/// Un écran efface, pour les lecteurs d'écran, tout ce qui est dessiné avant
/// lui dans la même zone. Sans la frontière posée ici, les bandeaux
/// (« Connexion perdue », « Notifications bloquées »…) n'étaient jamais
/// annoncés et leurs boutons restaient inatteignables.
class ScreensBelowBanners extends StatelessWidget {
  const ScreensBelowBanners({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: child,
        ),
      );
}
