import 'package:petit_filet/core/nuit/nuit.dart';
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
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/notifications/presentation/notification_seen_marker.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/compo_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/dessins_match_nuit.dart';

/// Ouvre la feuille de vote « Homme du match » par le bas. Réutilisable
/// depuis n'importe quelle carte (Accueil, fiche du match, lien de
/// notification).
Future<void> showMotmVoteSheet(BuildContext context, String matchId) {
  if (NouveauDesign.actif) {
    return nuitFeuilleLibre<void>(
      context,
      contenu: (_) => MotmVoteSheet(matchId: matchId),
    );
  }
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

  /// Nouveau design : le joueur touché. La même feuille demande alors si on
  /// vote pour lui, puis revient à la liste, là où on l'avait laissée.
  SportMotmCandidate? _choisi;
  double _hauteur = 0;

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
    await _envoie(candidate);
  }

  Future<void> _envoie(SportMotmCandidate candidate) async {
    if (_isSubmitting) return;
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
    if (NouveauDesign.actif) return _nuit(voteAsync, cancelled, entries);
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

  Widget _nuit(
    AsyncValue<SportMotmVote?> vote,
    bool cancelled,
    Map<String, MatchCompositionEntry> entries,
  ) =>
      NotificationSeenMarker(
        matchId: widget.matchId,
        kinds: const ['motm_open', 'motm_result_general', 'motm_result_winner'],
        child: _VoteNuit(
          vote: vote,
          annule: cancelled,
          joueurs: entries,
          choisi: _choisi,
          envoi: _isSubmitting,
          erreur: _error,
          surChoix: (c) {
            _hauteur = Scrollable.maybeOf(context)?.position.pixels ?? 0;
            setState(() {
              _choisi = c;
              _error = null;
            });
          },
          surRetour: _retour,
          surVote: () => _envoie(_choisi!),
          surReessaie: () =>
              ref.invalidate(sportMotmVoteProvider(widget.matchId)),
        ),
      );

  void _retour() {
    setState(() => _choisi = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final place = Scrollable.maybeOf(context)?.position;
      place?.jumpTo(_hauteur.clamp(0, place.maxScrollExtent));
    });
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
      final ranked = _classes(vote);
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
    String nameOf(SportMotmCandidate c) => _nomDe(c, entries);
    final choosable = _aChoisir(vote, entries);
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

String _nomDe(
  SportMotmCandidate c,
  Map<String, MatchCompositionEntry> entries,
) =>
    entries[c.participantId]?.displayName ?? c.displayName;

/// Ceux pour qui on peut voter, par ordre alphabétique.
List<SportMotmCandidate> _aChoisir(
  SportMotmVote vote,
  Map<String, MatchCompositionEntry> entries,
) =>
    vote.candidates.where((c) => c.canChoose).toList()
      ..sort(
        (a, b) => compareNames(_nomDe(a, entries), _nomDe(b, entries)),
      );

/// Ceux qui ont eu des voix, le plus de voix d'abord.
List<SportMotmCandidate> _classes(SportMotmVote vote) =>
    vote.candidates.where((c) => (c.votesCount ?? 0) > 0).toList()
      ..sort((a, b) => (b.votesCount ?? 0).compareTo(a.votesCount ?? 0));

/// Le contenu de la feuille dans le nouveau design.
class _VoteNuit extends StatelessWidget {
  const _VoteNuit({
    required this.vote,
    required this.annule,
    required this.joueurs,
    required this.choisi,
    required this.envoi,
    required this.erreur,
    required this.surChoix,
    required this.surRetour,
    required this.surVote,
    required this.surReessaie,
  });

  final AsyncValue<SportMotmVote?> vote;
  final bool annule;
  final Map<String, MatchCompositionEntry> joueurs;
  final SportMotmCandidate? choisi;
  final bool envoi;
  final String? erreur;
  final ValueChanged<SportMotmCandidate> surChoix;
  final VoidCallback surRetour;
  final VoidCallback surVote;
  final VoidCallback surReessaie;

  Widget _photo(SportMotmCandidate c, double taille) {
    final e = joueurs[c.participantId];
    return PlayerAvatar(
      photoUrl: e?.photoUrl,
      name: _nomDe(c, joueurs),
      lastName: e?.lastInitial,
      isGoalkeeper: c.isGoalkeeper,
      size: taille,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = choisi;
    if (c != null) return _question(c);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          namesRoute: true,
          child: Text('Homme du match', style: NuitTexte.grand),
        ),
        ..._contenu(context),
      ],
    );
  }

  Widget _question(SportMotmCandidate c) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _photo(c, 54),
              const SizedBox(width: 14),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Voter pour ${_nomDe(c, joueurs)}\u00A0?',
                    style: NuitTexte.grand,
                  ),
                ),
              ),
            ],
          ),
          _mot('Ton vote est définitif.'),
          if (erreur != null) NuitPrecision(erreur!, alerte: true),
          const SizedBox(height: 20),
          NuitDuo(
            NuitBouton.noir('Annuler', onTap: envoi ? null : surRetour),
            NuitBouton.rouge('Voter', occupe: envoi, onTap: surVote),
          ),
        ],
      );

  static Widget _mot(String texte) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 4),
        child: Text(texte, style: NuitTexte.texte.enGris),
      );

  List<Widget> _contenu(BuildContext context) {
    final fermer = NuitBouton.noir(
      'Fermer',
      onTap: () => Navigator.of(context).maybePop(),
    );
    List<Widget> avec(List<Widget> haut, [Widget? bas]) =>
        [...haut, const SizedBox(height: 20), bas ?? fermer];
    if (annule) return avec([_mot('Match annulé : pas de vote.')]);
    return vote.when(
      loading: () => const [NuitSeule.attend()],
      error: (_, __) => avec(
        [_mot('Vote indisponible pour le moment.')],
        NuitDuo(fermer, NuitBouton.rouge('Réessayer', onTap: surReessaie)),
      ),
      data: (v) => avec(_ouvert(v)),
    );
  }

  List<Widget> _ouvert(SportMotmVote? v) {
    if (v == null) {
      return [_mot('Le vote s’ouvre une fois le résultat validé.')];
    }
    if (v.state == SportMotmVoteState.cancelled) {
      return [_mot('Le vote a été annulé.')];
    }
    if (v.isClosed) {
      final l = _classes(v);
      if (l.isEmpty) return [_mot('Personne n’a voté.')];
      var rang = 0;
      return [
        const SizedBox(height: 14),
        NuitLignesFeuille([
          for (final (i, c) in l.indexed)
            _ligne(
              c,
              rang: i > 0 && l[i - 1].votesCount == c.votesCount
                  ? rang
                  : rang = i + 1,
              apres: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (c.isWinner) ...[
                    const DessinMatchNuit.couronne(),
                    const SizedBox(width: 12),
                  ],
                  Text('${c.votesCount}\u00A0voix', style: NuitTexte.texte),
                ],
              ),
            ),
        ]),
      ];
    }
    if (!v.isOpen) {
      return [_mot('Le vote s’ouvre après la validation du compte rendu.')];
    }
    final f = v.closesAt?.toClub();
    final ferme = f == null
        ? null
        : 'Le vote ferme ${nuitJourSemaine(f)} à ${nuitHeure(f)}.';
    if (v.hasVoted) {
      return [
        const SizedBox(height: 26),
        Row(
          children: [
            const Icon(NuitIcones.check, size: 24, color: NuitCouleurs.gagne),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Vote enregistré',
                style: NuitTexte.texte.enDemi.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
        if (ferme != null) Text(ferme, style: NuitTexte.texte.enGris),
        const SizedBox(height: 4),
      ];
    }
    if (!v.isEligibleVoter) {
      return [_mot('Seuls les présents votent. Toi, tu regardes.')];
    }
    final l = _aChoisir(v, joueurs);
    if (l.isEmpty) return [_mot('Personne à qui donner ta voix.')];
    return [
      if (ferme != null) ...[
        const SizedBox(height: 8),
        Text(ferme, style: NuitTexte.texte.enGris),
      ],
      const SizedBox(height: 14),
      NuitLignesFeuille([
        for (final c in l)
          _ligne(c, faits: _faits(c), onTap: () => surChoix(c)),
      ]),
    ];
  }

  Widget? _faits(SportMotmCandidate c) {
    if (c.goals <= 0 && c.assists <= 0) return null;
    Widget fait(Widget dessin, String texte) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            dessin,
            const SizedBox(width: 6),
            Flexible(child: Text(texte, style: NuitTexte.petit)),
          ],
        );
    return Builder(
      builder: (context) => Wrap(
        alignment:
            compoDessous(context) ? WrapAlignment.start : WrapAlignment.end,
        spacing: 12,
        runSpacing: 2,
        children: [
          if (c.goals > 0)
            fait(
              const DessinMatchNuit.balle(),
              AppFormats.counted(c.goals, 'but'),
            ),
          if (c.assists > 0)
            fait(
              const DessinMatchNuit.crampon(),
              AppFormats.counted(
                c.assists,
                'passe décisive',
                'passes décisives',
              ),
            ),
        ],
      ),
    );
  }

  Widget _ligne(
    SportMotmCandidate c, {
    int? rang,
    Widget? apres,
    Widget? faits,
    VoidCallback? onTap,
  }) =>
      MergeSemantics(
        child: Semantics(
          button: onTap != null,
          child: NuitAppui(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: EdgeInsets.fromLTRB(14, 6, onTap == null ? 14 : 9, 6),
                child: LayoutBuilder(
                  builder: (context, place) {
                    // Texte très agrandi : ce qu'il a fait passe sous son nom.
                    final dessous = faits != null && compoDessous(context);
                    final bout = dessous ? null : apres ?? faits;
                    return Row(
                      children: [
                        if (rang != null) ...[
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 18),
                            child: Text(
                              '$rang',
                              textAlign: TextAlign.right,
                              style: NuitTexte.texte.enGris.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        _photo(c, 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_nomDe(c, joueurs), style: NuitTexte.texte),
                              if (c.isGuest)
                                Text('Invité', style: NuitTexte.petit.enGris),
                              if (dessous) faits,
                            ],
                          ),
                        ),
                        if (bout != null) ...[
                          const SizedBox(width: 12),
                          ConstrainedBox(
                            constraints:
                                BoxConstraints(maxWidth: place.maxWidth * .52),
                            child: bout,
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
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
