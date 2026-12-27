import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminProfileItem {
  const AdminProfileItem({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.surnom,
    required this.username,
    required this.passwordSet,
    required this.role,
    required this.status,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String surnom;
  final String username;
  final bool passwordSet;
  final String role;
  final String status;

  String get fullName => capitalizePersonName('$firstName $lastName');

  String get displayName {
    final nickname = capitalizePersonName(surnom);
    if (nickname.isNotEmpty) return nickname;
    final first = capitalizePersonName(firstName);
    if (first.isNotEmpty) return first;
    return fullName.isEmpty ? 'Compte sans nom' : fullName;
  }
}

class AdminHistoricalPlayer {
  const AdminHistoricalPlayer({
    required this.id,
    required this.name,
    required this.matchesPlayed,
    required this.goals,
    required this.linkedProfileId,
  });

  final int id;
  final String name;
  final int matchesPlayed;
  final int goals;
  final String? linkedProfileId;
}

class AdminSeasonItem {
  const AdminSeasonItem({
    required this.id,
    required this.name,
    required this.status,
  });

  final String id;
  final String name;
  final String status;

  /// Dernier jour de la saison : le 30 juin de la seconde année du nom
  /// (« 2026-2027 » finit le 30/06/2027). Null si le nom est hors format.
  DateTime? get endsOn {
    final match = RegExp(r'^(\d{4})-(\d{4})$').firstMatch(name.trim());
    if (match == null) return null;
    return DateTime(int.parse(match.group(2)!), 6, 30);
  }
}

/// Phrase de fin de saison montrée à l'admin ([court] : nouveau design), et si elle demande d'agir
/// bientôt. La saison se finit toute seule le 1er juillet ; l'admin peut la
/// finir avant.
({String text, bool urgent})? seasonEndNotice(
  AdminSeasonItem season,
  DateTime now, {
  bool court = false,
}) {
  final end = season.endsOn;
  if (end == null) return null;
  const months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];
  final endText =
      '${AppFormats.dayOfMonth(end.day)} ${months[end.month - 1]} ${end.year}';
  final today = DateTime(now.year, now.month, now.day);
  final days = end.difference(today).inDays;
  if (court) {
    return (
      text: switch (days) {
        < 0 => 'La saison est finie depuis le $endText. Elle se ferme toute '
            'seule. Un match joué sans résultat est attendu 14 jours, puis '
            'annulé.',
        0 => 'Dernier jour de la saison aujourd’hui, le $endText. Elle se '
            'termine toute seule demain.',
        <= 14 => 'Fin de saison dans ${AppFormats.counted(days, 'jour')}, le '
            '$endText. Elle se termine toute seule le lendemain.',
        _ => 'Fin prévue le $endText. Elle se termine toute seule le '
            'lendemain.',
      },
      urgent: days <= 14,
    );
  }
  if (days < 0) {
    return (
      text: 'La saison est finie depuis le $endText. Elle va être terminée '
          'automatiquement. Un match joué sans résultat est attendu '
          '14 jours, puis annulé.',
      urgent: true,
    );
  }
  if (days <= 14) {
    return (
      text: days == 0
          ? 'Dernier jour de la saison aujourd’hui ($endText). Finis-la '
              'quand tu veux, sinon elle se termine toute seule demain.'
          : 'Fin de saison dans $days jour${days > 1 ? 's' : ''} ($endText). '
              'Finis-la quand tu veux, sinon elle se termine toute seule '
              'le lendemain.',
      urgent: true,
    );
  }
  return (
    text: 'Fin prévue le $endText. Elle se termine toute seule le jour '
        'suivant si tu ne la finis pas avant.',
    urgent: false,
  );
}

/// Nom proposé pour la prochaine saison : la saison de football en cours
/// (1er juillet - 30 juin), sans jamais reprendre le nom d'une saison
/// existante. Finir « 2026-2027 » en novembre
/// 2026 proposait encore « 2026-2027 », que le serveur refuse de rouvrir.
String suggestedNewSeasonName(
  Iterable<AdminSeasonItem> seasons,
  DateTime now,
) {
  // Une saison commence le 1er juillet : de janvier à juin, on est encore
  // dans la saison commencée l'année précédente.
  var start = now.month >= 7 ? now.year : now.year - 1;
  for (final season in seasons) {
    final match = RegExp(r'^(\d{4})-\d{4}$').firstMatch(season.name.trim());
    final existingStart = match == null ? null : int.parse(match.group(1)!);
    if (existingStart != null && existingStart >= start) {
      start = existingStart + 1;
    }
  }
  return '$start-${start + 1}';
}

class AdminDashboardData {
  const AdminDashboardData({
    required this.profiles,
    required this.seasons,
    required this.openSeasonId,
  });

  final List<AdminProfileItem> profiles;
  final List<AdminSeasonItem> seasons;
  final String? openSeasonId;
}

class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  Future<AdminDashboardData> fetchDashboard() async {
    final seasonsRaw = await _client
        .from('seasons')
        .select('id, name, status')
        .order('name', ascending: false);
    final seasons = (seasonsRaw as List)
        .map((row) => Map<String, dynamic>.from(row))
        .map(
          (row) => AdminSeasonItem(
            id: row['id'].toString(),
            name: row['name'].toString(),
            status: row['status'].toString(),
          ),
        )
        .toList();
    final openSeason = seasons.where((season) => season.status == 'open');
    final openSeasonId = openSeason.isEmpty ? null : openSeason.first.id;

    final profilesRaw = await _client.rpc('staff_list_profiles');
    final profiles = (profilesRaw as List)
        .map((row) => Map<String, dynamic>.from(row))
        .map((row) {
      final rawRole = (row['role'] ?? 'pronostiqueur').toString();
      return AdminProfileItem(
        id: row['id'].toString(),
        firstName: (row['first_name'] ?? '').toString(),
        lastName: (row['last_name'] ?? '').toString(),
        surnom: (row['surnom'] ?? '').toString(),
        username: (row['username'] ?? '').toString(),
        passwordSet: row['password_set'] != false,
        // Compatibilité pendant la transition de production : l'ancien
        // rôle « moderateur » est présenté comme Admin.
        role: rawRole == 'moderateur' ? 'admin' : rawRole,
        status: (row['status'] ?? 'active').toString(),
      );
    }).toList()
      // La liste affiche le nom affiché (surnom compris) : elle est donc
      // rangée selon lui. Triée par prénom, « Zizou » tombait entre Karim et
      // Maxime.
      ..sort(
        (a, b) => personNameSortKey(a.displayName)
            .compareTo(personNameSortKey(b.displayName)),
      );

    return AdminDashboardData(
      profiles: profiles,
      seasons: seasons,
      openSeasonId: openSeasonId,
    );
  }

  /// Génère côté serveur un lien de réinitialisation à usage unique, sans
  /// envoyer d'e-mail. Retourne ce lien (à transmettre par l'admin au joueur
  /// par le canal de son choix) : en l'ouvrant, le joueur choisit directement
  /// son nouveau mot de passe.
  ///
  /// La copie dans le presse-papiers est volontairement laissée à l'appelant,
  /// déclenchée par un geste explicite : sur le web (iOS Safari/PWA notamment),
  /// une écriture presse-papiers après un `await` est bloquée par le navigateur
  /// et ferait échouer toute l'opération alors que le lien a déjà été généré
  /// côté serveur.
  Future<String> resetAccountPassword(String userId) async {
    final FunctionResponse resetResponse;
    try {
      resetResponse = await _client.functions.invoke(
        'manage-user',
        body: {'action': 'reset-password', 'userId': userId},
      );
    } on FunctionsHttpException catch (error) {
      throw functionHttpError(error, fallback: 'La réinitialisation a échoué.');
    }
    final resetData = resetResponse.data;
    if (resetResponse.status < 200 ||
        resetResponse.status >= 300 ||
        resetData is! Map ||
        resetData['reset'] != true) {
      final message = resetData is Map && resetData['error'] != null
          ? resetData['error'].toString()
          : 'La réinitialisation a échoué.';
      throw StateError(message);
    }

    final resetLink = (resetData['resetLink'] ?? '').toString();
    if (resetLink.isEmpty) {
      throw StateError('Le lien de réinitialisation n’a pas été retourné.');
    }

    return resetLink;
  }

  Future<void> deleteAccount(String userId) async {
    final FunctionResponse response;
    try {
      response = await _client.functions.invoke(
        'manage-user',
        body: {'action': 'delete', 'userId': userId},
      );
    } on FunctionsHttpException catch (error) {
      throw functionHttpError(
        error,
        fallback: 'La suppression du compte a échoué.',
      );
    }
    final data = response.data;
    if (response.status < 200 ||
        response.status >= 300 ||
        data is! Map ||
        data['deleted'] != true) {
      final message = data is Map && data['error'] != null
          ? data['error'].toString()
          : 'La suppression du compte a échoué.';
      throw StateError(message);
    }
  }

  Future<void> _updatePrivilegedProfileFields({
    required String profileId,
    String? role,
    String? status,
    bool? isGoalkeeper,
  }) async {
    final result = await _client.rpc(
      'admin_update_profile_fields',
      params: {
        'p_profile_id': profileId,
        'p_role': role,
        'p_status': status,
        'p_is_goalkeeper': isGoalkeeper,
      },
    );
    if (result != true) {
      throw StateError('Le profil n’a pas pu être mis à jour.');
    }
  }

  Future<void> updateProfileStatus(String profileId, String status) async {
    if (!const ['active', 'archived'].contains(status)) {
      throw ArgumentError('Statut invalide.');
    }
    await _updatePrivilegedProfileFields(profileId: profileId, status: status);
  }

  /// Attribue l'un des deux niveaux d'accès applicatifs.
  Future<void> updateProfileRole(String profileId, String role) async {
    if (!const ['pronostiqueur', 'admin'].contains(role)) {
      throw ArgumentError('Rôle invalide.');
    }
    await _updatePrivilegedProfileFields(profileId: profileId, role: role);
  }

  Future<void> validateProfile(
    String profileId, {
    String? seasonPlayerId,
  }) async {
    final result = await _client.rpc(
      'staff_validate_profile',
      params: {'p_profile_id': profileId, 'p_season_player_id': seasonPlayerId},
    );
    if (result != true) {
      throw StateError('Le compte n’a pas pu être validé.');
    }
  }

  /// Liste des joueurs de l'historique importé (pour le rattachement).
  Future<List<AdminHistoricalPlayer>> fetchHistoricalPlayers() async {
    final rows = await _client.rpc('staff_list_historical_players');
    return (rows as List? ?? const [])
        .map((row) => Map<String, dynamic>.from(row as Map))
        .map(
          (row) => AdminHistoricalPlayer(
            id: (row['id'] as num).toInt(),
            name: (row['player_name'] ?? '').toString(),
            matchesPlayed: (row['matches_played'] as num?)?.toInt() ?? 0,
            goals: (row['goals'] as num?)?.toInt() ?? 0,
            linkedProfileId: row['profile_id']?.toString(),
          ),
        )
        .toList();
  }

  /// Rattache (ou détache si [historicalId] est null) l'historique d'un joueur
  /// à un compte, par identifiant. Les badges sont recalculés côté serveur.
  Future<void> setHistoricalProfile({
    required String profileId,
    required int? historicalId,
  }) async {
    final result = await _client.rpc(
      'staff_set_historical_profile',
      params: {'p_profile_id': profileId, 'p_historical_id': historicalId},
    );
    if (result != true) {
      throw StateError('L’historique n’a pas pu être rattaché.');
    }
  }

  Future<String> createSeason(String name) async {
    final trimmed = name.trim();
    if (!RegExp(r'^\d{4}-\d{4}$').hasMatch(trimmed)) {
      throw ArgumentError('Le nom doit respecter le format 2026-2027.');
    }
    final startYear = int.parse(trimmed.substring(0, 4));
    final endYear = int.parse(trimmed.substring(5));
    if (endYear != startYear + 1) {
      throw ArgumentError('La saison doit couvrir deux années consécutives.');
    }
    final result = await _client.rpc(
      'open_or_create_season',
      params: {'p_name': trimmed},
    );
    final id = result?.toString() ?? '';
    if (id.isEmpty) {
      throw StateError('La saison n’a pas pu être ouverte.');
    }
    return id;
  }

  Future<void> setSeasonStatus(String seasonId, String status) async {
    if (!const ['open', 'terminee', 'archived'].contains(status)) {
      throw ArgumentError('Statut de saison invalide.');
    }
    final result = await _client.rpc(
      'set_season_status',
      params: {'p_season_id': seasonId, 'p_status': status},
    );
    if (result != true) {
      throw StateError('Le statut de la saison n’a pas pu être modifié.');
    }
  }

  /// Lignes (statut, date de validation) des matchs d'une saison, pour savoir
  /// si on peut la finir.
  Future<List<Map<String, dynamic>>> fetchSeasonMatchStates(
    String seasonId,
  ) async {
    final rows = await _client
        .from('matches')
        .select('status, result_validated_at')
        .eq('season_id', seasonId);
    return [
      for (final row in rows as List) Map<String, dynamic>.from(row as Map),
    ];
  }

  /// Envoie une notification écrite par l'admin aux destinataires choisis.
  /// Renvoie le nombre de destinataires réellement retenus par le serveur.
  Future<int> sendCustomNotification({
    required String title,
    required String body,
    required List<String> profileIds,
  }) async {
    final result = await _client.rpc(
      'admin_send_custom_push',
      params: {'p_title': title, 'p_body': body, 'p_profile_ids': profileIds},
    );
    return (result as num?)?.toInt() ?? 0;
  }
}

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(ref.watch(supabaseClientProvider));
});

final adminDashboardProvider = FutureProvider<AdminDashboardData>((ref) async {
  try {
    return await ref.watch(adminRepositoryProvider).fetchDashboard();
  } catch (error, stackTrace) {
    // L'écran n'affiche qu'un message simple : le détail reste ici.
    AppLogger.error('admin.dashboard.load', error, stackTrace);
    rethrow;
  }
});

/// Raison pour laquelle une saison ne peut pas être finie maintenant, ou null
/// si c'est possible. Même règle que la base : aucun match en attente et
/// aucun compte rendu encore corrigeable (24 h par défaut, réglable par le
/// club). La base reste juge.
String? seasonArchiveBlocker(
  List<Map<String, dynamic>> matches,
  DateTime now,
) {
  const finished = {'termine', 'archive', 'annule'};
  final pending =
      matches.where((m) => !finished.contains(m['status']?.toString())).length;
  if (pending > 0) {
    return pending == 1
        ? 'Impossible pour l’instant : 1 match n’est pas terminé.'
        : 'Impossible pour l’instant : $pending matchs ne sont pas terminés.';
  }
  DateTime? lastValidated;
  for (final m in matches) {
    if (m['status']?.toString() != 'termine') continue;
    final at = DateTime.tryParse(m['result_validated_at']?.toString() ?? '');
    if (at != null && (lastValidated == null || at.isAfter(lastValidated))) {
      lastValidated = at;
    }
  }
  if (lastValidated != null) {
    final window = ClubRules.correctionWindow;
    if (lastValidated.add(window).isAfter(now)) {
      return 'Impossible pour l’instant : un match vient d’être validé. '
          'Les corrections restent ouvertes ${window.inHours} h après la '
          'validation.';
    }
  }
  return null;
}

/// Raison qui bloque « Finir la saison » (null = possible ou inconnu). Relue à
/// chaque ouverture de la page : elle dépend aussi de l'heure qu'il est.
final seasonArchiveBlockerProvider =
    FutureProvider.autoDispose.family<String?, String>((ref, seasonId) async {
  final rows =
      await ref.watch(adminRepositoryProvider).fetchSeasonMatchStates(seasonId);
  return seasonArchiveBlocker(rows, ServerClock.now());
});
