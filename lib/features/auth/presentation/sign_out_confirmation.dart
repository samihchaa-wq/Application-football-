import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Demande confirmation puis déconnecte l'utilisateur.
///
/// Partagé par le Profil et les Paramètres : les deux boutons « Se
/// déconnecter » posent la même question et agissent de la même façon. La
/// redirection vers l'écran de connexion reste portée par le routeur.
Future<void> confirmAndSignOut(BuildContext context, WidgetRef ref) async {
  if (NouveauDesign.actif) {
    final oui = await nuitQuestion(
      context,
      titre: 'Se déconnecter\u00A0?',
      texte: 'Tu devras te reconnecter pour accéder à l’application.',
      oui: 'Se déconnecter',
    );
    if (!oui || !context.mounted) return;
    await ref.read(authControllerProvider.notifier).signOut();
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => PfDialogue(
      scrollable: true,
      title: const Text('Se déconnecter\u00A0?'),
      content: const Text(
        'Tu devras te reconnecter pour accéder à l’application.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Se déconnecter'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await ref.read(authControllerProvider.notifier).signOut();
}
