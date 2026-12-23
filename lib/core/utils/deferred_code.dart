import 'package:petit_filet/core/push/push_client.dart';

/// Au-delà, le rechargement n'a pas eu lieu : l'erreur est rendue.
const _updateTimeout = Duration(seconds: 15);

/// Charge un morceau de programme téléchargé à la demande (`deferred as`).
///
/// Quand une nouvelle version est publiée alors que l'application est
/// ouverte, les morceaux de l'ancienne ne sont plus sur le serveur : l'écran
/// restait « indisponible », et « Réessayer » n'y pouvait rien, jusqu'à ce
/// qu'on ferme l'application (constaté en production le 13/12/2026). La
/// nouvelle version s'installe alors aussitôt. Sans nouvelle version (hors
/// ligne), l'erreur est rendue à l'appelant.
Future<void> loadDeferredCode(
  Future<void> Function() load, {
  Future<String> Function() applyUpdate = appUpdateApplyNow,
}) async {
  try {
    await load();
  } catch (_) {
    // « applying » : la page va se recharger, on attend sans rien afficher.
    if (await applyUpdate() == 'applying') {
      await Future<void>.delayed(_updateTimeout);
    }
    rethrow;
  }
}
