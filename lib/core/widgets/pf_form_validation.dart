import 'package:flutter/material.dart';

/// Valide un formulaire long et amène la première erreur à l'écran.
///
/// Sans ce défilement, un clic sur le bouton du bas semblait ne rien faire
/// quand le champ en erreur était tout en haut.
bool validateAndRevealFirstError(FormState form) {
  final invalid = form.validateGranularly();
  if (invalid.isEmpty) return true;
  Scrollable.ensureVisible(
    invalid.first.context,
    alignment: .2,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );
  return false;
}
