import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';

void main() {
  test('sans choix gardé : l’avatar de base', () {
    expect(Avatar.fromJson(null), Avatar.base);
    expect(Avatar.base.versDessin(), {
      'peau': '#dba278',
      'cf': 0,
      'ch': '#3a2417',
      'ba': 0,
    });
  });

  test('un choix gardé est relu, un choix inconnu devient celui de base', () {
    expect(
      Avatar.fromJson(
        const {'peau': 7, 'coupe': 11, 'cheveux': 0, 'barbe': 4},
      ),
      const Avatar(peau: 7, coupe: 11, cheveux: 0, barbe: 4),
    );
    expect(
      Avatar.fromJson(
        const {'peau': 99, 'coupe': -1, 'cheveux': 3, 'barbe': null},
      ),
      const Avatar(cheveux: 3),
    );
  });
}
