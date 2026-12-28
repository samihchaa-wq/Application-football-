import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('convocation player reads its profile photo', () {
    final player = ConvocationPlayer.fromJson({
      'participant_id': 'participant-1',
      'season_player_id': 'season-player-1',
      'first_name': 'Alban',
      'last_name': 'Test',
      'display_name': 'Alban',
      'photo_url': 'players/alban.webp',
      'availability_status': 'available',
      'convocation_status': 'convoked',
    });

    expect(player.photoUrl, 'players/alban.webp');
    expect(player.displayName, 'Alban');
  });
}
