import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/features/matches/domain/calendar_ligne.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Un match passé dans le calendrier.
class MatchHistoryCard extends StatelessWidget {
  const MatchHistoryCard({
    required this.match,
    this.boutons = const [],
    super.key,
  });

  final MatchModel match;

  /// Le crayon de l'admin.
  final List<Widget> boutons;

  @override
  Widget build(BuildContext context) => carte(context);

  /// Le calendrier en lit aussi la hauteur, sans l'afficher.
  CalendarCarteNuit carte(BuildContext context) {
    final own = match.ownScore;
    final adverse = match.opponentScore;
    final opponentName = match.opponentName ?? 'Adversaire';
    return CalendarCarteNuit(
      ligne: CalendarLigne(
        when: match.kickoffAt,
        title: match.isInternal ? 'Match entre nous' : opponentName,
        homeName: match.isInternal
            ? null
            : (match.isHome ? ClubIdentity.name : opponentName),
        awayName: match.isInternal
            ? null
            : (match.isHome ? opponentName : ClubIdentity.name),
        address: match.address,
        strikeTitle: match.isCancelled,
        // Une fois terminé, un « Match entre nous » devient une archive
        // purement informative, et un match annulé n'a plus rien à ouvrir.
        onTap: match.isCancelled || (match.isInternal && match.isFinished)
            ? null
            : () => context.push('/matches/${match.id}'),
      ),
      genre: CalendarGenreNuit.duMatch(
        match.matchType,
        annule: match.isCancelled,
      ),
      type: match.isInternal ? '' : match.calendarTypeLabel,
      nousAGauche: match.isInternal || match.isHome,
      score: match.isCancelled ||
              !match.isFinished ||
              own == null ||
              adverse == null
          ? null
          : (own, adverse),
      boutons: boutons,
    );
  }
}
