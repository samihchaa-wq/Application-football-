import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';

/// Résultat vu du club : « V », « N » ou « D ».
String _result(MatchModel m) => m.ownScore! > m.opponentScore!
    ? 'V'
    : m.ownScore! == m.opponentScore!
        ? 'N'
        : 'D';

/// Un match d'avant l'appli, comme les autres.
MatchModel matchFromHistory(HistoricalMatchResult match) => MatchModel(
      id: match.id,
      seasonId: '',
      opponentId: '',
      kickoffAt: match.date,
      isHome: match.isHome,
      plannedDurationMinutes: 90,
      status: 'archive',
      ownScore: match.ownScore,
      opponentScore: match.opponentScore,
      opponentName: match.opponentName,
      matchType: match.matchType ?? '',
      address: match.address,
    );

/// Séries en cours de l'équipe, d'après ses matchs joués (hors matchs entre
/// nous), du plus récent au plus ancien.
({int wins, int unbeaten}) teamStreaks(List<MatchModel> matches) {
  final played = [
    for (final m in matches)
      if (!m.isCancelled &&
          !m.isInternal &&
          m.ownScore != null &&
          m.opponentScore != null)
        m,
  ]..sort((a, b) => b.kickoffAt.compareTo(a.kickoffAt));
  var wins = 0;
  var unbeaten = 0;
  for (final m in played) {
    if (_result(m) != 'V') break;
    wins++;
  }
  for (final m in played) {
    if (_result(m) == 'D') break;
    unbeaten++;
  }
  return (wins: wins, unbeaten: unbeaten);
}
