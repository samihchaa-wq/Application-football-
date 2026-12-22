import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/home/presentation/home_last_notification.dart';

void main() {

  test('« Hier » reste « Hier » au passage à l\'heure d\'été', () {
    final now = ClubTime.wallClock(2027, 3, 29, 10);
    final at = ClubTime.wallClock(2027, 3, 28, 21);
    expect(HomeLastNotification.when(at, now), startsWith('Hier'));
  });
}
