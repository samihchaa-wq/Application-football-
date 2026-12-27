// Les dates écrites en mots, comme dans les maquettes.
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

void main() {
  test('un match proche n’a pas besoin de son année', () {
    // Entre Noël et le jour de l'an, le prochain match est l'année suivante.
    expect(
      nuitJourDeMatch(DateTime(2027, 1, 10),
          maintenant: DateTime(2026, 12, 27)),
      '10 janvier',
    );
    // En janvier, le dernier était l'année d'avant.
    expect(
      nuitJourDeMatch(DateTime(2026, 12, 20), maintenant: DateTime(2027, 1, 4)),
      '20 décembre',
    );
    expect(
      nuitJourDeMatch(DateTime(2027, 3, 1), maintenant: DateTime(2027, 2, 20)),
      '1er mars',
    );
  });

  test('un match lointain garde son année', () {
    expect(
      nuitJourDeMatch(DateTime(2027, 9, 12),
          maintenant: DateTime(2026, 12, 27)),
      '12 septembre 2027',
    );
    expect(
      nuitJourDeMatch(DateTime(2024, 11, 3),
          maintenant: DateTime(2026, 12, 27)),
      '3 novembre 2024',
    );
  });
}
