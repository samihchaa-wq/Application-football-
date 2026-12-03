import 'package:supabase_flutter/supabase_flutter.dart';

/// L'heure du serveur, pour ne pas dépendre de l'horloge du téléphone.
///
/// Un téléphone en avance ou en retard fausse tout ce qui compare « maintenant »
/// à une heure donnée par le serveur : minute du Live, fin des pronostics,
/// délai de suppression ou de correction d'un match. On mesure donc une fois
/// l'écart avec le serveur et on le corrige ensuite.
///
/// Le serveur reste juge : il refuse lui-même tout ce qui est hors délai. Ce
/// décalage ne sert qu'à afficher ou masquer les bons boutons.
class ServerClock {
  ServerClock._();

  static Duration _offset = Duration.zero;

  /// Écart mesuré (serveur moins téléphone). Nul tant que rien n'est mesuré.
  static Duration get offset => _offset;

  /// Maintenant, à l'heure du serveur.
  static DateTime now() => DateTime.now().add(_offset);

  /// Calcule l'écart à partir d'une réponse du serveur. L'instant du serveur
  /// est supposé pris au milieu de l'aller-retour.
  static void calibrate({
    required DateTime serverNow,
    required DateTime sentAt,
    required DateTime receivedAt,
  }) {
    final midpoint = sentAt.add(receivedAt.difference(sentAt) ~/ 2);
    _offset = serverNow.difference(midpoint);
  }

  /// Revient à l'heure du téléphone (déconnexion, tests).
  static void reset() => _offset = Duration.zero;

  /// Mesure l'écart avec le serveur. Sans réponse (hors ligne, fonction
  /// absente), l'écart précédent est gardé : jamais d'erreur affichée.
  static Future<void> sync(SupabaseClient Function() clientOf) async {
    try {
      final client = clientOf();
      final sentAt = DateTime.now();
      final value = await client.rpc<dynamic>('server_now');
      final receivedAt = DateTime.now();
      final serverNow = DateTime.tryParse('$value');
      if (serverNow == null) return;
      calibrate(
        serverNow: serverNow,
        sentAt: sentAt,
        receivedAt: receivedAt,
      );
    } catch (_) {
      // Volontaire : on garde l'horloge du téléphone.
    }
  }
}
