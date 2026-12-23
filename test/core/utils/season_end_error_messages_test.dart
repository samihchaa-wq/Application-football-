import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// « Finir la saison » refusé par le serveur : l'administrateur doit savoir
/// quoi faire, pas seulement que c'est impossible.
void main() {
  test(
      'fenêtre de correction : dire d’attendre, sans durée (réglable par club)',
      () {
    const error = PostgrestException(
      message: 'Une saison ne peut pas être archivée pendant une fenêtre de '
          'correction de match.',
      code: '22023',
    );
    expect(
      humanizeError(error),
      'Un match vient d’être validé et peut encore être corrigé. '
      'Tu pourras finir la saison une fois ce délai passé.',
    );
  });

  test('vote de l’Homme du match ouvert : le message du serveur s’affiche', () {
    const message = 'Le vote de l’Homme du match est encore ouvert. '
        'Tu pourras finir la saison une fois le vote clos.';
    expect(
      humanizeError(const PostgrestException(message: message, code: '22023')),
      message,
    );
  });

  test('matchs restants : dire de les valider ou les annuler', () {
    const error = PostgrestException(
      message:
          'Une saison avec des matchs non terminés ne peut pas être archivée.',
      code: '22023',
    );
    expect(humanizeError(error), contains('Valide-les ou annule-les'));
  });

  test('les autres messages de correction restent inchangés', () {
    const error = PostgrestException(
      message: 'La fenêtre de correction du match est fermée.',
      code: '22023',
    );
    expect(
      humanizeError(error),
      'La fenêtre de correction du match est fermée.',
    );
  });

  test('saison terminée qu’on tente de rouvrir : proposer un autre nom', () {
    const error = PostgrestException(
      message:
          'Une saison avec des données de compétition ne peut pas être rouverte.',
      code: '22023',
    );
    expect(humanizeError(error), contains('Choisis un autre nom'));
  });
}
