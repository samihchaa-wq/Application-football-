import 'dart:typed_data';

import 'package:petit_filet/core/storage/image_mime.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/security/password_policy.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/feature_flags/domain/feature_flags.dart';
import 'package:petit_filet/features/players/data/kit_photos_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Le club du compte connecté.
class Club {
  const Club({
    required this.id,
    required this.name,
    required this.shortName,
    required this.inviteCode,
    this.inviteCodeExpiresAt,
    this.primaryColor,
    this.secondaryColor,
    this.logoPath,
    this.kits,
    this.timezone,
  });

  factory Club.fromJson(Map<String, dynamic> json) => Club(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        shortName: json['short_name'] as String? ?? '',
        inviteCode: json['invite_code'] as String? ?? '',
        inviteCodeExpiresAt: DateTime.tryParse(
          json['invite_code_expires_at'] as String? ?? '',
        ),
        primaryColor: json['primary_color'] as String?,
        secondaryColor: json['secondary_color'] as String?,
        logoPath: json['logo_path'] as String?,
        kits: json['kits'],
        timezone: json['timezone'] as String?,
      );

  final String id;
  final String name;
  final String shortName;
  final String inviteCode;

  /// Fin de validité du code d'invitation (null : le code n'expire pas, cas
  /// d'un club neuf dont le code n'a jamais été renouvelé).
  final DateTime? inviteCodeExpiresAt;

  /// Couleurs du club au format « #RRGGBB » (null : couleurs par défaut).
  final String? primaryColor;
  final String? secondaryColor;

  /// Chemin du logo dans l'espace d'images (null : écusson neutre).
  final String? logoPath;

  /// Maillots réglés par le club (null : maillots par défaut). Voir
  /// [ClubKits.parse].
  final Object? kits;

  /// Fuseau du club (« Europe/Paris ») : toutes les heures s'affichent et se
  /// saisissent dans ce fuseau. Null : Paris.
  final String? timezone;

  /// Lien d'inscription à partager : il ouvre la page d'inscription avec le
  /// code du club déjà rempli.
  String get inviteLink => buildInviteLink(inviteCode);

  /// Vrai quand la date de fin du code est passée : le lien ne permet alors
  /// plus à personne de s'inscrire.
  bool inviteCodeIsExpired([DateTime? now]) {
    final end = inviteCodeExpiresAt;
    return end != null && !end.isAfter(now ?? ServerClock.now());
  }
}

String buildInviteLink(String inviteCode, {String? publicAppUrl}) {
  final base = publicAppUrl ?? AppConfig.publicAppUrl;
  final normalizedBase = base.endsWith('/') ? base : '$base/';
  return '$normalizedBase#/auth/register?code=$inviteCode';
}

/// Format d'un code d'invitation : 8 à 12 lettres ou chiffres, sans 0, 1, I ni O.
/// Coordonnées du club, saisies par ses administrateurs et visibles par ses
/// membres. Tous les champs sont facultatifs.
class ClubContact {
  const ClubContact({
    this.contactName,
    this.email,
    this.phone,
    this.postalAddress,
    this.website,
    this.registrationNumber,
  });

  factory ClubContact.fromJson(Map<String, dynamic> json) {
    String? text(Object? value) {
      final trimmed = value?.toString().trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    }

    return ClubContact(
      contactName: text(json['contact_name']),
      email: text(json['contact_email']),
      phone: text(json['contact_phone']),
      postalAddress: text(json['postal_address']),
      website: text(json['website']),
      registrationNumber: text(json['registration_number']),
    );
  }

  final String? contactName;
  final String? email;
  final String? phone;
  final String? postalAddress;
  final String? website;

  /// Numéro RNA, SIREN ou SIRET de l'association.
  final String? registrationNumber;
}

final RegExp inviteCodePattern = RegExp(r'^[A-Z2-9]{8,12}$');

/// Nettoie ce que la personne a tapé ou collé : espaces, tirets, minuscules.
String normalizeInviteCode(String input) =>
    input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

/// Une fonctionnalité que l'administrateur peut activer ou non pour son club.
enum ClubModule {
  predictions(
    'predictions',
    'Pronostics et classement',
    'Les pronostics des membres avant chaque match et leur classement.',
  ),
  statistics(
    'statistics',
    'Statistiques',
    'L’onglet Statistiques : classements, stats de l’équipe et des joueurs.',
  ),
  manOfTheMatch(
    'man_of_the_match',
    'Homme du match',
    'Le vote de l’Homme du match après chaque rencontre.',
  ),
  liveMode(
    'live_mode',
    'Match en direct',
    'Le suivi du match en direct (score, buteurs) et les alertes de but.',
  ),
  badges(
    'badges',
    'Badges',
    'Récompenses débloquées par les joueurs et leur armoire à badges.',
  ),
  seasonWrapped(
    'season_wrapped',
    'Bilan de fin de saison',
    'Le récapitulatif personnel proposé à chaque joueur en fin de saison.',
  ),
  weather(
    'weather',
    'Météo du match',
    'La météo prévue au coup d’envoi, sur la fiche du match.',
  );

  const ClubModule(this.key, this.label, this.description);

  /// Nom de la fonctionnalité côté serveur.
  final String key;
  final String label;
  final String description;
}

/// État des fonctionnalités du club reçu du serveur.
class ClubModules {
  const ClubModules(this._enabled);

  const ClubModules.allEnabled() : _enabled = const {};

  const ClubModules.allDisabled()
      : _enabled = const {
          'predictions': false,
          'statistics': false,
          'man_of_the_match': false,
          'live_mode': false,
          'badges': false,
          'season_wrapped': false,
          'weather': false,
        };

  factory ClubModules.fromJson(Object? json) {
    if (json is! Map ||
        ClubModule.values.any((module) => json[module.key] is! bool)) {
      throw const FormatException(
        'Les fonctionnalités du club sont incomplètes.',
      );
    }
    return ClubModules({
      for (final entry in json.entries)
        if (entry.value is bool) '${entry.key}': entry.value as bool,
    });
  }

  final Map<String, bool> _enabled;

  bool isEnabled(ClubModule module) => _enabled[module.key] ?? true;
}

/// Une règle du club réglable par l'administrateur (délai, heure…).
class ClubRule {
  const ClubRule({
    required this.key,
    required this.label,
    required this.description,
    required this.unit,
    required this.group,
    required this.defaultValue,
    required this.min,
    required this.max,
    required this.value,
  });

  factory ClubRule.fromJson(Map<String, dynamic> json) => ClubRule(
        key: json['key'] as String,
        label: json['label'] as String? ?? '',
        description: json['description'] as String? ?? '',
        unit: json['unit'] as String? ?? '',
        group: json['group'] as String? ?? '',
        defaultValue: (json['default'] as num).toInt(),
        min: (json['min'] as num).toInt(),
        max: (json['max'] as num).toInt(),
        value: (json['value'] as num).toInt(),
      );

  final String key;
  final String label;
  final String description;
  final String unit;
  final String group;
  final int defaultValue;
  final int min;
  final int max;
  final int value;
}

/// Déclaration d'âge faite à l'inscription. En France, un mineur de moins de
/// 15 ans ne peut s'inscrire qu'avec l'accord d'un parent.
enum AgeConfirmation {
  fifteenOrMore('15_or_more'),
  parentalConsent('parental_consent');

  const AgeConfirmation(this.serverValue);

  final String serverValue;
}

/// Résultat d'une inscription.
class ClubRegistration {
  const ClubRegistration({
    required this.username,
    required this.clubName,
    required this.isActive,
    this.emailConfirmationSent = false,
  });

  /// Identifiant de connexion généré par le serveur.
  final String username;
  final String clubName;

  /// Vrai pour le créateur d'un club : son compte est utilisable tout de
  /// suite. Faux pour un membre qui rejoint : il attend la validation.
  final bool isActive;

  /// Vrai si un e-mail de confirmation a été envoyé à l'adresse indiquée.
  final bool emailConfirmationSent;
}

class ClubRepository {
  ClubRepository(this._client, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final SupabaseClient _client;
  final DateTime Function() _now;

  /// Début de la dernière lecture réussie de chaque réglage du club.
  final Map<String, DateTime> _configurationReadStarts = {};

  /// Début de la plus ancienne des trois dernières lectures réussies (club,
  /// modules, règles), ou `null` si l'une d'elles n'a jamais abouti.
  ///
  /// Tout changement fait avant ce moment est déjà dans ce que l'appli
  /// affiche : inutile de tout relire quand le temps réel le rappelle en se
  /// branchant.
  DateTime? get configurationReadSince {
    const keys = ['club', 'modules', 'rules'];
    if (!keys.every(_configurationReadStarts.containsKey)) return null;
    return keys
        .map((key) => _configurationReadStarts[key]!)
        .reduce((a, b) => a.isBefore(b) ? a : b);
  }

  Future<T> _readConfiguration<T>(String key, Future<T> Function() read) async {
    final startedAt = _now();
    final value = await _readAtStartup(read);
    _configurationReadStarts[key] = startedAt;
    return value;
  }

  /// Le club du compte connecté. Les règles de la base ne laissent voir que
  /// celui-là.
  Future<Club> fetchMyClub() => _readConfiguration('club', () async {
        final row = await _client
            .from('clubs')
            .select(
              'id,name,short_name,invite_code,invite_code_expires_at,primary_color,secondary_color,logo_path,kits,timezone',
            )
            .single();
        return Club.fromJson(row);
      });

  /// Lecture des réglages du club, tolérante au réveil de l'appli.
  Future<T> _readAtStartup<T>(Future<T> Function() read) => readClubSettings(
        read,
        currentAccessToken: () => _client.auth.currentSession?.accessToken,
        refreshSession: () async {
          await _client.auth.refreshSession();
        },
      );

  /// Enregistre les maillots du club, en nombre libre. Réservé aux administrateurs.
  Future<List<ClubKit>> updateKits(List<ClubKit> kits) async {
    final result = await _client.rpc(
      'admin_update_club_kits',
      params: {
        'p_kits': [for (final kit in kits) kit.toJson()],
      },
    );
    final saved = ClubKits.parse(result);
    if (saved == null) throw StateError('Les maillots n’ont pas pu changer.');
    return saved;
  }

  /// Remplace le code d'invitation du club. Réservé aux administrateurs.
  Future<String> regenerateInviteCode() async {
    final result = await _client.rpc('admin_regenerate_club_invite_code');
    if (result is! String || result.isEmpty) {
      throw StateError('Le code n’a pas pu être renouvelé.');
    }
    return result;
  }

  /// Change le nom et le nom court du club. Réservé aux administrateurs.
  Future<Club> updateIdentity({
    required String name,
    required String shortName,
  }) async {
    final result = await _client.rpc(
      'admin_update_club_identity',
      params: {'p_name': name.trim(), 'p_short_name': shortName.trim()},
    );
    if (result is! Map) throw StateError('Le club n’a pas pu être modifié.');
    return Club.fromJson(Map<String, dynamic>.from(result));
  }

  /// Change les deux couleurs du club (« #RRGGBB »). Réservé aux
  /// administrateurs.
  Future<Club> updateColors({
    required String primary,
    required String secondary,
  }) async {
    final result = await _client.rpc(
      'admin_update_club_colors',
      params: {'p_primary': primary, 'p_secondary': secondary},
    );
    if (result is! Map) throw StateError('Les couleurs n’ont pas pu changer.');
    return Club.fromJson(Map<String, dynamic>.from(result));
  }

  /// Adresse publique du logo du club, ou null.
  String? logoUrl(Club club) {
    final path = club.logoPath;
    if (path == null || path.isEmpty) return null;
    return _client.storage.from('badge-images').getPublicUrl(path);
  }

  /// Envoie l'image comme logo du club. Réservé aux administrateurs.
  Future<Club> uploadLogo(
    Uint8List bytes,
    String fileExt,
    String clubId,
  ) async {
    // Le contenu fait foi, pas l'extension : un fichier illisible était
    // enregistré comme logo, et tout le club voyait un écusson vide.
    final image = validateImageUpload(bytes, fileExt: fileExt);
    // Chaque envoi prend un nouveau nom : le navigateur peut garder l'image
    // un an sans jamais afficher l'ancienne.
    final path = 'club-logos/$clubId/'
        '${DateTime.now().millisecondsSinceEpoch}.${image.extension}';
    await _client.storage.from('badge-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: image.mimeType,
            cacheControl: '31536000',
            upsert: false,
          ),
        );
    return _setLogoPath(path);
  }

  /// Retire le logo : l'écusson neutre revient.
  Future<Club> removeLogo() => _setLogoPath(null);

  Future<Club> _setLogoPath(String? path) async {
    final result = await _client.rpc(
      'admin_set_club_logo',
      params: {'p_path': path},
    );
    if (result is! Map) throw StateError('Le logo n’a pas pu être changé.');
    return Club.fromJson(Map<String, dynamic>.from(result));
  }

  /// Terrain à domicile du club connecté, sans accès aux autres clubs (RLS).
  Future<String?> fetchHomeAddress() async {
    final row = await _client
        .from('club_settings')
        .select('home_address')
        .maybeSingle();
    final address = row?['home_address']?.toString().trim();
    return address == null || address.isEmpty ? null : address;
  }

  /// Enregistre ou efface le terrain par défaut du club. Admin uniquement ;
  /// le RPC vérifie le rôle et contraint l'écriture au club courant.
  Future<String?> updateHomeAddress(String? address) async {
    final result = await _client.rpc(
      'admin_set_club_home_address',
      params: {'p_address': address},
    );
    if (result != null && result is! String) {
      throw StateError('L’adresse du terrain n’a pas pu être enregistrée.');
    }
    return result as String?;
  }

  /// Coordonnées du club (e-mail, téléphone, adresse…), lisibles par les
  /// membres du club.
  Future<ClubContact> fetchContact() async {
    final row = await _client
        .from('club_settings')
        .select(
          'contact_name, contact_email, contact_phone, postal_address, '
          'website, registration_number',
        )
        .maybeSingle();
    return row == null ? const ClubContact() : ClubContact.fromJson(row);
  }

  /// Enregistre les coordonnées du club. Admin uniquement ; le serveur
  /// vérifie le rôle, le format de chaque champ et le club courant.
  Future<ClubContact> updateContact(ClubContact contact) async {
    final result = await _client.rpc(
      'admin_set_club_contact',
      params: {
        'p_contact_name': contact.contactName,
        'p_email': contact.email,
        'p_phone': contact.phone,
        'p_postal_address': contact.postalAddress,
        'p_website': contact.website,
        'p_registration_number': contact.registrationNumber,
      },
    );
    if (result is! Map) {
      throw StateError('Les coordonnées n’ont pas pu être enregistrées.');
    }
    return ClubContact.fromJson(Map<String, dynamic>.from(result));
  }

  /// Nombre habituel de convoqués (1 à 30) du club, lu côté serveur.
  Future<int> fetchUsualSquadSize() async {
    final payload = await _client.rpc('get_public_feature_flags');
    return FeatureFlagsSnapshot.fromRpc(payload)
        .sportsManagement
        .usualSquadSize;
  }

  /// Change la taille habituelle des convocations futures.
  /// Le serveur vérifie rôle, bornes et isolation entre clubs.
  Future<int> updateUsualSquadSize(int value) async {
    if (value < 1 || value > 30) {
      throw RangeError.range(value, 1, 30, 'value');
    }
    final payload = await _client.rpc(
      'admin_set_club_usual_squad_size',
      params: {'p_size': value},
    );
    if (payload is! num || payload.toInt() != value) {
      throw StateError('Le nombre de convoqués n’a pas pu être enregistré.');
    }
    return payload.toInt();
  }

  /// Les fonctionnalités activées pour le club du compte connecté.
  Future<ClubModules> fetchModules() => _readConfiguration(
        'modules',
        () async => ClubModules.fromJson(await _client.rpc('get_club_modules')),
      );

  /// Active ou désactive une fonctionnalité. Réservé aux administrateurs.
  Future<ClubModules> setModule(
    ClubModule module, {
    required bool enabled,
  }) async {
    return ClubModules.fromJson(
      await _client.rpc(
        'admin_set_club_module',
        params: {'p_key': module.key, 'p_enabled': enabled},
      ),
    );
  }

  /// Les règles du club avec leur valeur actuelle.
  Future<List<ClubRule>> fetchRules() =>
      _readConfiguration('rules', _fetchRules);

  Future<List<ClubRule>> _fetchRules() async {
    final result = await _client.rpc('get_club_rules');
    if (result is! List || result.isEmpty || result.any((row) => row is! Map)) {
      throw const FormatException('Les règles du club sont indisponibles.');
    }
    return [
      for (final row in result)
        if (row is Map) ClubRule.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// Change une règle ; [value] à null rétablit la valeur par défaut.
  /// Réservé aux administrateurs.
  Future<List<ClubRule>> setRule(String key, int? value) async {
    final result = await _client.rpc(
      'admin_set_club_rule',
      params: {'p_key': key, 'p_value': value},
    );
    if (result is List) {
      return [
        for (final row in result)
          if (row is Map) ClubRule.fromJson(Map<String, dynamic>.from(row)),
      ];
    }
    return fetchRules();
  }

  /// Crée un compte dans un club existant, à partir de son code d'invitation.
  Future<ClubRegistration> joinClub({
    required String inviteCode,
    required String firstName,
    required String lastName,
    required String password,
    required String acceptedTermsVersion,
    required AgeConfirmation ageConfirmation,
    String? email,
    String? captchaToken,
  }) {
    return _register({
      'mode': 'join',
      if (captchaToken != null) 'captchaToken': captchaToken,
      'acceptedTermsVersion': acceptedTermsVersion,
      'ageConfirmation': ageConfirmation.serverValue,
      'inviteCode': normalizeInviteCode(inviteCode),
      'firstName': capitalizePersonName(firstName),
      'lastName': capitalizePersonName(lastName),
      'password': password,
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    }, password);
  }

  /// Crée un club ; le demandeur en devient le premier administrateur.
  Future<ClubRegistration> createClub({
    required String clubName,
    String? clubShortName,
    required String firstName,
    required String lastName,
    required String password,
    required String acceptedTermsVersion,
    required String acceptedClubContractVersion,
    required AgeConfirmation ageConfirmation,
    String? email,
    String? captchaToken,
  }) {
    return _register({
      'mode': 'create',
      if (captchaToken != null) 'captchaToken': captchaToken,
      'acceptedTermsVersion': acceptedTermsVersion,
      'acceptedClubContractVersion': acceptedClubContractVersion,
      'ageConfirmation': ageConfirmation.serverValue,
      'clubName': clubName.trim(),
      if (clubShortName != null && clubShortName.trim().isNotEmpty)
        'clubShortName': clubShortName.trim(),
      'firstName': capitalizePersonName(firstName),
      'lastName': capitalizePersonName(lastName),
      'password': password,
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    }, password);
  }

  /// Rattache le compte connecté (sans club) à un club : rejoindre avec un
  /// code d'invitation, ou en créer un.
  Future<ClubRegistration> claimClub({
    required bool create,
    String? inviteCode,
    String? clubName,
    String? clubShortName,
    required String firstName,
    required String lastName,
    required String acceptedTermsVersion,
    String? acceptedClubContractVersion,
    required AgeConfirmation ageConfirmation,
  }) async {
    final FunctionResponse response;
    try {
      response = await _client.functions.invoke(
        'claim-club',
        body: {
          'mode': create ? 'create' : 'join',
          if (!create) 'inviteCode': normalizeInviteCode(inviteCode ?? ''),
          if (create) 'clubName': (clubName ?? '').trim(),
          if (create && (clubShortName ?? '').trim().isNotEmpty)
            'clubShortName': clubShortName!.trim(),
          'firstName': capitalizePersonName(firstName),
          'lastName': capitalizePersonName(lastName),
          'acceptedTermsVersion': acceptedTermsVersion,
          if (create && acceptedClubContractVersion != null)
            'acceptedClubContractVersion': acceptedClubContractVersion,
          'ageConfirmation': ageConfirmation.serverValue,
        },
      );
    } on FunctionsHttpException catch (error) {
      throw functionHttpError(
        error,
        fallback: 'Le rattachement au club a échoué.',
      );
    }
    final data = response.data;
    if (response.status != 200 || data is! Map || data['username'] == null) {
      final message = data is Map ? data['error'] as String? : null;
      throw StateError(message ?? 'Le rattachement au club a échoué.');
    }
    // Le club vient d'être inscrit dans le compte : on renouvelle la session
    // pour que l'application le voie.
    await _client.auth.refreshSession();
    return ClubRegistration(
      username: data['username'] as String,
      clubName: data['clubName'] as String? ?? '',
      isActive: data['status'] == 'active',
    );
  }

  Future<ClubRegistration> _register(
    Map<String, dynamic> body,
    String password,
  ) async {
    final passwordError = PasswordPolicy.validate(password);
    if (passwordError != null) throw ArgumentError(passwordError);

    final FunctionResponse response;
    try {
      response = await _client.functions.invoke('register-account', body: body);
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
    return ClubRegistration(
      username: username,
      clubName: (data as Map)['clubName'] as String? ?? '',
      isActive: data['status'] == 'active',
      emailConfirmationSent: data['emailConfirmationSent'] == true,
    );
  }
}

/// À l'ouverture, l'appli affiche le compte gardé sur le téléphone avant que
/// la session soit renouvelée : les réglages du club partaient alors avec un
/// jeton expiré, le bandeau « réglages indisponibles » et les couleurs par
/// défaut s'affichaient, puis tout se corrigeait. Ici, un jeton expiré est
/// renouvelé (sauf si quelqu'un l'a déjà fait pendant la requête) et un
/// réseau qui se réveille a droit à un second essai.
Future<T> readClubSettings<T>(
  Future<T> Function() read, {
  required String? Function() currentAccessToken,
  required Future<void> Function() refreshSession,
  Duration retryDelay = const Duration(milliseconds: 600),
}) async {
  final tokenBefore = currentAccessToken();
  try {
    return await read();
  } on PostgrestException catch (error) {
    if (!const {'PGRST301', 'PGRST302', 'PGRST303'}.contains(error.code)) {
      rethrow;
    }
    final tokenNow = currentAccessToken();
    if (tokenNow == null || tokenNow == tokenBefore) {
      try {
        await refreshSession();
      } catch (_) {
        throw error;
      }
    }
    return read();
  } on FormatException {
    rethrow;
  } catch (_) {
    // Réseau lent au réveil (délai dépassé, connexion coupée) : un essai de plus.
    await Future<void>.delayed(retryDelay);
    return read();
  }
}

final clubRepositoryProvider = Provider<ClubRepository>((ref) {
  return ClubRepository(ref.watch(supabaseClientProvider));
});

/// Une identité de compte, pas seulement « connecté ». Deux comptes peuvent
/// se succéder sans passage observable par false pendant le renouvellement.
final clubSessionIdentityProvider = Provider<String?>((ref) {
  return ref.watch(
    authControllerProvider.select(
      (state) => state.isAuthenticated ? state.profile?.id : null,
    ),
  );
});

/// Le club du compte connecté.
final myClubProvider = FutureProvider.autoDispose<Club>((ref) {
  if (ref.watch(clubSessionIdentityProvider) == null) {
    throw StateError('Le compte du club n’est pas encore disponible.');
  }
  return ref.watch(clubRepositoryProvider).fetchMyClub();
});

/// La requête est reconstruite au changement de compte. Riverpod écarte la
/// réponse d'une ancienne requête, même si celle-ci arrive après la nouvelle.
final clubModulesProvider = FutureProvider<ClubModules>((ref) {
  if (ref.watch(clubSessionIdentityProvider) == null) {
    return const ClubModules.allDisabled();
  }
  return ref.watch(clubRepositoryProvider).fetchModules();
});

final clubRulesProvider = FutureProvider<List<ClubRule>>((ref) {
  if (ref.watch(clubSessionIdentityProvider) == null) return const [];
  return ref.watch(clubRepositoryProvider).fetchRules();
});

/// Un état inconnu ou en erreur ne vaut jamais une autorisation d'affichage.
///
/// Une simple relecture des réglages du même compte (retour au premier plan,
/// signal distant) garde la dernière réponse du serveur : sinon le trophée,
/// l'onglet Statistiques et le mode live disparaissent puis reviennent, et
/// l'application entière est redessinée deux fois. Un changement de compte
/// reste bloqué jusqu'à la réponse du nouveau compte.
final clubModuleEnabledProvider = Provider.family<bool, ClubModule>((
  ref,
  module,
) {
  final modules = ref.watch(clubModulesProvider);
  if (modules.hasError) return false;
  if (modules.isLoading && !modules.isRefreshing) return false;
  return modules.valueOrNull?.isEnabled(module) ?? false;
});

/// Même question pour choisir une page ou un onglet, avec une troisième
/// réponse : `null`, pas encore de réponse du serveur pour ce compte.
///
/// À la connexion, Riverpod garde pendant la lecture la valeur d'avant, celle
/// d'un appareil sans compte (« tout coupé »). La prendre pour celle du club
/// renvoyait vers une autre page tout lien ouvert appli fermée : badge,
/// pronostic, statistiques.
final clubModuleStateProvider = Provider.family<bool?, ClubModule>((
  ref,
  module,
) {
  final modules = ref.watch(clubModulesProvider);
  if (modules.isLoading && !modules.isRefreshing) return null;
  if (modules.hasError) return null;
  return modules.valueOrNull?.isEnabled(module);
});

/// Le choix du club pour les photos des joueurs, et ses photos par maillot.
final kitPhotosProvider = FutureProvider<Object?>((ref) async {
  if (ref.watch(clubSessionIdentityProvider) == null) return null;
  return ref.watch(kitPhotosRepositoryProvider).fetch();
});

/// Même invalidation après un signal distant, un retour au premier plan et
/// une écriture locale. Les règles métiers restent autoritaires côté SQL.
void refreshClubConfiguration(void Function(ProviderOrFamily) invalidate) {
  invalidate(myClubProvider);
  invalidate(clubModulesProvider);
  invalidate(clubRulesProvider);
  invalidate(kitPhotosProvider);
}
