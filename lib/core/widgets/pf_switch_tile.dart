import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:flutter/material.dart';

/// Ligne « libellé + bouton d'information + interrupteur » lisible par un
/// lecteur d'écran.
///
/// Un `SwitchListTile` dont le titre contient un bouton (« Informations »)
/// fusionne le libellé, le bouton et l'interrupteur dans un seul nœud
/// d'accessibilité : l'état activé/désactivé s'y perd, et sur le web le
/// lecteur d'écran n'annonçait aucun interrupteur. Ici l'interrupteur reste
/// un nœud à part qui porte le libellé et son état ; le bouton
/// d'information reste atteignable à côté.
class PfSwitchTile extends StatelessWidget {
  const PfSwitchTile({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.trailingInfo,
    this.help,
    this.hint,
  });

  /// Texte affiché et annoncé avec l'interrupteur.
  final String label;
  final bool value;

  /// `null` : interrupteur grisé (réglage verrouillé ou en cours d'envoi).
  final ValueChanged<bool>? onChanged;

  /// Bouton placé juste après le libellé (en général « Informations »).
  final Widget? trailingInfo;

  /// Ligne d'aide courte sous le libellé.
  final Widget? help;

  /// Texte d'aide lu par le lecteur d'écran avec l'interrupteur.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: NuitInterrupteur(
            texte: label,
            aide: help,
            valeur: value,
            onChange: onChanged,
          ),
        ),
        if (trailingInfo != null) trailingInfo!,
      ],
    );
  }
}
