import 'dart:convert';

import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dernier habillage de club (nom, couleurs, logo) gardé sur l'appareil.
///
/// Sans cette copie, l'application se dessinait d'abord aux couleurs par
/// défaut avec le libellé « Mon club », puis se redessinait en entier
/// plusieurs fois à l'arrivée du club (boutons de la mauvaise couleur,
/// saccade d'environ une demi-seconde au lancement). La copie est liée au
/// compte : un autre compte ne la lit jamais, et la réponse du serveur la
/// remplace dès qu'elle arrive.
abstract final class ClubIdentityCache {
  static const _keyPrefix = 'club_identity_v1_';

  /// Compte dont l'habillage a été restauré au lancement, tant que le serveur
  /// n'a pas confirmé.
  static String? restoredUserId;

  /// Relit la copie du compte [userId] et l'applique avant le premier rendu.
  static Future<void> restore(String? userId) async {
    if (userId == null || userId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_keyPrefix$userId');
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw);
      if (data is! Map) return;
      final name = data['name'];
      final shortName = data['short'];
      if (name is! String || shortName is! String) return;
      ClubIdentity.set(name: name, shortName: shortName);
      // Tous les clubs partagent les couleurs Petit Filet : les couleurs
      // gardées (anciennes) faisaient clignoter l'app en vert au lancement.
      AppTheme.resetClubColors();
      ClubKits.setClubColors();
      final logo = data['logo'];
      ClubIdentity.setLogoUrl(logo is String ? logo : null);
      NouveauDesign.regle(actif: data['design'] != false);
      restoredUserId = userId;
    } catch (_) {
      // Copie illisible : l'application démarre comme avant.
    }
  }

  static Future<void> save(
    String? userId, {
    required String name,
    required String shortName,
    String? logoUrl,
    bool nouveauDesign = false,
  }) async {
    if (userId == null || userId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_keyPrefix$userId',
        jsonEncode({
          'name': name,
          'short': shortName,
          'logo': logoUrl,
          'design': nouveauDesign,
        }),
      );
    } catch (_) {}
  }
}
