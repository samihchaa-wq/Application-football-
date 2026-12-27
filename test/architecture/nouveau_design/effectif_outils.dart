// Qui joue, qui attend, qui est absent : les mêmes joueurs, vus par le
// responsable et par les autres, tels que le serveur les envoie.
import 'package:petit_filet/features/sports_management/data/internal_match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_match_finalization_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/availability_reminder_models.dart';
import 'package:petit_filet/features/sports_management/domain/internal_match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/player_position_history.dart';
import 'package:petit_filet/features/sports_management/domain/sport_match_finalization.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';

/// Les prénoms de chaque groupe. [relances] : déjà relancés, combien de fois.
class UnEffectif implements SportWaitlistRepository {
  UnEffectif({
    this.convoques = const [],
    this.attente = const [],
    this.absents = const [],
    this.sansReponse = const [],
    this.coach,
    this.gardien,
    this.limite = 14,
    this.relances = const {},
  });

  final List<String> convoques;
  final List<String> attente;
  final List<String> absents;
  final List<String> sansReponse;
  final String? coach;
  final String? gardien;
  final int limite;
  final Map<String, int> relances;

  /// La page d'un responsable le lit une fois ; le match peut avoir commencé.
  DateTime quand = DateTime.utc(2027);
  String autre = '';
  String type = 'championnat';

  List<Map<String, Object?>> get joueurs {
    Map<String, Object?> un(String n, String dispo, String statut, int? rang) =>
        {
          'participant_id': n,
          'season_player_id': 'sp-$n',
          'first_name': n,
          'last_name': '',
          'display_name': n,
          'status': dispo,
          'availability_status': dispo,
          'convocation_status': statut,
          'waitlist_position': rang,
          'is_coach': n == coach,
          'is_goalkeeper': n == gardien,
        };
    return [
      // Le serveur range les convoqués dans l'ordre inverse de l'attente.
      for (final (i, n) in convoques.indexed)
        un(n, 'available', 'convoked', convoques.length + attente.length - i),
      for (final (i, n) in attente.indexed)
        un(n, 'available', 'not_convoked', i + 1),
      for (final n in absents) un(n, 'absent', 'not_applicable', null),
      for (final n in sansReponse) un(n, 'no_response', 'not_applicable', null),
    ];
  }

  @override
  Future<List<AdminSportMatch>> fetchUpcomingMatches() async => [
        AdminSportMatch(
          id: 'm',
          opponentName: autre,
          kickoffAt: quand,
          matchType: type,
        ),
      ];

  @override
  Future<MatchConvocations> fetchMatchConvocations(String matchId) async =>
      MatchConvocations.fromRpc({
        'match_id': matchId,
        'opponent_name': autre,
        'kickoff_at': quand.toUtc().toIso8601String(),
        'season_id': 's',
        'squad_size_limit': limite,
        'convocation_state': 'published',
        'convocation_version': 1,
        'players': joueurs,
      });

  @override
  Future<AvailabilityReminderSummary> fetchReminderSummary(String id) async =>
      AvailabilityReminderSummary(
        matchId: id,
        availabilityState: 'open',
        noResponseCount: sansReponse.where((n) => n != coach).length,
        openSentCount: 1,
        j3SentCount: 0,
        j1SentCount: 0,
        canRemind: true,
        players: [
          for (final MapEntry(key: n, value: fois) in relances.entries)
            AvailabilityReminderPlayer(
              seasonPlayerId: 'sp-$n',
              manualReminderCount: fois,
            ),
        ],
      );

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Le compte rendu d'un match qui a commencé : rien n'est encore validé.
class UnRenduVide implements SportMatchFinalizationRepository {
  UnRenduVide(this.effectif);

  final UnEffectif effectif;

  @override
  Future<SportMatchFinalization> fetchAdminContext(String matchId) async =>
      SportMatchFinalization.fromRpc({
        'match_id': matchId,
        'opponent_name': effectif.autre,
        'kickoff_at': effectif.quand.toUtc().toIso8601String(),
        'participants': const <Object>[],
      });

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// La composition d'un match, et combien de fois chacun a commencé sur le banc.
class UneCompo implements MatchCompositionRepository {
  UneCompo([
    this.composition,
    this.banc =
        const FinishedBenchHistory(counts: {}, benchedLastTime: <String>{}),
  ]);

  final MatchComposition? composition;
  final FinishedBenchHistory banc;

  @override
  Future<MatchComposition?> fetchAdminComposition(String matchId) async =>
      composition;

  @override
  Future<MatchComposition?> fetchPublishedComposition(String matchId) async =>
      (composition?.isPublished ?? false) ? composition : null;

  @override
  Future<Set<String>> fetchGoalkeeperSeasonPlayerIds(List<String> _) async =>
      const {};

  @override
  Future<Map<String, String>> fetchCanonicalPlayerIds(List<String> _) async =>
      const {};

  @override
  Future<FinishedBenchHistory> fetchFinishedBenchHistory(String _) async =>
      banc;

  @override
  Future<List<PlayedPosition>> fetchPlayerPositionHistory(DateTime _) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// La composition d'un match entre nous.
class UneCompoEntreNous implements InternalMatchCompositionRepository {
  UneCompoEntreNous([this.composition]);

  final InternalMatchComposition? composition;

  @override
  Future<InternalMatchComposition?> fetch(String matchId) async => composition;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
