import 'dart:async';
import 'dart:typed_data';

import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/security/password_policy.dart';
import 'package:petit_filet/core/storage/account_local_data.dart';
import 'package:petit_filet/core/storage/image_mime.dart';
import 'package:petit_filet/core/storage/profile_photo_urls.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _profilePhotoUploadTimeout = Duration(seconds: 15);
const _profilePhotoWriteTimeout = Duration(seconds: 12);
const _profilePhotoReadTimeout = Duration(seconds: 8);
const _profilePhotoCleanupTimeout = Duration(seconds: 8);

class ProfilePhotoUploadOutcomeUnknown implements Exception {
  const ProfilePhotoUploadOutcomeUnknown();

  @override
  String toString() => 'Profile photo upload outcome is unknown.';
}

class ProfilePhotoWriteOutcomeUnknown implements Exception {
  const ProfilePhotoWriteOutcomeUnknown();

  @override
  String toString() => 'Profile photo reference write outcome is unknown.';
}

class ProfilePhotoWriteConfirmedButRefreshFailed implements Exception {
  const ProfilePhotoWriteConfirmedButRefreshFailed();

  @override
  String toString() =>
      'Profile photo was saved but the refreshed profile could not be read.';
}

Future<void> uploadProfilePhotoObjectWithRetry({
  required Future<void> Function() upload,
  Duration timeout = _profilePhotoUploadTimeout,
  int maxAttempts = 2,
}) async {
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    try {
      await upload().timeout(timeout);
      return;
    } on StorageException {
      // Le serveur Storage a répondu explicitement : ce n'est pas un accusé
      // réseau perdu et l'appelant doit conserver cette erreur certaine.
      rethrow;
    } catch (_) {
      // Le chemin est stable et l'upload est en upsert : un second essai ne
      // crée pas un nouvel objet si le premier accusé réseau s'est perdu.
    }
  }
  throw const ProfilePhotoUploadOutcomeUnknown();
}

Future<void> confirmProfilePhotoReferenceWrite({
  required Future<void> Function() submit,
  required Future<String?> Function() readBack,
  required Future<void> Function() cleanup,
  required String expectedPath,
  Duration writeTimeout = _profilePhotoWriteTimeout,
  Duration readTimeout = _profilePhotoReadTimeout,
  Duration cleanupTimeout = _profilePhotoCleanupTimeout,
}) async {
  Future<void> bestEffortCleanup() async {
    try {
      await cleanup().timeout(cleanupTimeout);
    } catch (_) {
      // La suppression est compensatoire : elle ne doit jamais masquer la
      // cause originale de l'échec de sauvegarde.
    }
  }

  try {
    await submit().timeout(writeTimeout);
    return;
  } on PostgrestException {
    await bestEffortCleanup();
    rethrow;
  } on StateError {
    await bestEffortCleanup();
    rethrow;
  } catch (_) {
    // Réponse réseau perdue : la base peut avoir validé photo_url. Il serait
    // dangereux de supprimer le fichier avant d'avoir relu la source de vérité.
  }

  try {
    final currentPath = await readBack().timeout(readTimeout);
    if (currentPath == expectedPath) {
      return;
    }
    await bestEffortCleanup();
    throw StateError('La photo du profil n’a pas pu être enregistrée.');
  } on StateError {
    rethrow;
  } catch (_) {
    // Impossible de savoir si la référence a été écrite : on conserve le
    // fichier. Le supprimer pourrait casser un profil déjà mis à jour.
    throw const ProfilePhotoWriteOutcomeUnknown();
  }
}

/// Faux seulement quand le serveur d'identité dit clairement que le compte de
/// la session n'existe plus (supprimé alors que la session reste ouverte).
/// Réseau coupé, lenteur ou doute : on répond vrai, pour ne jamais
/// déconnecter quelqu'un à tort.
Future<bool> checkAccountStillExists(SupabaseClient client) async {
  try {
    await client.auth.getUser().timeout(const Duration(seconds: 12));
    return true;
  } on AuthException catch (error) {
    final code = error.code?.toLowerCase();
    if (code == 'user_not_found' || code == 'session_not_found') return false;
    final status = int.tryParse(error.statusCode ?? '');
    return !(status == 403 || status == 404);
  } catch (_) {
    return true;
  }
}

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;
  final Map<bool, Future<AuthProfile?>> _profileFetchesInFlight = {};

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  bool get hasSession =>
      _client.auth.currentSession != null || _client.auth.currentUser != null;

  Future<void> signInWithUsername({
    required String username,
    required String password,
  }) async {
    final normalized = username.trim().toLowerCase();
    final String email;
    if (normalized.contains('@')) {
      email = await _resolveLoginEmail(normalized, password);
    } else {
      email = '$normalized@${AppConfig.usernameDomain}';
    }
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    if (response.session == null || response.user == null) {
      throw const AuthException('Session non créée après authentification.');
    }
  }

  /// Adresse e-mail confirmée d'un compte -> adresse interne de connexion.
  /// Le serveur ne la rend que si le mot de passe est le bon. Sinon, ou service
  /// injoignable : on garde l'adresse saisie (l'échec sera « identifiants
  /// incorrects », comme pour un mauvais mot de passe).
  Future<String> _resolveLoginEmail(String email, String password) async {
    try {
      final response = await _client.functions.invoke(
        'account-email',
        body: {'action': 'resolve-login', 'email': email, 'password': password},
      );
      final data = response.data;
      final resolved = data is Map ? data['email'] as String? : null;
      if (resolved != null && resolved.isNotEmpty) return resolved;
    } on FunctionsHttpException catch (error) {
      // Trop de recherches d'adresse : on le dit, au lieu de retenter avec
      // l'adresse brute qui échouerait en « identifiants incorrects ».
      if (error.status == 429) {
        throw const AuthException(
          'Too many requests',
          statusCode: '429',
          code: 'over_request_rate_limit',
        );
      }
    } catch (_) {}
    return email;
  }

  /// Vrai quand la personne est connectée mais que son compte n'est rattaché à
  /// aucun club (le club n'est inscrit que par le serveur).
  bool get currentUserHasNoClub {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    final clubId = user.appMetadata['club_id'];
    return clubId == null || '$clubId'.isEmpty;
  }

  /// Vrai si ce compte est un compte éditeur (accès à la Console). Le serveur
  /// est seul juge : il refuse la lecture de la Console aux autres comptes.
  Future<bool> isPlatformOperator() async {
    try {
      await _client
          .rpc('platform_control_overview')
          .timeout(const Duration(seconds: 12));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Prénom et nom connus du compte de connexion (peuvent être vides).
  ({String firstName, String lastName}) get suggestedNames {
    final metadata = _client.auth.currentUser?.userMetadata ?? const {};
    String text(String key) => '${metadata[key] ?? ''}'.trim();
    var first = text('first_name');
    var last = text('last_name');
    if (first.isEmpty && last.isEmpty) {
      final full =
          text('full_name').isNotEmpty ? text('full_name') : text('name');
      final parts = full.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
      if (parts.isNotEmpty) {
        first = parts.first;
        last = parts.skip(1).join(' ');
      }
    }
    return (firstName: first, lastName: last);
  }

  /// Crée un compte via l'inscription publique (prénom + nom, sans e-mail).
  /// Retourne l'identifiant généré par le serveur, à communiquer au joueur.
  Future<String> registerAccount({
    required String firstName,
    required String lastName,
    required String password,
  }) async {
    final passwordError = PasswordPolicy.validate(password);
    if (passwordError != null) throw ArgumentError(passwordError);

    final FunctionResponse response;
    try {
      response = await _client.functions.invoke(
        'register-account',
        body: {
          'firstName': capitalizePersonName(firstName),
          'lastName': capitalizePersonName(lastName),
          'password': password,
        },
      );
    } on FunctionsHttpException catch (error) {
      throw functionHttpError(
        error,
        fallback: 'La création du compte a échoué.',
      );
    }
    final data = response.data;
    final username = data is Map ? data['username'] as String? : null;
    if (response.status != 200 || username == null || username.isEmpty) {
      final message = data is Map ? data['error'] as String? : null;
      throw StateError(message ?? 'La création du compte a échoué.');
    }
    return username;
  }

  /// Vérifie le mot de passe actuel avant d'en accepter un nouveau : une
  /// session laissée ouverte ne suffit pas à prendre le compte.
  Future<void> verifyCurrentPassword(String password) async {
    final email = _client.auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      throw const AuthException('Session introuvable.');
    }
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> updatePassword(String password) async {
    final passwordError = PasswordPolicy.validate(password);
    if (passwordError != null) throw ArgumentError(passwordError);

    try {
      await _client.auth.updateUser(UserAttributes(password: password));
    } on AuthException catch (error) {
      // Mot de passe déjà enregistré (nouvel essai après un échec de
      // finalisation) : on termine quand même le changement.
      if (error.code != 'same_password') rethrow;
    }

    final profile = await fetchProfile();
    if (profile?.mustChangePassword == true) {
      final result = await _client.rpc('complete_password_change');
      if (result != true) {
        throw StateError('Le changement de mot de passe n’a pas été finalisé.');
      }
    }
  }

  Future<void> signOut() async {
    _profileFetchesInFlight.clear();
    // Les URLs signées des photos appartiennent au compte qui se déconnecte :
    // elles ne doivent pas survivre à la session suivante.
    await ProfilePhotoUrlCache.instance.clear();
    // Calendrier, historique et événements gardés pour ce compte.
    await AccountLocalData.clear();
    await _client.auth.signOut();
  }

  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) {
    if (_client.auth.currentUser == null) return Future.value(null);

    final existing = _profileFetchesInFlight[retryAfterSignIn];
    if (existing != null) return existing;

    final request = _fetchProfileFromServer(retryAfterSignIn: retryAfterSignIn);
    _profileFetchesInFlight[retryAfterSignIn] = request;
    return request.whenComplete(() {
      if (identical(_profileFetchesInFlight[retryAfterSignIn], request)) {
        _profileFetchesInFlight.remove(retryAfterSignIn);
      }
    });
  }

  /// `null` : le serveur répond, mais ce compte n'a pas de profil (compte sans
  /// club, compte éditeur, ou compte supprimé depuis un autre appareil).
  Future<AuthProfile?> _fetchProfileFromServer({
    required bool retryAfterSignIn,
  }) async {
    // Une seule tentative laissait l'écran « Connexion temporairement
    // indisponible » dès qu'un réseau mobile se réveillait lentement ou que
    // le jeton avait expiré pendant l'absence. Trois tentatives courtes,
    // avec renouvellement de la session si le jeton est expiré.
    final attempts = retryAfterSignIn ? 5 : 3;
    var sessionRefreshed = false;
    Object? lastError;
    for (var attempt = 0; attempt < attempts; attempt++) {
      try {
        final response = await _client
            .rpc('get_my_profile')
            .timeout(const Duration(seconds: 12));
        if (response == null) return null;
        return AuthProfile.fromJson(Map<String, dynamic>.from(response as Map));
      } catch (error) {
        lastError = error;
        // Sans club, il n'y aura jamais de profil : insister faisait durer la
        // connexion 6 secondes pour rien.
        if (_isMissingProfile(error) && currentUserHasNoClub) return null;
        if (!sessionRefreshed && _isExpiredToken(error)) {
          sessionRefreshed = true;
          try {
            await _client.auth.refreshSession();
          } catch (_) {
            // Refus réel du serveur d'identité : la dernière erreur reste.
          }
        }
        if (attempt + 1 < attempts) {
          await Future<void>.delayed(
            Duration(milliseconds: 300 * (attempt + 1)),
          );
        }
      }
    }
    if (_isMissingProfile(lastError)) return null;
    throw lastError ?? StateError('Le profil n’a pas pu être chargé.');
  }

  Future<AuthProfile> updateProfile({
    required String firstName,
    required String lastName,
    String? surnom,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Ta session a expiré. Reconnecte-toi.');
    }

    final updated = await _client
        .from('profiles')
        .update({
          'first_name': capitalizePersonName(firstName),
          'last_name': capitalizePersonName(lastName),
          'surnom': capitalizePersonName(surnom ?? ''),
        })
        .eq('id', userId)
        .select('id')
        .maybeSingle();
    if (updated == null) {
      throw StateError('Le profil n’a pas pu être modifié.');
    }

    // `profiles` est la source de vérité de l'identité affichée dans l'app.
    // Les métadonnées Auth ne servent qu'au bootstrap initial d'un compte ;
    // les réécrire ici créerait une seconde étape susceptible d'échouer après
    // une sauvegarde de profil déjà réussie.
    final profile = await fetchProfile();
    if (profile == null) {
      throw StateError('Le profil mis à jour est introuvable.');
    }
    return profile;
  }

  Future<AuthProfile> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileExt,
    PlayerPhotoMode mode = PlayerPhotoMode.player,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Ta session a expiré. Reconnecte-toi.');
    }

    final image = validateImageUpload(bytes, fileExt: fileExt);
    final path =
        '$userId/${mode.filename(DateTime.now().millisecondsSinceEpoch, image.extension)}';
    final bucket = _client.storage.from('profile-photos');

    // Un retry reprend exactement le même chemin avec upsert=true : si le
    // premier upload a réussi mais que son accusé s'est perdu, la seconde
    // tentative ne crée pas un second objet.
    await uploadProfilePhotoObjectWithRetry(
      upload: () async {
        await bucket.uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: image.mimeType,
            // Chaque photo a son propre nom : le navigateur peut la garder
            // un an sans jamais afficher l'ancienne.
            cacheControl: '31536000',
            upsert: true,
          ),
        );
      },
    );

    // Le bucket profile-photos est privé : une URL publique y renvoie
    // systématiquement « Bucket not found ». On stocke le chemin relatif, que
    // PlayerAvatar resigne à l'affichage.
    await confirmProfilePhotoReferenceWrite(
      expectedPath: path,
      submit: () async {
        final updated = await _client
            .from('profiles')
            .update({'photo_url': path})
            .eq('id', userId)
            .select('id')
            .maybeSingle();
        if (updated == null) {
          throw StateError('La photo du profil n’a pas pu être enregistrée.');
        }
      },
      readBack: () async {
        final current = await _client
            .from('profiles')
            .select('photo_url')
            .eq('id', userId)
            .maybeSingle();
        return current?['photo_url']?.toString();
      },
      cleanup: () async {
        await bucket.remove([path]);
      },
    );

    _profileFetchesInFlight.clear();
    try {
      final profile = await fetchProfile();
      if (profile == null) {
        throw StateError('Le profil mis à jour est introuvable.');
      }
      return profile;
    } catch (_) {
      // La référence photo_url est déjà confirmée. Ne surtout pas compenser
      // en supprimant le fichier parce qu'un simple refresh du profil échoue.
      throw const ProfilePhotoWriteConfirmedButRefreshFailed();
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

/// Jeton d'accès expiré ou illisible : se corrige en renouvelant la session.
/// Réponse de `get_my_profile` pour un compte connecté mais sans profil.
bool _isMissingProfile(Object? error) =>
    error is PostgrestException && error.message == 'Profile not found';

bool _isExpiredToken(Object error) {
  if (error is PostgrestException) {
    return const {'PGRST301', 'PGRST302', 'PGRST303'}.contains(error.code);
  }
  return error is AuthException;
}
