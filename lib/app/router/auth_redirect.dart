import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/domain/badge_admin_access.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';

/// [sportsManagementEnabled] vaut `null` tant que les réglages du club
/// chargent : une page sportive attend alors sur l'écran de chargement, avec
/// sa destination, au lieu d'être traitée comme si la gestion sportive était
/// coupée. Même principe pour [badgesEnabled] : module « Badges » coupé, la
/// page `/armoire` ne s'ouvre plus par lien direct. [moduleEnabled] fait de
/// même pour les statistiques, les pronostics et le vote de l'homme du match.
String? resolveAuthRedirect({
  required AuthState authState,
  required Uri uri,
  required String matchedLocation,
  bool? sportsManagementEnabled = false,
  bool? badgesEnabled = true,
  bool Function(ClubModule module) moduleEnabled = _anyModuleEnabled,
}) {
  final location = matchedLocation;

  // Le lien de confirmation d'adresse e-mail s'ouvre connecté ou non, depuis
  // n'importe quel appareil : la page ne demande aucune session, le lien porte
  // lui-même la preuve.
  if (location == '/auth/confirm-email') return null;

  // Les textes légaux se lisent connecté ou non : on doit pouvoir les
  // consulter avant de créer un compte.
  if (location.startsWith('/legal/')) return null;

  if (authState.isLoading) {
    // Pendant une tentative de connexion, conserver l'écran monté. Le faire
    // transiter par /auth/loading détruit son listener Riverpod : l'erreur
    // revient bien dans AuthState mais le SnackBar n'a alors plus d'écran pour
    // l'afficher. Les autres routes restent protégées par l'écran de chargement.
    if (location == '/auth/sign-in') return null;
    return _loadingRedirect(uri, location);
  }

  // The console has its own server-side operator gate. A session with no
  // team may reach that gate, never the team application through this branch.
  // Neither needsClub nor an admin role grants platform rights.
  final consoleRequested = location == '/control' ||
      ((location == '/auth/sign-in' || location == '/auth/loading') &&
          uri.queryParameters['redirect'] == '/control');
  if (consoleRequested) {
    if (!authState.hasSession) {
      return location == '/auth/sign-in'
          ? null
          : '/auth/sign-in?redirect=%2Fcontrol';
    }
    if (authState.profile?.mustChangePassword == true) {
      return '/auth/new-password';
    }
    if (authState.profile != null && !authState.profile!.isActive) {
      return '/auth/loading';
    }
    return location == '/control' ? null : '/control';
  }

  // Connecté mais sans club : seule l'étape « rejoindre ou créer
  // un club » est accessible.
  if (authState.needsClub) {
    // Compte éditeur : pas de club à rejoindre, la Console est son espace.
    if (authState.isPlatformOperator) return '/control';
    if (location == '/auth/choose-club') return null;

    // Un lien d'invitation peut arriver directement ou après la restauration
    // de session sur /auth/loading. On ne conserve que son code, jamais une
    // destination arbitraire ni un changement de club automatique.
    final pending = location == '/auth/loading'
        ? _pendingDestination(uri.queryParameters['redirect'])
        : null;
    final destination = pending == null ? uri : Uri.parse(pending);
    final isInvitation = destination.path == '/auth/register' ||
        destination.path == '/auth/choose-club';
    final code = isInvitation ? destination.queryParameters['code'] : null;
    return Uri(
      path: '/auth/choose-club',
      queryParameters: code == null || code.isEmpty ? null : {'code': code},
    ).toString();
  }

  // Un compte nouvellement inscrit garde sa session mais reste uniquement sur
  // l'écran d'attente. Dès que le profil passe active, le refresh du routeur
  // le fait entrer normalement dans l'application.
  final isPending = authState.profile?.isPending == true;
  if (isPending) {
    return location == '/auth/loading' ? null : '/auth/loading';
  }

  // Une session encore valide ne doit jamais être présentée comme une vraie
  // déconnexion simplement parce que le profil ne répond pas momentanément.
  final profileUnavailable = authState.hasSession &&
      authState.profile == null &&
      authState.error != null;
  if (profileUnavailable) {
    return _loadingRedirect(uri, location);
  }

  if (location == '/auth/loading') {
    // L'écran de chargement a mémorisé la destination initiale : un lien de
    // réinitialisation ou d'inscription ouvert à froid doit y revenir, pas
    // retomber sur la connexion.
    final pending = _pendingDestination(uri.queryParameters['redirect']);
    if (pending != null) {
      if (_isRecoveryDestination(pending)) return pending;
      // Une page sportive ne se décide qu'une fois les réglages connus : le
      // rafraîchissement du routeur à leur arrivée reprend la destination.
      if (authState.isAuthenticated &&
          sportsManagementEnabled == null &&
          _isSportsManagementRoute(Uri.parse(pending))) {
        return null;
      }
      if (!authState.isAuthenticated && _isSignedOutAuthDestination(pending)) {
        return pending;
      }
    }
    if (!authState.isAuthenticated) {
      return pending == null
          ? '/auth/sign-in'
          : '/auth/sign-in?redirect=${Uri.encodeComponent(pending)}';
    }
  }

  final isPasswordChangeRoute = location == '/auth/new-password';
  final isRecoveryRoute =
      isPasswordChangeRoute && uri.queryParameters['recovery'] == '1';
  final mustChangePassword = authState.profile?.mustChangePassword == true;

  if (authState.isAuthenticated && mustChangePassword) {
    return isPasswordChangeRoute ? null : '/auth/new-password';
  }
  if (isPasswordChangeRoute && !mustChangePassword && !isRecoveryRoute) {
    return '/accueil';
  }

  // Les conditions ont changé depuis l'accord de ce compte : il doit accepter
  // la nouvelle version (ou supprimer son compte) avant de continuer. Les
  // textes eux-mêmes restent lisibles (plus haut).
  final isTermsRoute = location == '/auth/accept-terms';
  final needsTerms = authState.profile?.needsTermsAcceptance == true;
  if (authState.isAuthenticated && needsTerms && !isRecoveryRoute) {
    return isTermsRoute ? null : '/auth/accept-terms';
  }
  if (isTermsRoute && !needsTerms) {
    return authState.isAuthenticated ? '/accueil' : '/auth/sign-in';
  }

  final isAuthRoute = location.startsWith('/auth');
  if (!authState.isAuthenticated && !isAuthRoute && location != '/') {
    return '/auth/sign-in?redirect=${Uri.encodeComponent(uri.toString())}';
  }

  if (authState.isAuthenticated && isAuthRoute && !isRecoveryRoute) {
    final redirect = _safeLocalRedirect(uri.queryParameters['redirect']);
    if (redirect == null) return '/accueil';

    // go_router n'applique cette fonction qu'une fois par navigation : la
    // destination rendue ici doit déjà tenir compte des réglages du club.
    final destination = Uri.parse(redirect);
    if (_isSportsManagementRoute(destination)) {
      if (sportsManagementEnabled == null) {
        return _loadingRedirect(destination, destination.path);
      }
      if (!sportsManagementEnabled) {
        return _sportsManagementDisabledFallback(destination);
      }
    }
    if (destination.path == '/armoire') {
      if (badgesEnabled == null) {
        return _loadingRedirect(destination, destination.path);
      }
      if (!badgesEnabled) return '/more';
    }
    final moduleFallback = _disabledModuleFallback(destination, moduleEnabled);
    if (moduleFallback != null) return moduleFallback;
    return _roleRedirect(authState, destination, destination.path) ?? redirect;
  }

  if (location == '/' || location == '/home') {
    return '/accueil';
  }

  // L'aperçu « Ma saison » (chiffres d'exemple) est réservé aux
  // administrateurs : c'est eux que le bouton d'aperçu y envoie.
  if (location == '/wrapped' &&
      uri.queryParameters['apercu'] == '1' &&
      authState.profile?.role.isAdmin != true) {
    return '/matches';
  }

  if (_isSportsManagementRoute(uri) && sportsManagementEnabled == null) {
    return _loadingRedirect(uri, location);
  }

  if (_isSportsManagementRoute(uri) && sportsManagementEnabled == false) {
    return _sportsManagementDisabledFallback(uri);
  }

  if (location == '/armoire') {
    if (badgesEnabled == null) return _loadingRedirect(uri, location);
    if (!badgesEnabled) return '/more';
  }

  final moduleFallback = _disabledModuleFallback(uri, moduleEnabled);
  if (moduleFallback != null) return moduleFallback;

  return _roleRedirect(authState, uri, location);
}

bool _anyModuleEnabled(ClubModule module) => true;

/// Où aller à la place d'une page dont le club a coupé la fonctionnalité
/// (ancien lien, ancienne notification). `null` si la page reste ouverte.
String? _disabledModuleFallback(
  Uri uri,
  bool Function(ClubModule module) moduleEnabled,
) {
  final segments =
      uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
  if (segments.isEmpty) return null;
  if (segments.first == 'stats') {
    return moduleEnabled(ClubModule.statistics) ? null : '/accueil';
  }
  if (segments.length != 3 || segments.first != 'matches') return null;
  final module = switch (segments.last) {
    'prediction' => ClubModule.predictions,
    'vote' => ClubModule.manOfTheMatch,
    _ => null,
  };
  return module == null || moduleEnabled(module)
      ? null
      : '/matches/${segments[1]}';
}

/// Pages réservées à un rôle. Aussi appliqué à la destination mémorisée
/// pendant la connexion ou le chargement : sinon un joueur qui recharge une
/// page d'admin y entrait quand même.
String? _roleRedirect(AuthState authState, Uri uri, String location) {
  final role = authState.profile?.role;
  final isAdmin = role?.isAdmin == true;
  final segments =
      uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
  final isFinalizationRoute =
      location.startsWith('/matches/') && location.endsWith('/finalize');
  final isAdminRoute = location == '/admin' || location.startsWith('/admin/');
  final isBadgeAdminRoute = location == '/admin/badges';
  final isMatchAdminRoute = segments.length == 3 &&
      segments.first == 'matches' &&
      const {'composition', 'guests'}.contains(segments.last);
  final isPlayersRoute = location == '/players';

  if (isFinalizationRoute && !isAdmin) return '/matches';
  if (isMatchAdminRoute && segments.last == 'composition' && !isAdmin) {
    // Lien d'admin ouvert par un joueur (lien partagé, rechargement) : il voit
    // la fiche joueur du match, avec la compo publiée, au lieu d'un écran
    // « Action réservée à l'administrateur ».
    final section = switch (uri.queryParameters['step']) {
      'live' => 'live',
      'effectif' => 'effectif',
      'prediction' => 'prediction',
      _ => 'composition',
    };
    return '/matches/${segments[1]}/lineup?section=$section';
  }
  if ((isAdminRoute || isMatchAdminRoute || isPlayersRoute) && !isAdmin) {
    return '/matches';
  }
  if (isBadgeAdminRoute && !canManageBadges(authState.profile)) {
    return '/armoire';
  }
  return null;
}

/// Redirige vers l'écran de chargement en emportant la destination demandée.
///
/// Sans ce report, un démarrage à froid (lien de réinitialisation, favori,
/// partage) perd la route et sa query string : l'utilisateur atterrit sur la
/// connexion sans jamais voir l'écran qu'il avait demandé.
String? _loadingRedirect(Uri uri, String location) {
  if (location == '/auth/loading') return null;

  final destination = _preservableDestination(uri, location);
  if (destination == null) return '/auth/loading';
  return '/auth/loading?redirect=${Uri.encodeComponent(destination)}';
}

String? _preservableDestination(Uri uri, String location) {
  if (location == '/' || location == '/home' || location == '/accueil') {
    return null;
  }

  final isRecoveryRoute = location == '/auth/new-password' &&
      uri.queryParameters['recovery'] == '1';
  final isSignedOutAuthRoute = location == '/auth/register' ||
      location == '/auth/choose-club' ||
      location == '/auth/confirm-email';
  if (location.startsWith('/auth') &&
      !isRecoveryRoute &&
      !isSignedOutAuthRoute) {
    return null;
  }

  return uri.toString();
}

String? _pendingDestination(String? value) {
  if (value == null || value.isEmpty || value.startsWith('//')) return null;

  final uri = Uri.tryParse(value);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (!uri.path.startsWith('/') || uri.path == '/auth/loading') return null;

  return uri.toString();
}

bool _isRecoveryDestination(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.path == '/auth/new-password' &&
      uri.queryParameters['recovery'] == '1';
}

bool _isSignedOutAuthDestination(String value) {
  final uri = Uri.tryParse(value);
  return uri != null && uri.path == '/auth/register';
}

/// Repli d'une page sportive quand la gestion sportive est coupée : la fiche
/// Effectif d'un match renvoie vers ses pronos, le reste vers le calendrier.
String _sportsManagementDisabledFallback(Uri uri) {
  final segments =
      uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
  if (segments.length == 3 &&
      segments[0] == 'matches' &&
      const {'lineup', 'live'}.contains(segments[2])) {
    return '/matches/${segments[1]}/prediction';
  }
  return '/matches';
}

bool _isSportsManagementRoute(Uri uri) {
  final segments =
      uri.pathSegments.where((segment) => segment.isNotEmpty).toList();

  final isPlayerMatchRoute = segments.length == 3 &&
      segments.first == 'matches' &&
      const {
        'availability',
        'lineup',
        'live',
        'vote',
        'composition',
        'guests',
      }.contains(segments.last);
  final isAdminMatchRoute = segments.length == 4 &&
      segments[0] == 'admin' &&
      segments[1] == 'matches' &&
      segments[3] == 'sport-management';
  final isAdminRotationRoute = segments.length == 2 &&
      segments.first == 'admin' &&
      const {
        'composition',
        'guests',
        'motm',
        'waitlist',
      }.contains(segments.last);
  final isPlayerWaitlistRoute =
      segments.length == 1 && segments.first == 'waitlist';
  // Le module Indisponibilité n'a de sens que si la gestion sportive tourne :
  // sans elle, il n'y a ni effectif convocable ni convocation à éviter.
  final isUnavailabilityRoute =
      segments.length == 1 && segments.first == 'unavailability';

  return isPlayerMatchRoute ||
      isAdminMatchRoute ||
      isAdminRotationRoute ||
      isPlayerWaitlistRoute ||
      isUnavailabilityRoute;
}

String? _safeLocalRedirect(String? value) {
  if (value == null || value.isEmpty || value.startsWith('//')) return null;

  final uri = Uri.tryParse(value);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (!uri.path.startsWith('/') || uri.path.startsWith('/auth')) return null;
  if (uri.path == '/home') return '/accueil';
  if (uri.path == '/pronos' && uri.queryParameters['category'] == 'matches') {
    return '/matches';
  }

  return uri.toString();
}
