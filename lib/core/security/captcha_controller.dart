import 'package:flutter/foundation.dart';

/// Permet à l'écran qui porte la vérification anti-robot de la relancer après
/// un refus du serveur (un jeton ne sert qu'une fois).
class CaptchaController {
  VoidCallback? _onReset;

  /// Branché par le champ de vérification tant qu'il est affiché.
  // ignore: use_setters_to_change_properties
  void attach(VoidCallback? onReset) => _onReset = onReset;

  /// Redemande un jeton neuf. Sans effet si aucun champ n'est affiché.
  void reset() => _onReset?.call();
}
