import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:flutter/material.dart';

/// Bouton « i » : l'aide ne s'affiche qu'à la demande, dans une boîte de
/// dialogue, au lieu d'occuper de la place en permanence.
class PfInfoButton extends StatelessWidget {
  const PfInfoButton({
    required this.title,
    required this.message,
    super.key,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Informations : $title',
        icon: Icon(
          NouveauDesign.actif ? NuitIcones.info : Icons.info_outlined,
          size: 20,
        ),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => PfDialogue(
            title: Text(title),
            content: SingleChildScrollView(child: Text(message)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Fermer'),
              ),
            ],
          ),
        ),
      );
}
