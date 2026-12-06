import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';

const matchDeletionWindow = Duration(hours: 24);

DateTime matchDeletionDeadline(MatchModel match) {
  return match.kickoffAt.add(matchDeletionWindow);
}

bool canDeleteMatch(MatchModel match, {DateTime? now}) {
  final deadline = matchDeletionDeadline(match);
  return (now ?? ServerClock.now()).toUtc().isBefore(deadline.toUtc());
}
