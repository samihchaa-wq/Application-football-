import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:flutter/material.dart';

/// Avertit l'administrateur qu'un lien d'inscription est mort, au lieu de le
/// laisser le partager : le joueur qui l'ouvrirait n'aurait aucun moyen de
/// s'inscrire.
Future<void> showExpiredInviteNotice(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => PfDialogue(
      scrollable: true,
      title: const Text('Ce lien ne marche plus'),
      content: const Text(
        'Le code d’invitation a expiré : personne ne peut s’inscrire avec '
        'ce lien. Dans Paramètres › Réglages du club › Membres et '
        'invitations, appuie sur «\u00A0Changer le code\u00A0» pour en obtenir un '
        'nouveau.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Compris'),
        ),
      ],
    ),
  );
}
