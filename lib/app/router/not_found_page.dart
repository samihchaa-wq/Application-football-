import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';

/// Page affichée pour une adresse que l'appli ne connaît pas.
///
/// Le titre dit tout de suite que le lien est mauvais (et non que l'appli a
/// planté). L'adresse technique n'est pas affichée. Déconnecté, le bouton
/// ramène à l'accueil : le calendrier exige un compte.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key, this.location, this.signedIn = true});

  /// Adresse demandée (gardée pour les journaux, jamais affichée).
  final String? location;

  /// Faux si personne n'est connecté : le bouton mène alors à la connexion.
  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PfAppBar(title: const Text('Page introuvable')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: PfEmptyState(
              key: const Key('not-found-page'),
              icon: NouveauDesign.actif
                  ? NuitIcones.itineraire
                  : Icons.explore_off_outlined,
              title: 'Page introuvable',
              message: 'Cette adresse n’existe pas ou n’est plus disponible.',
              action: FilledButton(
                onPressed: () =>
                    context.go(signedIn ? '/matches' : '/auth/sign-in'),
                child: Text(
                  signedIn ? 'Retour au calendrier' : 'Retour à l’accueil',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
