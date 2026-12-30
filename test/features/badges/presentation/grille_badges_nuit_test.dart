import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/presentation/badge_nuit.dart';

void main() {
  test('quatre badges par ligne au téléphone, plus quand la place le permet',
      () {
    expect(GrilleBadgesNuit.parLigne(280), 4);
    expect(GrilleBadgesNuit.parLigne(353), 4);
    expect(GrilleBadgesNuit.parLigne(412), 5);
    expect(GrilleBadgesNuit.parLigne(700), 8);
  });
}
