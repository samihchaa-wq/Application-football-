import 'package:flutter/material.dart';

/// Demande « Quitter sans enregistrer ? ». Vrai si la personne veut quitter.
Future<bool> confirmDiscardChanges(BuildContext context) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: const Text('Quitter sans enregistrer\u00A0?'),
      content: const Text('Ce que tu as saisi sera perdu.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Continuer la saisie'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Quitter'),
        ),
      ],
    ),
  );
  return leave ?? false;
}

/// Entoure un formulaire : le retour (bouton, geste, touche) demande une
/// confirmation tant que [hasChanges] renvoie vrai. Sans changement, ou
/// pendant un enregistrement, le retour se comporte comme d'habitude.
///
/// À poser sur une page ouverte avec `push` : la sortie utilise `pop`.
class UnsavedChangesGuard extends StatelessWidget {
  const UnsavedChangesGuard({
    super.key,
    required this.hasChanges,
    required this.child,
    this.saving = false,
  });

  final bool Function() hasChanges;
  final bool saving;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || saving) return;
        final navigator = Navigator.of(context);
        if (!hasChanges()) {
          navigator.pop();
          return;
        }
        final leave = await confirmDiscardChanges(context);
        if (leave && context.mounted) navigator.pop();
      },
      child: child,
    );
  }
}
