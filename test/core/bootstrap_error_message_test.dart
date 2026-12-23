import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/main.dart';

/// Écran « Impossible de démarrer l'application » : la phrase dit quoi faire.
void main() {
  test('cookies bloqués : dit de les autoriser, pas de patienter', () {
    // Texte exact de Chrome, puis de Safari et Firefox.
    for (final error in [
      "SecurityError: Failed to read the 'localStorage' property from "
          "'Window': Access is denied for this document.",
      'SecurityError: The operation is insecure.',
    ]) {
      expect(bootstrapErrorMessage(error), contains('Autorise-les'));
    }
  });

  test('service indisponible : réessayer dans un instant', () {
    expect(
      bootstrapErrorMessage(StateError('SUPABASE_URL manquante')),
      contains('Réessaie dans un instant'),
    );
  });
}
