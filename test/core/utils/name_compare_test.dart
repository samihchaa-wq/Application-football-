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
}
