import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';

Map<String, dynamic> _p(
  String id,
  String status,
  String convocation, {
  bool coach = false,
  bool guest = false,
}) =>
    {
      'participant_id': id,
      'status': status,
      'convocation_status': convocation,
      'is_coach': coach,
      'is_guest': guest,
    };

void main() {
  test(
      'présents = convoqués + liste d’attente sans coach ; convocables = effectif',
      () {
    final board = MatchAvailabilityBoard.fromRpc({
      'match_id': 'm',
      'kickoff_at': '2026-12-08T19:30:00Z',
      'availability_opens_at': '2026-12-01T19:30:00Z',
      'players': [
        _p('1', 'available', 'convoked'),
        _p('2', 'available', 'convoked', coach: true),
        _p('3', 'available', 'not_convoked'),
        _p('4', 'absent', 'not_applicable'),
        _p('5', 'no_response', 'not_applicable'),
      ],
    });
    expect(board.presentCount, 2);
    expect(board.squadSizeLimit, 14);
  });
}
