import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/widgets/admin_match_options_button.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _finished({required DateTime kickoffAt}) => MatchModel(
      id: 'match-id',
      seasonId: 'season-id',
      opponentId: 'opponent-id',
      kickoffAt: kickoffAt,
      isHome: true,
      plannedDurationMinutes: 90,
      status: 'termine',
      ownScore: 6,
      opponentScore: 0,
      opponentName: 'FC Booster',
      matchType: 'amical',
    );

void main() {
  test('un match à venir ou tout juste joué garde ses options admin', () {
    expect(
      AdminMatchOptionsButton.hasOptions(
        _finished(kickoffAt: DateTime.now().add(const Duration(days: 5))),
      ),
      isTrue,
    );
    expect(
      AdminMatchOptionsButton.hasOptions(
        _finished(
          kickoffAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
      ),
      isTrue,
    );
  });
}
