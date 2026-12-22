import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/name_compare.dart';

void main() {
  test('les accents ne rejettent pas un nom en fin de liste', () {
    final names = ['Zoé', 'Émile', 'alex', 'Bruno', 'Éric']..sort(compareNames);
    expect(names, ['alex', 'Bruno', 'Émile', 'Éric', 'Zoé']);
  });

  test('chercher sans accent, sans œ ou avec une autre apostrophe', () {
    expect(nameContains('Étoile Sportive', 'etoile'), isTrue);
    expect(nameContains('Stade du Sacré-Cœur', 'sacre-coeur'), isTrue);
    expect(nameContains('L’Union Saint-Jean', "l'union"), isTrue);
    expect(nameContains('AS Muret', ''), isTrue);
    expect(nameContains('AS Muret', 'revel'), isFalse);
  });

  test('une seule clé pour toutes les écritures d’un même nom', () {
    // Mêmes exemples que supabase/tests/database/noms_sans_accents.test.sql.
    expect(
      [
        '  Théo   MARTIN ',
        'Jean-Philippe Roux',
        'L’Union Œuvre',
        'Re\u0301mi Noe\u0308l',
        'Łukasz Şahin',
        'Karim\u00A0Ben–Ali',
      ].map(nameKey),
      [
        'theo martin',
        'jean philippe roux',
        "l'union oeuvre",
        'remi noel',
        'lukasz sahin',
        'karim ben ali',
      ],
    );
    expect(nameKey('Théo Martin'), isNot(nameKey('Théo Martinez')));
  });
}
