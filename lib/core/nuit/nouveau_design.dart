import 'package:flutter/foundation.dart';

/// L'interrupteur du nouveau design, un par club (`clubs.nouveau_design`).
///
/// Allumé pour tout le monde : visiteur, compte sans club, nouveau club. Un club
/// remis à l'ancien en base le retrouve d'un coup, sans republier.
abstract final class NouveauDesign {
  /// Pour essayer sans toucher à un club :
  /// `flutter run --dart-define=NOUVEAU_DESIGN=true`.
  static const _force = bool.fromEnvironment('NOUVEAU_DESIGN');

  /// Tant qu'aucun club n'a dit le contraire.
  static const auDepart = true;

  static final ValueNotifier<bool> _actif =
      ValueNotifier<bool>(auDepart || _force);

  static bool get actif => _actif.value;

  /// Prévient l'application, qui se redessine en entier.
  static ValueListenable<bool> get changements => _actif;

  static void regle({required bool actif}) => _actif.value = actif || _force;
}
