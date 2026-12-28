import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('le club lit la date de fin du code envoyée par la base', () {
    final club = Club.fromJson({
      'id': 'c1',
      'name': 'FC Tests',
      'short_name': 'FCT',
      'invite_code': 'ABCDEFGH',
      'invite_code_expires_at': '2026-12-30T10:00:00+00:00',
    });
    expect(club.inviteCodeExpiresAt, DateTime.utc(2026, 12, 30, 10));

    final neuf = Club.fromJson({
      'id': 'c2',
      'name': 'FC Neuf',
      'short_name': 'FCN',
      'invite_code': 'ABCDEFGH',
      'invite_code_expires_at': null,
    });
    expect(neuf.inviteCodeExpiresAt, isNull);
  });
}
