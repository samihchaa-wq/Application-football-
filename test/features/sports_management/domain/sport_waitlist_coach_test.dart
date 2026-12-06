import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';

void main() {
  test('la liste d’attente lit les coachs à part, vides si absents', () {
    final withCoach = SportWaitlist.fromRpc({
      'season_id': 's',
      'season_name': '2026',
      'entries': const [],
      'coaches': [
        {
          'season_player_id': 'c1',
          'first_name': 'Karim',
          'last_name': 'X',
          'display_name': 'Coach K',
        },
      ],
    });
    expect(withCoach.coaches.single.name, 'Coach K');

    final without = SportWaitlist.fromRpc({
      'season_id': 's',
      'season_name': '2026',
      'entries': const [],
    });
    expect(without.coaches, isEmpty);
  });
}
