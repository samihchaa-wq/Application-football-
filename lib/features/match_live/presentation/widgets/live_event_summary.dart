import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/match_live/domain/match_live_event.dart';

/// Le libellé d'un but dans la liste des faits. Sans le nom du club : long, il
/// prenait les deux lignes et le buteur n'était plus lisible.
String liveGoalLabel(MatchLiveEvent event) => event.type ==
        MatchLiveEventType.goalThem
    ? 'But adverse'
    : event.isOpponentOwnGoal
        ? 'But · CSC adverse'
        : event.scorerName == null
            ? 'But · Buteur à désigner'
            : 'But de ${event.scorerName}'
                '${event.assistName == null ? '' : ' · passe ${event.assistName}'}';

/// Phrase qui dit de quel fait de jeu il s'agit : « But de Alpha à la 3ᵉ
/// minute (score 1–0). » Sert à la confirmation avant de retirer un but ou un
/// remplacement, pour que le coach sache lequel il s'apprête à retirer.
String liveEventSummary(MatchLiveEvent event) {
  final when = 'à la ${AppFormats.ordinalFeminine(event.minute)} minute';
  switch (event.type) {
    case MatchLiveEventType.substitution:
      final incoming = event.playerInName;
      final outgoing = event.playerOutName;
      if (incoming != null && outgoing != null) {
        return '$incoming remplace $outgoing $when.';
      }
      return 'Remplacement $when.';
    case MatchLiveEventType.goalThem:
      return 'But de l’adversaire $when${_score(event)}.';
    case MatchLiveEventType.goalUs:
      final who = event.isOpponentOwnGoal
          ? 'But contre son camp de l’adversaire'
          : event.scorerName != null
              ? 'But de ${event.scorerName}'
              : 'But de ton équipe (buteur à désigner)';
      return '$who $when${_score(event)}.';
  }
}

String _score(MatchLiveEvent event) {
  final own = event.scoreOwnAfter;
  final adverse = event.scoreAdverseAfter;
  return own == null || adverse == null ? '' : ' (score $own–$adverse)';
}
