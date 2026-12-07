import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/match_live/domain/match_live_event.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_event_summary.dart';

MatchLiveEvent _event(
  MatchLiveEventType type, {
  int minute = 3,
  String? scorer,
  bool ownGoal = false,
  String? playerIn,
  String? playerOut,
  int? own,
  int? adverse,
}) =>
    MatchLiveEvent(
      id: 'e1',
      type: type,
      minute: minute,
      half: 1,
      scorerName: scorer,
      isOpponentOwnGoal: ownGoal,
      playerInName: playerIn,
      playerOutName: playerOut,
      scoreOwnAfter: own,
      scoreAdverseAfter: adverse,
    );

void main() {
  test('but de l’équipe avec buteur et score', () {
    expect(
      liveEventSummary(
        _event(MatchLiveEventType.goalUs, scorer: 'Alpha', own: 1, adverse: 0),
      ),
      'But de Alpha à la 3ᵉ minute (score 1–0).',
    );
  });

  test('but sans buteur désigné, but adverse et contre son camp', () {
    expect(
      liveEventSummary(_event(MatchLiveEventType.goalUs)),
      'But de ton équipe (buteur à désigner) à la 3ᵉ minute.',
    );
    expect(
      liveEventSummary(_event(MatchLiveEventType.goalThem, own: 1, adverse: 2)),
      'But de l’adversaire à la 3ᵉ minute (score 1–2).',
    );
    expect(
      liveEventSummary(_event(MatchLiveEventType.goalUs, ownGoal: true)),
      'But contre son camp de l’adversaire à la 3ᵉ minute.',
    );
  });

  test('remplacement', () {
    expect(
      liveEventSummary(
        _event(
          MatchLiveEventType.substitution,
          minute: 1,
          playerIn: 'Bravo',
          playerOut: 'Charlie',
        ),
      ),
      'Bravo remplace Charlie à la 1ʳᵉ minute.',
    );
    expect(
      liveEventSummary(_event(MatchLiveEventType.substitution)),
      'Remplacement à la 3ᵉ minute.',
    );
  });
}
