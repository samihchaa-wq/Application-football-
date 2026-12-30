import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/presentation/badge_nuit.dart';

void main() {
  test('cinq badges par ligne au téléphone, plus quand la place le permet', () {
    expect(GrilleBadgesNuit.parLigne(280), 5);
    expect(GrilleBadgesNuit.parLigne(353), 5);
    expect(GrilleBadgesNuit.parLigne(496), 6);
    expect(GrilleBadgesNuit.parLigne(700), 8);
  });
}
