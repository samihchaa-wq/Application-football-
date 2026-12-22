import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Un club neuf n'a pas encore de saison : un match ne peut pas être
/// enregistré. Un message de quelques secondes se perdait ; cette fenêtre
/// reste jusqu'à un choix et mène directement à la création de la saison.
Future<void> showSeasonRequiredDialog(BuildContext context) async {
  final router = GoRouter.of(context);
  final create = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      key: const Key('season-required-dialog'),
      title: const Text('Crée d’abord la saison'),
      content: const Text(
        'Un match appartient à une saison. Crée-la une seule fois, puis '
        'reviens ajouter ton match.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Plus tard'),
        ),
        FilledButton(
          key: const Key('season-required-create'),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Créer la saison'),
        ),
      ],
    ),
  );
  if (create == true) {
    await router.push('/admin/season');
  }
}
