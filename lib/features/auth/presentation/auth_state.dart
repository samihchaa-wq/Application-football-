import 'dart:async';
import 'dart:typed_data';

import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/features/auth/data/auth_profile_cache.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

const _signInTimeout = Duration(seconds: 12);
const _invalidCredentialsMessage =
    'Connexion impossible. Vérifie ton identifiant et ton mot de passe.';
const _signInUnavailableMessage =
    'Connexion temporairement indisponible. Vérifie ta connexion et réessaie.';
const _inactiveAccountMessage = 'Ce compte n’est pas actif.';

const _invalidCredentialsWithEmailMessage =
    'Connexion impossible. Vérifie ton mot de passe. Une adresse e-mail ne '
    'marche qu’une fois confirmée : sinon, utilise ton identifiant.';
const _tooManyAttemptsMessage =
    'Trop d’essais pour le moment. Attends quelques minutes puis réessaie.';
const _emailNotConfirmedMessage =
    'Cette adresse e-mail n’est pas encore confirmée. Ouvre le lien reçu par '
    'e-mail, ou connecte-toi avec ton identifiant.';
const _captchaFailedMessage =
    'La vérification anti-robot a échoué. Recharge la page puis réessaie.';

String authSignInErrorMessage(Object error, {bool usedEmail = false}) {
  if (error is supabase.AuthException) {
    final code = error.code?.toLowerCase();
    final message = error.message.toLowerCase();
    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials')) {
      return usedEmail
          ? _invalidCredentialsWithEmailMessage
          : _invalidCredentialsMessage;
    }
    if (error.statusCode == '429' ||
        code == 'over_request_rate_limit' ||
        code == 'over_email_send_rate_limit') {
      return _tooManyAttemptsMessage;
    }
    if (code == 'email_not_confirmed' ||
        message.contains('email not confirmed')) {
      return _emailNotConfirmedMessage;
    }
    if (code == 'captcha_failed' || message.contains('captcha')) {
      return _captchaFailedMessage;
    }
  }
  return _signInUnavailableMessage;
}

/// Raison d'un échec de changement de mot de passe, dite en clair : un mot de
/// passe déjà apparu dans des fuites, une session perdue et une panne ne se
/// règlent pas pareil.
String passwordChangeErrorMessage(Object error) {
  if (error is ArgumentError) {
    return '${error.message}';
  }
  if (error is supabase.AuthException) {
    final code = error.code?.toLowerCase();
    final message = error.message.toLowerCase();
    if (code == 'weak_password' ||
        message.contains('pwned') ||
        message.contains('data breach') ||
        message.contains('known to be weak')) {
      return 'Ce mot de passe est apparu dans des fuites de données. '
          'Choisis-en un autre.';
    }
    if (code == 'same_password') {
      return 'Choisis un mot de passe différent de l’ancien.';
    }
    if (code == 'insufficient_aal' ||
        code == 'reauthentication_needed' ||
        code == 'reauthentication_not_valid') {
      return 'Ce compte est protégé par une double authentification : '
          'le mot de passe ne peut pas être changé depuis l’appli. '
          'Écris au support de Petit Filet.';
    }
    if (error.statusCode == '429' || code == 'over_request_rate_limit') {
      return _tooManyAttemptsMessage;
    }
    if (code == 'session_not_found' ||
        code == 'session_expired' ||
        code == 'refresh_token_not_found' ||
        error.statusCode == '401') {
      return 'Ta session a expiré. Reconnecte-toi puis réessaie.';
    }
  }
  if (error is TimeoutException) {
    return 'Le serveur ne répond pas. Vérifie ta connexion et réessaie.';
  }
  return 'Le mot de passe n’a pas pu être modifié. Réessaie dans un instant.';
}

/// Même chose pour la vérification de l'ancien mot de passe : seule une
/// réponse « identifiants invalides » veut dire « mot de passe incorrect ».
String currentPasswordErrorMessage(Object error) {
  if (error is supabase.AuthException) {
    final code = error.code?.toLowerCase();
    final message = error.message.toLowerCase();
    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials')) {
      return 'Mot de passe actuel incorrect.';
    }
    if (error.statusCode == '429' || code == 'over_request_rate_limit') {
      return _tooManyAttemptsMessage;
    }
    if (error.message == 'Session introuvable.') {
      return 'Ta session a expiré. Reconnecte-toi puis réessaie.';
    }
  }
  return 'Impossible de vérifier ton mot de passe pour le moment. '
      'Vérifie ta connexion et réessaie.';
}

/// Message affiché sur l'écran de connexion après la suppression du compte.
const String accountDeletedNotice = 'Ton compte a été supprimé.';

class AuthState {
  const AuthState({
    this.isLoading = true,
    this.isSaving = false,
    this.isAuthenticated = false,
    this.hasSession = false,
    this.needsClub = false,
    this.isPlatformOperator = false,
    this.profile,
    this.error,
    this.notice,
  });

  /// Résolution de session ou connexion en cours. Le routeur utilise ce
  /// drapeau pour protéger les autres routes, mais garde l'écran de connexion
  /// monté pendant un envoi afin que son retour utilisateur ne soit pas perdu.
  final bool isLoading;

  /// Écriture en cours sur le profil. Volontairement distinct de [isLoading] :
  /// enregistrer un surnom ne doit pas faire sortir l'utilisateur de l'écran
  /// où il se trouve.
  final bool isSaving;
  final bool isAuthenticated;
  final bool hasSession;

  /// Connecté mais rattaché à aucun club : la
  /// personne doit encore rejoindre un club ou en créer un.
  final bool needsClub;

  /// Compte éditeur sans club : il va directement à la Console.
  final bool isPlatformOperator;
  final AuthProfile? profile;
  final String? error;

  /// Information à afficher sur l'écran de connexion, qui n'est pas une
  /// erreur (par exemple « Ton compte a été supprimé. »).
  final String? notice;

  /// Pour les écrans : désactive les actions pendant un chargement comme
  /// pendant un enregistrement.
  bool get isBusy => isLoading || isSaving;

  AuthState copyWith({
    bool? isLoading,
    bool? isSaving,
    bool? isAuthenticated,
    bool? hasSession,
    bool? needsClub,
    bool? isPlatformOperator,
    AuthProfile? profile,
    String? error,
    bool clearError = false,
    bool clearProfile = false,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      hasSession: hasSession ?? this.hasSession,
      needsClub: needsClub ?? this.needsClub,
      isPlatformOperator: isPlatformOperator ?? this.isPlatformOperator,
      profile: clearProfile ? null : (profile ?? this.profile),
      error: clearError ? null : (error ?? this.error),
      // Effacée avec l'erreur : une nouvelle tentative de connexion la retire.
      notice: clearError ? null : notice,
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(
    this._repository, {
    Future<void> Function()? unsubscribeDevice,
    AuthProfileCache? profileCache,
    Future<bool> Function()? accountStillExists,
  })  : _unsubscribeDevice = unsubscribeDevice,
        _accountStillExists = accountStillExists,
        _profileCache = profileCache,
        super(const AuthState()) {
    _authSubscription = _repository.authStateChanges.listen((event) {
      // Supabase.initialize a déjà restauré la session avant que l'application
      // soit montée et le constructeur lance son propre refresh juste après.
      // Un renouvellement de token ne change pas non plus l'identité : le
      // traiter comme une nouvelle session invalide le get_my_profile en cours
      // et peut laisser l'écran bloqué jusqu'au fallback de 15 secondes.
      if (event.event == supabase.AuthChangeEvent.initialSession ||
          event.event == supabase.AuthChangeEvent.tokenRefreshed) {
        return;
      }

      _authGeneration += 1;
      if (event.event == supabase.AuthChangeEvent.signedOut) {
        final preservedError = _signedOutErrorToPreserve ??
            (state.error == _inactiveAccountMessage
                ? _inactiveAccountMessage
                : null);
        _signedOutErrorToPreserve = null;
        _retryRefreshQueued = false;
        _profileFromCache = false;
        unawaited(_profileCache?.clear());
        state = AuthState(
          isLoading: false,
          error: preservedError,
          notice: _accountDeleted ? accountDeletedNotice : null,
        );
        return;
      }
      if (event.event == supabase.AuthChangeEvent.signedIn) {
        _accountDeleted = false;
      }
      // La boucle de réessai n'a de sens qu'après une vraie connexion, le
      // temps que le profil devienne visible.
      final isFreshSignIn = event.event == supabase.AuthChangeEvent.signedIn;
      unawaited(_refreshProfile(retryAfterSignIn: isFreshSignIn));
    },
        // Un renouvellement de session raté pendant une coupure arrive ici
        // comme une erreur. Le client réessaie seul et la session reste
        // ouverte : sans cette écoute, elle remontait comme une panne de
        // l'appli dans le journal d'incidents.
        onError: (Object _) {});
    unawaited(_refreshProfile());
    unawaited(_restoreCachedProfile());
    _loadingFallback = Timer(const Duration(seconds: 15), () {
      if (!state.isLoading) return;
      final hasSession = _repository.hasSession;
      if (hasSession) {
        state = state.copyWith(
          isLoading: false,
          hasSession: true,
          isAuthenticated: state.profile?.isActive == true,
          error:
              'Connexion temporairement indisponible. Réessaie dans un instant.',
        );
      } else {
        state = const AuthState(isLoading: false);
      }
    });
  }

  final AuthRepository _repository;

  /// Demande au serveur si le compte de la session existe encore.
  final Future<bool> Function()? _accountStillExists;

  /// Dernier profil confirmé, gardé sur l'appareil (voir [AuthProfileCache]).
  final AuthProfileCache? _profileCache;

  /// Vrai tant que le profil affiché vient de la copie de l'appareil et n'a
  /// pas encore été confirmé par le serveur.
  bool _profileFromCache = false;

  /// Désinscrit cet appareil des notifications push. Appelée avant la
  /// déconnexion, tant que la session permet encore de supprimer
  /// l'abonnement enregistré.
  final Future<void> Function()? _unsubscribeDevice;
  StreamSubscription<supabase.AuthState>? _authSubscription;
  Timer? _loadingFallback;
  Future<void>? _refreshInFlight;
  bool _retryRefreshQueued = false;
  String? _signedOutErrorToPreserve;

  /// Le compte vient d'être supprimé : plus aucun appel au nom de ce compte
  /// (profil, désinscription des notifications), le serveur les refuserait.
  bool _accountDeleted = false;
  int _authGeneration = 0;

  /// Affiche tout de suite le dernier profil confirmé de ce compte, le temps
  /// que le serveur réponde. Sans effet si le serveur a déjà répondu, si une
  /// connexion ou une déconnexion a eu lieu entre-temps, ou sans session.
  Future<void> _restoreCachedProfile() async {
    final cache = _profileCache;
    if (cache == null || !_repository.hasSession) return;
    final generation = _authGeneration;
    final cached = await cache.read();
    if (cached == null || generation != _authGeneration) return;
    if (!mounted || !state.isLoading || state.profile != null) return;
    _profileFromCache = true;
    state = state.copyWith(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: cached,
    );
  }

  Future<void> _refreshProfile({bool retryAfterSignIn = false}) {
    if (_accountDeleted) return Future.value();
    if (retryAfterSignIn) {
      _retryRefreshQueued = true;
    }

    final existing = _refreshInFlight;
    if (existing != null) return existing;

    final refresh = _drainRefreshQueue(
      initialRetryAfterSignIn: retryAfterSignIn,
    );
    _refreshInFlight = refresh;
    return refresh.whenComplete(() {
      if (identical(_refreshInFlight, refresh)) {
        _refreshInFlight = null;
      }
    });
  }

  Future<void> refreshProfile() => _refreshProfile();

  Future<void> _detectPlatformOperator() async {
    var operator = false;
    try {
      operator = await _repository.isPlatformOperator();
    } catch (_) {
      operator = false;
    }
    if (!mounted || !state.needsClub) return;
    if (operator != state.isPlatformOperator) {
      state = state.copyWith(isPlatformOperator: operator);
    }
  }

  Future<void> _drainRefreshQueue({
    required bool initialRetryAfterSignIn,
  }) async {
    var retryAfterSignIn = initialRetryAfterSignIn;
    do {
      if (retryAfterSignIn) {
        _retryRefreshQueued = false;
      }
      await _performRefresh(retryAfterSignIn: retryAfterSignIn);
      retryAfterSignIn = _retryRefreshQueued;
    } while (retryAfterSignIn);
  }

  Future<bool> _accountIsGone() async {
    final check = _accountStillExists;
    if (check == null) return false;
    try {
      return !await check();
    } catch (_) {
      return false;
    }
  }

  Future<void> _performRefresh({required bool retryAfterSignIn}) async {
    final refreshGeneration = _authGeneration;
    try {
      final profile = await _repository.fetchProfile(
        retryAfterSignIn: retryAfterSignIn,
      );
      if (refreshGeneration != _authGeneration) return;
      _loadingFallback?.cancel();

      final hasSession = _repository.hasSession;
      if (profile == null && hasSession && _repository.currentUserHasNoClub) {
        // Compte sans club, donc pas de
        // profil. Ce n'est pas une panne.
        _profileFromCache = false;
        unawaited(_profileCache?.remember(null));
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          hasSession: true,
          needsClub: true,
          clearProfile: true,
          clearError: true,
        );
        unawaited(_detectPlatformOperator());
        return;
      }
      if (profile == null && hasSession && await _accountIsGone()) {
        if (refreshGeneration != _authGeneration) return;
        // Compte supprimé alors que la session était restée ouverte : retour
        // à la connexion plutôt qu'une appli vide.
        await signOutAfterAccountDeletion();
        return;
      }
      if (profile == null && hasSession) {
        // Un profil seulement lu sur l'appareil n'autorise rien : sans
        // confirmation du serveur, retour au comportement d'origine.
        final fromCache = _profileFromCache;
        _profileFromCache = false;
        if (fromCache) unawaited(_profileCache?.remember(null));
        state = state.copyWith(
          isLoading: false,
          hasSession: true,
          isAuthenticated: !fromCache && state.profile?.isActive == true,
          clearProfile: fromCache,
          error:
              'Connexion temporairement indisponible. Réessaie dans un instant.',
        );
        return;
      }

      _profileFromCache = false;
      unawaited(_profileCache?.remember(profile));
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: profile != null && profile.isActive,
        hasSession: hasSession,
        needsClub: false,
        isPlatformOperator: false,
        profile: profile,
        clearProfile: profile == null,
        clearError: true,
      );

      // Un compte en attente conserve sa session Supabase. Il reste cantonné
      // à l'écran d'attente par le routeur jusqu'à validation par un admin.
      if (profile?.isPending == true) return;

      // Un compte archivé/inactif ne doit en revanche conserver aucune session.
      // Supabase émet `signedOut` avant que `signOut()` ne rende la main. On
      // transmet donc explicitement le message à cet événement interne : sinon
      // il remplace l'état avant que ce refresh puisse afficher l'explication.
      if (profile != null && !profile.isActive) {
        _signedOutErrorToPreserve = _inactiveAccountMessage;
        try {
          await _repository.signOut();
        } catch (_) {
          _signedOutErrorToPreserve = null;
          rethrow;
        }
        if (refreshGeneration != _authGeneration) return;
        _signedOutErrorToPreserve = null;
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          hasSession: false,
          clearProfile: true,
          error: _inactiveAccountMessage,
        );
      }
    } catch (error, stackTrace) {
      AppLogger.error('auth.refresh_session', error, stackTrace);
      if (refreshGeneration != _authGeneration) return;
      _loadingFallback?.cancel();
      final hasSession = _repository.hasSession;
      if (hasSession && _repository.currentUserHasNoClub) {
        // Le serveur refuse de renvoyer un profil à un compte sans club
        // (erreur, pas réponse vide) : ce n'est pas une panne.
        _profileFromCache = false;
        unawaited(_profileCache?.remember(null));
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          hasSession: true,
          needsClub: true,
          clearProfile: true,
          clearError: true,
        );
        unawaited(_detectPlatformOperator());
      } else if (hasSession) {
        state = state.copyWith(
          isLoading: false,
          hasSession: true,
          isAuthenticated: state.profile?.isActive == true,
          error:
              'Connexion temporairement indisponible. Réessaie dans un instant.',
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          hasSession: false,
          clearProfile: true,
          error: 'Le profil n’a pas pu être chargé. Réessaie dans un instant.',
        );
      }
    }
  }

  Future<void> signIn({
    required String username,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository
          .signInWithUsername(username: username, password: password)
          .timeout(_signInTimeout);
      await _refreshProfile(retryAfterSignIn: true);
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        hasSession: _repository.hasSession,
        clearProfile: true,
        error: authSignInErrorMessage(
          error,
          usedEmail: username.contains('@'),
        ),
      );
    }
  }

  /// Prénom et nom connus du compte, pour préremplir l'inscription.
  ({String firstName, String lastName}) get suggestedNames =>
      _repository.suggestedNames;

  /// Changement depuis le profil : le mot de passe actuel est redemandé.
  ///
  /// [confirmTwoFactor] demande le code à 6 chiffres quand le compte en a un.
  /// Il passe après le mot de passe actuel, dont la vérification ouvre une
  /// session neuve, sans code ; le serveur refuserait alors le changement.
  /// Erreur déjà dite ailleurs (fenêtre ouverte) : l'écran dessous n'a pas à
  /// la répéter.
  void clearError() => state = state.copyWith(clearError: true);

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    Future<bool> Function()? confirmTwoFactor,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await _repository
          .verifyCurrentPassword(currentPassword)
          .timeout(_signInTimeout);
    } catch (error, stackTrace) {
      AppLogger.error('auth.verify_current_password', error, stackTrace);
      state = state.copyWith(
        isSaving: false,
        error: currentPasswordErrorMessage(error),
      );
      return false;
    }
    if (confirmTwoFactor != null && !await confirmTwoFactor()) {
      state = state.copyWith(isSaving: false);
      return false;
    }
    return updatePassword(newPassword);
  }

  Future<bool> updatePassword(String password) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await _repository.updatePassword(password).timeout(_signInTimeout);
      await _refreshProfile();
      state = state.copyWith(isSaving: false);
      return true;
    } catch (error, stackTrace) {
      AppLogger.error('auth.update_password', error, stackTrace);
      state = state.copyWith(
        isSaving: false,
        error: passwordChangeErrorMessage(error),
      );
      return false;
    }
  }

  /// Sans cette désinscription, un téléphone prêté ou partagé continuait de
  /// recevoir les notifications du compte précédent. Elle se fait au mieux :
  /// un échec ou une lenteur ne doit jamais empêcher la déconnexion.
  Future<void> _unsubscribeDeviceBestEffort() async {
    final unsubscribe = _unsubscribeDevice;
    if (unsubscribe == null) return;
    try {
      await unsubscribe().timeout(const Duration(seconds: 5));
    } catch (error, stackTrace) {
      AppLogger.error('auth.sign_out.push_unsubscribe', error, stackTrace);
    }
  }

  /// Déconnexion juste après « Supprimer mon compte ».
  ///
  /// Le compte n'existe plus côté serveur : on ne désinscrit pas l'appareil
  /// (ses abonnements sont partis avec le profil) et on ne recharge pas le
  /// profil. L'écran de connexion affiche ensuite [accountDeletedNotice].
  Future<void> signOutAfterAccountDeletion() async {
    _accountDeleted = true;
    _signedOutErrorToPreserve = null;
    _retryRefreshQueued = false;
    _profileFromCache = false;
    await _profileCache?.clear();
    try {
      // La session locale est effacée avant l'appel au serveur, qui peut
      // refuser (compte disparu) : ce refus n'a pas à être signalé.
      await _repository.signOut();
    } catch (_) {}
    state = const AuthState(isLoading: false, notice: accountDeletedNotice);
  }

  Future<void> signOut() async {
    _accountDeleted = false;
    _signedOutErrorToPreserve = null;
    state = state.copyWith(isLoading: true, clearError: true);
    await _unsubscribeDeviceBestEffort();
    _profileFromCache = false;
    await _profileCache?.clear();
    try {
      await _repository.signOut();
      state = const AuthState(isLoading: false);
    } catch (error, stackTrace) {
      AppLogger.error('auth.sign_out', error, stackTrace);
      state = state.copyWith(
        isLoading: false,
        error: 'La déconnexion a échoué.',
      );
    }
  }

  Future<void> updateProfile({
    required String firstName,
    required String lastName,
    String? surnom,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final profile = await _repository.updateProfile(
        firstName: firstName,
        lastName: lastName,
        surnom: surnom,
      );
      _profileFromCache = false;
      unawaited(_profileCache?.remember(profile));
      state = state.copyWith(
        isSaving: false,
        isAuthenticated: profile.isActive,
        hasSession: _repository.hasSession,
        profile: profile,
        clearError: true,
      );
    } catch (error, stackTrace) {
      AppLogger.error('auth.update_profile', error, stackTrace);
      state = state.copyWith(
        isSaving: false,
        error: 'Le profil n’a pas pu être enregistré.',
      );
    }
  }

  Future<void> uploadPhoto({
    required Uint8List bytes,
    required String fileExt,
    PlayerPhotoMode mode = PlayerPhotoMode.player,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final profile = await _repository.uploadProfilePhoto(
        bytes: bytes,
        fileExt: fileExt,
        mode: mode,
      );
      _profileFromCache = false;
      unawaited(_profileCache?.remember(profile));
      state = state.copyWith(
        isSaving: false,
        isAuthenticated: profile.isActive,
        hasSession: _repository.hasSession,
        profile: profile,
        clearError: true,
      );
    } on ProfilePhotoWriteConfirmedButRefreshFailed {
      state = state.copyWith(
        isSaving: false,
        error: 'Photo enregistrée, mais le profil n’a pas pu être actualisé. '
            'Actualise la page.',
      );
    } on ProfilePhotoUploadOutcomeUnknown catch (error, stackTrace) {
      AppLogger.error('auth.upload_photo_outcome_unknown', error, stackTrace);
      state = state.copyWith(
        isSaving: false,
        error: 'Connexion interrompue pendant l’envoi de la photo. '
            'Actualise le profil avant de réessayer.',
      );
    } on ProfilePhotoWriteOutcomeUnknown catch (error, stackTrace) {
      AppLogger.error('auth.photo_write_outcome_unknown', error, stackTrace);
      state = state.copyWith(
        isSaving: false,
        error: 'Connexion interrompue : la photo a peut-être été enregistrée. '
            'Actualise le profil avant de réessayer.',
      );
    } catch (error, stackTrace) {
      AppLogger.error('auth.upload_photo', error, stackTrace);
      state = state.copyWith(
        isSaving: false,
        error: 'La photo n’a pas pu être enregistrée.',
      );
    }
  }

  @override
  void dispose() {
    _loadingFallback?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) {
    final repository = ref.watch(authRepositoryProvider);
    return AuthController(
      repository,
      unsubscribeDevice: () =>
          ref.read(pushSubscriptionsRepositoryProvider).disable(),
      profileCache: AuthProfileCache(
        currentUserId: () =>
            supabase.Supabase.instance.client.auth.currentUser?.id,
      ),
      accountStillExists: () =>
          checkAccountStillExists(supabase.Supabase.instance.client),
    );
  },
);

final isRealAdminProvider = Provider<bool>((ref) {
  return ref.watch(authControllerProvider).profile?.role.isAdmin == true;
});

/// Vrai quand l'écran doit montrer les outils d'admin.
final isAdminViewProvider = Provider<bool>((ref) {
  return ref.watch(isRealAdminProvider);
});
