import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/name_compare.dart';

void main() {
  test('les accents ne rejettent pas un nom en fin de liste', () {
    final names = ['Zoé', 'Émile', 'alex', 'Bruno', 'Éric']..sort(compareNames);
    expect(names, ['alex', 'Bruno', 'Émile', 'Éric', 'Zoé']);
  });
}
