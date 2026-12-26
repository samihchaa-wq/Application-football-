import 'package:flutter/foundation.dart';

/// L'interrupteur du nouveau design, un par club (`clubs.nouveau_design`).
///
/// Éteint, l'appli est exactement celle d'avant. Allumé, toute l'appli passe
/// au nouveau design d'un coup, sans republier.
abstract final class NouveauDesign {
  /// Pour essayer sans toucher à un club :
  /// `flutter run --dart-define=NOUVEAU_DESIGN=true`.
  static const _force = bool.fromEnvironment('NOUVEAU_DESIGN');

  static final ValueNotifier<bool> _actif = ValueNotifier<bool>(_force);

  static bool get actif => _actif.value;

  /// Prévient l'application, qui se redessine en entier.
  static ValueListenable<bool> get changements => _actif;

  static void regle({required bool actif}) => _actif.value = actif || _force;
}
