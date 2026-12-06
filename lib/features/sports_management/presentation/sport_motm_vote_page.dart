import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/match_contribution_icons.dart';
import 'package:petit_filet/core/widgets/match_fixture.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/presentation/match_details_page.dart'
    show CancelledMatchBanner;
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';

class SportMotmVotePage extends ConsumerStatefulWidget {
  const SportMotmVotePage({super.key, required this.matchId});

  final String matchId;

  @override
  ConsumerState<SportMotmVotePage> createState() => _SportMotmVotePageState();
}

class _SportMotmVotePageState extends ConsumerState<SportMotmVotePage> {
  String? _selectedCandidateId;
  bool _isSubmitting = false;
  String? _error;

  Future<void> _cast(SportMotmVote vote) async {
    final candidateId = _selectedCandidateId;
    if (candidateId == null) return;
    await _castCandidateId(vote, candidateId);
  }

  Future<void> _castCandidateId(SportMotmVote vote, String candidateId) async {
    if (_isSubmitting) return;
    final candidate = vote.candidates
        .where((item) => item.participantId == candidateId)
        .firstOrNull;
    if (candidate == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer ton vote\u00A0?'),
        content: Text(
          'Tu votes pour ${candidate.displayName}. Ce choix est secret et '
          'définitif : il ne pourra plus être modifié.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Voter'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await ref.read(sportMotmVoteRepositoryProvider).castVote(
            matchId: widget.matchId,
            candidateParticipantId: candidateId,
          );
      ref
        ..invalidate(sportMotmVoteProvider(widget.matchId))
        // L'ouverture du vote devient lue.
        ..invalidate(unreadNotificationCountProvider);
      if (mounted) {
        setState(() => _selectedCandidateId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vote enregistré définitivement.')),
        );
      }
    } catch (error) {
      // Le vote est définitif : une erreur réseau ne dit pas s'il a été
      // pris en compte. On relit l'état côté serveur avant d'afficher une
      // erreur (audit D05, MV1b).
      var recorded = false;
      try {
        ref.invalidate(sportMotmVoteProvider(widget.matchId));
        final fresh =
            await ref.read(sportMotmVoteProvider(widget.matchId).future);
        recorded = fresh?.hasVoted ?? false;
      } catch (_) {
        // Relecture impossible : on garde l'erreur d'origine.
      }
      if (mounted) {
        setState(() {
          _error = recorded ? null : humanizeError(error);
          if (recorded) _selectedCandidateId = null;
        });
        if (recorded) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Vote enregistré définitivement.')),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final voteAsync = ref.watch(sportMotmVoteProvider(widget.matchId));
    // Match annulé : pas de vote, juste l'information (APP-27).
    final cancelled = ref
            .watch(matchDetailsProvider(widget.matchId))
            .valueOrNull
            ?.isCancelled ??
        false;
    if (cancelled) {
      return Scaffold(
        appBar: PfAppBar(title: const Text('Homme du match')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: const [CancelledMatchBanner()],
        ),
      );
    }

    return NotificationSeenMarker(
      matchId: widget.matchId,
      kinds: const ['motm_open', 'motm_result_general', 'motm_result_winner'],
      child: Scaffold(
        appBar: PfAppBar(title: const Text('Homme du match')),
        body: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(sportMotmVoteProvider(widget.matchId));
            await ref.read(sportMotmVoteProvider(widget.matchId).future);
          },
          child: voteAsync.when(
            loading: () => ListView(
              children: const [
                SizedBox(height: 240),
                Center(child: PfProgressIndicator()),
              ],
            ),
            error: (error, _) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(humanizeError(error)),
                  ),
                ),
              ],
            ),
            data: (vote) {
              if (vote == null) {
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: const [
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'Le résultat et les présences doivent être validés '
                          'avant l’ouverture du vote.',
                        ),
                      ),
                    ),
                  ],
                );
              }
              return _buildVote(context, vote);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildVote(BuildContext context, SportMotmVote vote) {
    final choosable = vote.candidates.where((item) => item.canChoose).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        // L'en-tête reste après clôture : il porte le score et l'adversaire,
        // et gère déjà l'état « Résultats définitifs ». Le masquer laissait la
        // page de résultats sans aucun contexte de match.
        _VoteHeader(vote: vote),
        const SizedBox(height: 16),
        if (vote.isOpen) ...[
          if (vote.hasVoted)
            const _MessageCard(
              icon: Icons.lock_outlined,
              title: 'Vote enregistré',
              message:
                  'Ton choix est secret et irréversible. Les résultats seront '
                  'révélés uniquement après la clôture.',
            )
          else if (!vote.isEligibleVoter)
            const _MessageCard(
              icon: Icons.visibility_outlined,
              title: 'Consultation uniquement',
              message:
                  'Seuls les joueurs permanents réellement présents peuvent '
                  'voter. Les invités peuvent être élus, mais ne votent pas.',
            )
          else if (choosable.isEmpty)
            const _MessageCard(
              icon: Icons.block_outlined,
              title: 'Aucun vote possible',
              message: 'Aucun autre participant éligible ne peut être choisi.',
            )
          else ...[
            Text(
              'Choisis l’Homme du match',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            const Text(
              'Coche un joueur parmi les présents. '
              'Un seul choix, définitif et secret.',
            ),
            const SizedBox(height: 12),
            for (final candidate in choosable)
              Card(
                child: ListTile(
                  enabled: !_isSubmitting,
                  onTap: _isSubmitting
                      ? null
                      : () => setState(
                            () =>
                                _selectedCandidateId = candidate.participantId,
                          ),
                  leading: Icon(
                    _selectedCandidateId == candidate.participantId
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: _selectedCandidateId == candidate.participantId
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  title: Text(candidate.displayName),
                  subtitle: candidate.isGuest
                      ? const Text('Invité · candidat uniquement')
                      : null,
                  trailing: _CandidateExploit(candidate: candidate),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _selectedCandidateId == null || _isSubmitting
                  ? null
                  : () => _cast(vote),
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: PfProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.how_to_vote_outlined),
              label: const Text('Valider définitivement mon vote'),
            ),
          ],
        ] else if (vote.isClosed) ...[
          _Results(vote: vote),
        ] else if (vote.state == SportMotmVoteState.cancelled) ...[
          const _MessageCard(
            icon: Icons.cancel_outlined,
            title: 'Scrutin annulé',
            message:
                'Aucun Homme du match collectif n’est attribué pour le moment.',
          ),
        ] else ...[
          const _MessageCard(
            icon: Icons.schedule_outlined,
            title: 'Scrutin bientôt ouvert',
            message: 'Le vote s’ouvre après la validation du compte rendu.',
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }
}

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
              'Vote de l’Homme du match enregistré',
              'Résultats révélés après la clôture.',
            ),
          SportMotmVoteState.open => (
              Icons.how_to_vote_outlined,
              'Vote de l’Homme du match ouvert',
              vote.canVote
                  ? 'Ton vote est attendu avant la clôture.'
                  : 'Consulte le scrutin en cours.',
            ),
          SportMotmVoteState.closed => (
              Icons.emoji_events_outlined,
              vote.winners.length > 1
                  ? 'Hommes du match ex æquo'
                  : 'Homme du match',
              vote.winners.isEmpty
                  ? 'Aucun vote exprimé.'
                  : vote.winners
                      .map((winner) => winner.displayName)
                      .join(' · '),
            ),
          SportMotmVoteState.cancelled => (
              Icons.cancel_outlined,
              'Vote de l’Homme du match annulé',
              'Aucun résultat collectif.',
            ),
          _ => (
              Icons.schedule_outlined,
              'Vote de l’Homme du match en préparation',
              'Le scrutin sera disponible prochainement.',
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
              onTap: () => context.push('/matches/$matchId/vote'),
            ),
          ),
        );
      },
    );
  }
}

class _VoteHeader extends StatelessWidget {
  const _VoteHeader({required this.vote});

  final SportMotmVote vote;

  @override
  Widget build(BuildContext context) {
    final status = switch (vote.state) {
      SportMotmVoteState.open => 'Vote ouvert',
      SportMotmVoteState.closed => 'Résultats définitifs',
      SportMotmVoteState.cancelled => 'Scrutin annulé',
      _ => 'En préparation',
    };
    final date = switch (vote.state) {
      SportMotmVoteState.open when vote.closesAt != null =>
        'Clôture ${AppFormats.dateTime(vote.closesAt!.toClub())}',
      SportMotmVoteState.closed when vote.closedAt != null =>
        'Clôturé ${AppFormats.dateTime(vote.closedAt!.toClub())}',
      _ => null,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Text('👑', style: TextStyle(fontSize: 42)),
            const SizedBox(height: 8),
            MatchFixture(
              homeName: vote.isHome ? ClubIdentity.name : vote.opponentName,
              awayName: vote.isHome ? vote.opponentName : ClubIdentity.name,
              ownIsHome: vote.isHome,
              homeScore: vote.isHome ? vote.scoreOwn : vote.scoreAdverse,
              awayScore: vote.isHome ? vote.scoreAdverse : vote.scoreOwn,
              finished: vote.hasScore,
              nameStyle: Theme.of(context).textTheme.titleLarge,
            ),
            if (vote.state != SportMotmVoteState.closed) ...[
              const SizedBox(height: 8),
              Text(status),
              if (date != null) ...[
                const SizedBox(height: 4),
                Text(date, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.vote});

  final SportMotmVote vote;

  @override
  Widget build(BuildContext context) {
    final ranked =
        vote.candidates.where((c) => (c.votesCount ?? 0) > 0).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Résultats', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        // Un scrutin clos sans aucun vote laissait la page entièrement nue
        // sous le seul titre « Résultats ». On reprend ici le libellé déjà
        // utilisé par la carte de la fiche du match.
        if (ranked.isEmpty)
          const _MessageCard(
            icon: Icons.how_to_vote_outlined,
            title: 'Homme du match',
            message: 'Aucun vote exprimé.',
          ),
        for (final candidate in ranked)
          Card(
            child: ListTile(
              leading: candidate.isWinner
                  ? const Text('👑', style: TextStyle(fontSize: 22))
                  : null,
              title: Text(candidate.displayName),
              trailing: Text(
                '${candidate.votesCount ?? 0}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w400),
                  ),
                  const SizedBox(height: 4),
                  Text(message),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exploit du joueur affiché dans la liste de vote, avec les icônes de la
/// composition d'un match terminé : ballon et nombre de buts, puis crampon et
/// nombre de passes décisives. Rien quand le joueur n'a ni but ni passe.
class _CandidateExploit extends StatelessWidget {
  const _CandidateExploit({required this.candidate});

  final SportMotmCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final goals = candidate.goals;
    final assists = candidate.assists;
    if (goals <= 0 && assists <= 0) return const SizedBox.shrink();
    return Semantics(
      label: [
        if (goals > 0) AppFormats.counted(goals, 'but'),
        if (assists > 0)
          AppFormats.counted(assists, 'passe décisive', 'passes décisives'),
      ].join(', '),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (goals > 0)
              _ExploitCount(icon: const GoalIcon(size: 16), count: goals),
            if (goals > 0 && assists > 0) const SizedBox(width: 12),
            if (assists > 0)
              _ExploitCount(
                icon: const AssistBootIcon(size: 16),
                count: assists,
              ),
          ],
        ),
      ),
    );
  }
}

class _ExploitCount extends StatelessWidget {
  const _ExploitCount({required this.icon, required this.count});

  final Widget icon;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 4),
        Text(
          '$count',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w400,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
