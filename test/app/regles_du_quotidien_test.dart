import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/match_live/domain/match_live_add_player_options.dart';
import 'package:petit_filet/features/match_live/domain/match_live_event.dart';
import 'package:petit_filet/features/match_live/domain/time_on_field.dart';
import 'package:petit_filet/features/matches/domain/championship_round.dart';
import 'package:petit_filet/features/matches/domain/club_start_progress.dart';
import 'package:petit_filet/features/matches/domain/convocation_launch.dart';
import 'package:petit_filet/features/matches/domain/history_import_batch.dart';
import 'package:petit_filet/features/matches/domain/history_match_draft.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/platform/domain/platform_billing.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';
import 'package:petit_filet/features/predictions/domain/prediction_scoring.dart';
import 'package:petit_filet/features/sports_management/domain/internal_match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/domain/match_report_score_sync.dart';
import 'package:petit_filet/features/sports_management/domain/sport_match_finalization.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';

/// Des règles de tous les jours qu'aucun test ne surveillait : abîmées exprès,
/// toute la suite restait verte.
void main() {
  MatchCompositionEntry joueur(String id, MatchCompositionZone zone) =>
      MatchCompositionEntry(
        participantId: id,
        seasonPlayerId: id,
        displayName: id,
        isGoalkeeper: false,
        zone: zone,
        sortOrder: 0,
        availabilityStatus: 'available',
        convocationStatus: 'convoked',
        selectionStatus: 'starter',
      );

  test('un compte : actif, gardien et nom viennent bien du serveur', () {
    AuthProfile lu(Map<String, dynamic> json) => AuthProfile.fromJson(json);
    expect(lu({'status': 'active'}).isActive, isTrue);
    expect(lu({'status': 'suspended'}).isActive, isFalse);
    expect(lu({'is_goalkeeper': true}).isGoalkeeper, isTrue);
    expect(lu({'is_goalkeeper': false}).isGoalkeeper, isFalse);
    expect(lu({}).displayName, 'Utilisateur');
    expect(lu({'last_name': 'martin'}).displayName, 'Martin');
  });

  test('un match lit son Live, donné en liste ou seul', () {
    const live = {'state': 'first_half', 'exported': true};
    for (final forme in <Object>[
      live,
      [live]
    ]) {
      final match = MatchModel.fromJson({'match_live_sessions': forme});
      expect(match.liveState, 'first_half', reason: '$forme');
      expect(match.liveExported, isTrue, reason: '$forme');
    }
    expect(
      MatchModel.fromJson(const {'match_live_sessions': <Object>[]}).liveState,
      isNull,
    );
  });

  test('un pronostic : points du nul, et zéro si rien n’a été saisi', () {
    MatchPredictionItem prono({required bool saisi, int? reel}) =>
        MatchPredictionItem(
          matchId: 'm',
          opponentName: 'Rivale',
          kickoffAt: DateTime.utc(2026, 12, 20),
          status: 'termine',
          scoreOwn: 1,
          scoreOpponent: 1,
          isFilled: saisi,
          oddsWin: 2,
          oddsDraw: 3,
          oddsLoss: 5,
          actualScoreOwn: reel,
          actualScoreOpponent: reel,
        );
    final attendu = PredictionScoring.points(
      predictedHome: 1,
      predictedAway: 1,
      actualHome: 2,
      actualAway: 2,
      baseOdds: 3,
    );
    expect(prono(saisi: true, reel: 2).earnedPoints, attendu);
    expect(attendu, greaterThan(0));
    expect(prono(saisi: false, reel: 2).earnedPoints, 0);
    expect(prono(saisi: true).earnedPoints, isNull);
    expect(prono(saisi: false).earnedPoints, isNull);
  });

  test('ouverture choisie : une heure plus tard, une minute de tolérance', () {
    final coupDEnvoi = ClubTime.wallClock(2026, 12, 20, 15);
    final midi = ClubTime.wallClock(2026, 12, 20, 12);
    expect(
      suggestedCustomConvocationLaunchAt(kickoffAt: coupDEnvoi, now: midi),
      midi.add(const Duration(hours: 1)),
    );
    String? avis(Duration retard) => validateConvocationLaunch(
          mode: ConvocationLaunchMode.custom,
          kickoffAt: coupDEnvoi,
          customAt: midi.subtract(retard),
          now: midi,
        );
    expect(avis(const Duration(seconds: 50)), isNull);
    expect(avis(const Duration(seconds: 90)), contains('déjà passée'));
  });

  test('journée : 60 au plus', () {
    expect(maxChampionshipRound, 60);
    expect(suggestedChampionshipRound([null, 59]), 60);
    expect(suggestedChampionshipRound([60]), 60);
  });

  test('premiers pas : un club d’une seule personne n’a pas de joueurs', () {
    bool faits(int comptes) => ClubStartProgress(
          hasLogo: true,
          hasOpenSeason: true,
          hasMatches: true,
          activeMembers: comptes,
        ).playersDone;
    expect([faits(1), faits(2)], [false, true]);
  });

  test('reprise d’historique : le bon match est nommé, un but au moins', () {
    String? refus(List<Map<String, Object?>> matchs) {
      try {
        HistoryImportBatch.parse(
          jsonEncode({
            'format': 'petit-filet-historique',
            'version': 1,
            'matches': matchs,
          }),
          DateTime(2026, 12, 23),
        );
        return null;
      } on FormatException catch (error) {
        return error.message;
      }
    }

    Map<String, Object?> match(String jour, [Object? buts]) => {
          'date': jour,
          'opponent': 'Rivale',
          'score_for': 3,
          'score_against': 0,
          if (buts != null)
            'scorers': [
              {'name': 'Paul', 'goals': buts}
            ],
        };
    expect(refus([match('2025-10-05', 1)]), isNull);
    expect(refus([match('2025-10-05'), match('2025-10-12', 0)]),
        'Match 2 : nombre de buts invalide.');
    expect(HistoryPlayer.fromJson(const {'in_current_roster': true}),
        isA<HistoryPlayer>().having((p) => p.inCurrentRoster, '', isTrue));
    expect(HistoryPlayer.fromJson(const {}).inCurrentRoster, isFalse);
  });

  test('score relevé : autant de buts à compléter, de chaque côté', () {
    final plan = planScoreChange(
      goalActions: const [],
      scoreOwn: 2,
      scoreAdverse: 3,
    );
    var cle = 0;
    final buts = addMissingGoals(
      goalActions: const [],
      plan: plan,
      nextLocalKey: () => cle++,
    );
    expect(countGoals(buts, MatchGoalTeamSide.own), 2);
    expect(countGoals(buts, MatchGoalTeamSide.opponent), 3);
    expect(
      [for (final but in buts) but.hasUnknownScorer],
      [true, true, false, false, false],
    );
  });

  test('composition : le banc et le nombre de joueurs retenus', () {
    final compo = MatchComposition(
      matchId: 'm',
      formationCode: null,
      status: 'draft',
      version: 0,
      hasUnpublishedChanges: false,
      squadSizeExceptionApproved: false,
      entries: [
        joueur('A', MatchCompositionZone.field),
        joueur('B', MatchCompositionZone.field),
        joueur('C', MatchCompositionZone.bench),
        joueur('D', MatchCompositionZone.available),
      ],
    );
    expect(compo.selectedCount, 3);
    InternalCompositionEntry entre(String zone, int? equipe) =>
        InternalCompositionEntry(
          participantId: zone,
          displayName: zone,
          isGuest: false,
          isGoalkeeper: false,
          teamNo: equipe,
          zone: zone,
        );
    expect(entre('bench', 1).isBench, isTrue);
    expect(entre('field', 1).isBench, isFalse);
    expect(entre('bench', null).isBench, isFalse);
  });

  test('temps de jeu : la 2e période passe après la 1re', () {
    MatchLiveEvent entree(int minute, int periode) => MatchLiveEvent(
          id: '$periode-$minute',
          type: MatchLiveEventType.substitution,
          minute: minute,
          half: periode,
          playerInParticipantId: 'A',
          playerOutParticipantId: 'X',
        );
    // Temps additionnel de la 1re période : 47e, puis retour à la 46e de la 2e.
    expect(
      minutesOnField(
        field: [joueur('A', MatchCompositionZone.field)],
        events: [entree(46, 2), entree(47, 1)],
        elapsed: const Duration(minutes: 60),
      ),
      {'A': 15},
    );
  });

  test('un invité du Live reste un invité', () {
    bool invite(Map<String, dynamic> json) =>
        MatchLiveAddPlayerOption.fromJson(json).isGuest;
    expect(invite({'guest_player_id': 'g'}), isTrue);
    expect(invite({'is_guest': true}), isTrue);
    expect(invite({'season_player_id': 's'}), isFalse);
  });

  test('vote et feuille de match : cases lues telles quelles', () {
    final candidat = SportMotmCandidate.fromJson(
      const {'participant_id': 'a', 'is_self': true, 'is_goalkeeper': true},
    );
    expect([candidat.isSelf, candidat.isGoalkeeper], [true, true]);
    final autre = SportMotmCandidate.fromJson(const {'participant_id': 'b'});
    expect([autre.isSelf, autre.isGoalkeeper], [false, false]);
    bool score(Map<String, dynamic> json) =>
        SportMotmVote.fromJson({'candidates': <Object>[], ...json}).hasScore;
    expect(score({'score_as_grinta': 2, 'score_adverse': 0}), isTrue);
    expect(score({'score_as_grinta': 2}), isFalse);
    expect(score({'score_adverse': 0}), isFalse);
    SportFinalParticipant present(Object? clean) =>
        SportFinalParticipant.fromJson(
          {'participant_id': 'a', 'photo_url': 'p.jpg', 'clean_sheet': clean},
        );
    expect([present(true).cleanSheet, present(null).cleanSheet], [true, false]);
    expect(present(true).photoUrl, 'p.jpg');
  });

  test('coordonnées d’un club : vides seulement si tout est vide', () {
    PlatformClubContact lu(Map<String, dynamic> json) =>
        PlatformClubContact.fromJson(json);
    expect(lu({}).isEmpty, isTrue);
    for (final champ in [
      'name',
      'email',
      'phone',
      'postal_address',
      'website',
      'registration_number',
    ]) {
      expect(lu({champ: 'x'}).isEmpty, isFalse, reason: champ);
    }
  });
}
