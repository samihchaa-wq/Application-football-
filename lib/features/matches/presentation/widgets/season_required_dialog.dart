import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Un club neuf n'a pas encore de saison : ni match ni événement ne peut être
/// enregistré. Un message de quelques secondes se perdait ; cette fenêtre
/// reste jusqu'à un choix et mène directement à la création de la saison.
///
/// Vrai si la saison vient d'être créée : le formulaire, resté derrière avec sa
/// saisie, peut continuer.
Future<bool> showSeasonRequiredDialog(BuildContext context) async {
  final router = GoRouter.of(context);
  final create = NouveauDesign.actif
      ? await nuitQuestion(
          context,
          titre: 'Crée d’abord la saison',
          texte: 'Tout le calendrier est rangé par saison. Crée-la, puis '
              'reviens ici\u00A0: ta saisie est gardée.',
          non: 'Plus tard',
          oui: 'Créer la saison',
        )
      : await showDialog<bool>(
          context: context,
          builder: (dialogContext) => PfDialogue(
            scrollable: true,
            key: const Key('season-required-dialog'),
            title: const Text('Crée d’abord la saison'),
            content: const Text(
              'Tout le calendrier est rangé par saison. Crée-la, puis reviens ici : '
              'ta saisie est gardée.',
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
  if (create != true) return false;
  return await router.push<bool>('/admin/season?retour=1') ?? false;
}
