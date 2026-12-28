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
