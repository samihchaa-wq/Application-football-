import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class IncidentErrorView extends StatelessWidget {
  const IncidentErrorView({
    required this.title,
    required this.message,
    required this.incidentReference,
    this.onRetry,
    super.key,
  });

  final String title;
  final String message;
  final String incidentReference;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: NuitCouleurs.sol,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: NuitSeule(
              icone: NuitIcones.erreur,
              titre: title,
              texte: message,
              ecart: 6,
              bouton: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SelectableText(
                    'Référence : $incidentReference',
                    textAlign: TextAlign.center,
                    style: NuitTexte.petit.enGris,
                  ),
                  if (onRetry != null) ...[
                    const SizedBox(height: 14),
                    NuitBouton.noir('Réessayer', onTap: onRetry),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
