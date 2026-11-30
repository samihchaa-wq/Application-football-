import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un deuxième match le même jour est refusé : le dire clairement.
void main() {
  test('deuxième match le même jour : message explicite', () {
    const error = PostgrestException(
      message: 'duplicate key value violates unique constraint '
          '"matches_match_date_uidx"',
      code: '23505',
    );
    expect(
      humanizeError(error),
      contains('Un match est déjà prévu ce jour-là'),
    );
  });

  test('autre doublon : message générique inchangé', () {
    const error = PostgrestException(
      message: 'duplicate key value violates unique constraint "autre"',
      code: '23505',
    );
    expect(humanizeError(error), 'Cet élément existe déjà.');
  });

  test('liste d’attente sans saison : message qui dit quoi faire', () {
    const error = PostgrestException(
      message: 'Season not found',
      code: 'P0002',
    );
    expect(humanizeError(error), contains('Aucune saison'));
  });
}
