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
    if (NouveauDesign.actif) {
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
    final headlineStyle = Theme.of(context).textTheme.headlineSmall;

    return Material(
      color: AppTheme.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: headlineStyle?.copyWith(
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(message, textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    SelectableText(
                      'Référence : $incidentReference',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (onRetry != null) ...[
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: onRetry,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
