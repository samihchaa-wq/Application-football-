import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/motm_vote_sheet.dart';

/// Carte « Homme du match » : un tap ouvre la feuille de vote par le bas.
/// À la clôture, le résultat s'affiche dans la carte elle-même.
class MatchMotmVoteCard extends ConsumerWidget {
  const MatchMotmVoteCard({
    super.key,
    required this.matchId,
    this.bottomSpacing = 0,
  });

  final String matchId;
  final double bottomSpacing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncVote = ref.watch(sportMotmVoteProvider(matchId));
    return asyncVote.when(
      loading: () => const SizedBox(height: 96, child: PfLoader.inline()),
      error: (_, __) => Padding(
        padding: EdgeInsets.only(bottom: bottomSpacing),
        child: PfInlineErrorRetry(
          message: 'Vote de l’Homme du match momentanément indisponible.',
          onRetry: () => ref.invalidate(sportMotmVoteProvider(matchId)),
        ),
      ),
      data: (vote) {
        if (vote == null) return const SizedBox.shrink();
        // Ceux qui n'étaient pas au match ne voient rien pendant le scrutin :
        // uniquement le résultat une fois clos.
        if (vote.isOpen && !vote.isEligibleVoter) {
          return const SizedBox.shrink();
        }
        final (icon, title, subtitle) = switch (vote.state) {
          SportMotmVoteState.open when vote.hasVoted => (
              Icons.lock_outlined,
              'Vote enregistré',
              vote.closesAt == null
                  ? 'Résultat à la clôture.'
                  : 'Clôture ${AppFormats.dateTime(vote.closesAt!.toClub())}',
            ),
          SportMotmVoteState.open => (
              Icons.how_to_vote_outlined,
              'Vote pour l’Homme du match',
              vote.closesAt == null
                  ? 'À toi de jouer.'
                  : 'Clôture ${AppFormats.dateTime(vote.closesAt!.toClub())}',
            ),
          SportMotmVoteState.closed => (
              Icons.emoji_events_outlined,
              vote.winners.length > 1
                  ? 'Hommes du match ex æquo'
                  : 'Homme du match',
              vote.winners.isEmpty
                  ? 'Aucun vote exprimé.'
                  : vote.winners
                      .map(
                        (winner) => '${winner.displayName}'
                            ' · ${winner.votesCount ?? 0} voix',
                      )
                      .join('\n'),
            ),
          SportMotmVoteState.cancelled => (
              Icons.cancel_outlined,
              'Homme du match',
              'Vote annulé.',
            ),
          _ => (
              Icons.schedule_outlined,
              'Homme du match',
              'Le vote s’ouvre bientôt.',
            ),
        };
        return Padding(
          padding: EdgeInsets.only(bottom: bottomSpacing),
          child: Card(
            child: ListTile(
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showMotmVoteSheet(context, matchId),
            ),
          ),
        );
      },
    );
  }
}
