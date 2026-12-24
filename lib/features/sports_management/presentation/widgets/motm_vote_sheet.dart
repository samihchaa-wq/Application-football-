import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/widgets/match_contribution_icons.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

/// Ouvre la feuille de vote « Homme du match » par le bas. Réutilisable
/// depuis n'importe quelle carte (Accueil, fiche du match, lien de
/// notification).
Future<void> showMotmVoteSheet(BuildContext context, String matchId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => MotmVoteSheet(matchId: matchId),
  );
}

/// Contenu de la feuille. On touche un nom, une seule confirmation, puis
/// la feuille se ferme : le vote est unique et définitif.
class MotmVoteSheet extends ConsumerStatefulWidget {
  const MotmVoteSheet({super.key, required this.matchId});

  final String matchId;

  @override
  ConsumerState<MotmVoteSheet> createState() => _MotmVoteSheetState();
}

class _MotmVoteSheetState extends ConsumerState<MotmVoteSheet> {
  bool _isSubmitting = false;
  String? _error;

  Future<void> _cast(SportMotmCandidate candidate, String name) async {
    if (_isSubmitting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => PfDialogue(
        scrollable: true,
        title: Text('Voter pour $name\u00A0?'),
        content: const Text('Ton vote est définitif.'),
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

    // `ref` n'est plus utilisable si la feuille est fermée pendant l'envoi.
    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final sheetRoute = ModalRoute.of(context);
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    var recorded = false;
    try {
      await container.read(sportMotmVoteRepositoryProvider).castVote(
            matchId: widget.matchId,
            candidateParticipantId: candidate.participantId,
          );
      recorded = true;
    } catch (error) {
      // Le vote est définitif : une erreur réseau ne dit pas s'il a été pris
      // en compte. On relit l'état côté serveur avant d'afficher une erreur.
      try {
        container.invalidate(sportMotmVoteProvider(widget.matchId));
        final fresh = await container.read(
          sportMotmVoteProvider(widget.matchId).future,
        );
        recorded = fresh?.hasVoted ?? false;
      } catch (_) {
        // Relecture impossible : on garde l'erreur d'origine.
      }
      if (!recorded && mounted) setState(() => _error = humanizeError(error));
    }
    if (recorded) {
      HapticFeedback.mediumImpact();
      container
        ..invalidate(sportMotmVoteProvider(widget.matchId))
        // L'ouverture du vote devient lue.
        ..invalidate(unreadNotificationCountProvider);
      messenger.showSnackBar(const SnackBar(content: Text('Vote enregistré.')));
      // Ferme uniquement la feuille, et seulement si elle est encore là :
      // fermée entre-temps, un pop() fermerait la fiche du match dessous.
      if (navigator.mounted && sheetRoute != null && sheetRoute.isActive) {
        navigator.removeRoute(sheetRoute);
      }
    }
    if (mounted) setState(() => _isSubmitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final voteAsync = ref.watch(sportMotmVoteProvider(widget.matchId));
    final cancelled = ref
            .watch(matchDetailsProvider(widget.matchId))
            .valueOrNull
            ?.isCancelled ??
        false;
    final entries = {
      for (final entry in ref
              .watch(publishedMatchCompositionProvider(widget.matchId))
              .valueOrNull
              ?.entries ??
          const <MatchCompositionEntry>[])
        entry.participantId: entry,
    };
    final theme = Theme.of(context);

    Widget body;
    if (cancelled) {
      body = const _Note('Match annulé : pas de vote.');
    } else {
      body = voteAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: PfProgressIndicator()),
        ),
        error: (_, __) => PfInlineErrorRetry(
          message: 'Vote indisponible pour le moment.',
          onRetry: () => ref.invalidate(sportMotmVoteProvider(widget.matchId)),
        ),
        data: (vote) => _content(context, vote, entries),
      );
    }

    return NotificationSeenMarker(
      matchId: widget.matchId,
      kinds: const ['motm_open', 'motm_result_general', 'motm_result_winner'],
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Homme du match', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            body,
          ],
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    SportMotmVote? vote,
    Map<String, MatchCompositionEntry> entries,
  ) {
    if (vote == null) {
      return const _Note('Le vote s’ouvre une fois le résultat validé.');
    }
    if (vote.state == SportMotmVoteState.cancelled) {
      return const _Note('Scrutin annulé.');
    }
    if (vote.isClosed) {
      final ranked = vote.candidates
          .where((c) => (c.votesCount ?? 0) > 0)
          .toList()
        ..sort((a, b) => (b.votesCount ?? 0).compareTo(a.votesCount ?? 0));
      if (ranked.isEmpty) return const _Note('Aucun vote exprimé.');
      return Column(
        children: [
          for (final c in ranked)
            _CandidateRow(
              candidate: c,
              entry: entries[c.participantId],
              trailing: Text('${c.votesCount} voix'),
              leadingCrown: c.isWinner,
            ),
        ],
      );
    }
    if (!vote.isOpen) {
      return const _Note(
        'Le vote s’ouvre après la validation du compte rendu.',
      );
    }
    final closing = vote.closesAt == null
        ? ''
        : 'Clôture ${AppFormats.dateTime(vote.closesAt!.toClub())}';
    if (vote.hasVoted) {
      return _Note('Vote enregistré. $closing'.trim());
    }
    if (!vote.isEligibleVoter) {
      return const _Note('Seuls les présents votent. Toi, tu regardes.');
    }
    String nameOf(SportMotmCandidate c) =>
        entries[c.participantId]?.displayName ?? c.displayName;
    final choosable = vote.candidates.where((c) => c.canChoose).toList()
      ..sort((a, b) => compareNames(nameOf(a), nameOf(b)));
    if (choosable.isEmpty) return const _Note('Personne à qui donner ta voix.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (closing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(closing, style: Theme.of(context).textTheme.bodySmall),
          ),
        for (final c in choosable)
          _CandidateRow(
            candidate: c,
            entry: entries[c.participantId],
            enabled: !_isSubmitting,
            onTap: () => _cast(c, nameOf(c)),
            trailing: _Exploit(candidate: c),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(text, textAlign: TextAlign.center),
      );
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({
    required this.candidate,
    required this.entry,
    required this.trailing,
    this.onTap,
    this.enabled = true,
    this.leadingCrown = false,
  });

  final SportMotmCandidate candidate;
  final MatchCompositionEntry? entry;
  final Widget trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final bool leadingCrown;

  @override
  Widget build(BuildContext context) {
    final name = entry?.displayName ?? candidate.displayName;
    return ListTile(
      enabled: enabled,
      onTap: enabled ? onTap : null,
      minVerticalPadding: 8,
      contentPadding: EdgeInsets.zero,
      leading: PlayerAvatar(
        photoUrl: entry?.photoUrl,
        name: name,
        lastName: entry?.lastInitial,
        isGoalkeeper: candidate.isGoalkeeper,
        size: 48,
      ),
      title: Text(
        leadingCrown ? '👑 $name' : name,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: candidate.isGuest ? const Text('Invité') : null,
      trailing: trailing,
    );
  }
}

/// Buts et passes décisives du joueur sur ce match (rien s'il n'a ni l'un
/// ni l'autre).
class _Exploit extends StatelessWidget {
  const _Exploit({required this.candidate});

  final SportMotmCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final goals = candidate.goals;
    final assists = candidate.assists;
    if (goals <= 0 && assists <= 0) return const SizedBox.shrink();
    Widget count(Widget icon, int n) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 4),
            Text('$n', style: const TextStyle(fontSize: 13)),
          ],
        );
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
            if (goals > 0) count(const GoalIcon(size: 16), goals),
            if (goals > 0 && assists > 0) const SizedBox(width: 12),
            if (assists > 0) count(const AssistBootIcon(size: 16), assists),
          ],
        ),
      ),
    );
  }
}
