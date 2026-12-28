part of 'match_live_running_page.dart';

class _Message extends StatelessWidget {
  const _Message({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MessageLiveNuit(message, gris: true);
  }
}

/// Vue spectateur du direct : pour tous ceux qui ne pilotent pas.
///
/// Chrono et score sur une ligne, composition en direct avec les ballons
/// (buts) et chaussures (passes décisives) comme sur la fiche d'après-match,
/// puis le journal, sans les repères réservés au pilote.
class MatchLiveSpectatorView extends ConsumerStatefulWidget {
  const MatchLiveSpectatorView({super.key, required this.bundle, this.header});

  final MatchLiveStateBundle bundle;

  /// Bandeau au-dessus du direct (pour un coach : piloter / prendre la main).
  final Widget? header;

  @override
  ConsumerState<MatchLiveSpectatorView> createState() =>
      _MatchLiveSpectatorViewState();
}

class _MatchLiveSpectatorViewState
    extends ConsumerState<MatchLiveSpectatorView> {
  bool _journalExpanded = true;

  @override
  Widget build(BuildContext context) {
    final bundle = widget.bundle;
    final session = bundle.session;
    final fixture =
        ref.watch(upcomingMatchFixtureProvider(session.matchId)).valueOrNull;
    final opponentName = fixture?.opponentName ?? 'Adversaire';
    final ownIsHome = fixture?.ownIsHome ?? true;
    final lineup = bundle.lineup;

    // Buts et passes décisives de chaque joueur, pour les ballons et les
    // chaussures sur la composition.
    final goals = <String, int>{};
    final assists = <String, int>{};
    for (final event in bundle.events) {
      if (event.type != MatchLiveEventType.goalUs) continue;
      final scorer = event.scorerParticipantId;
      final assist = event.assistParticipantId;
      if (scorer != null) goals[scorer] = (goals[scorer] ?? 0) + 1;
      if (assist != null) assists[assist] = (assists[assist] ?? 0) + 1;
    }
    List<MatchCompositionEntry> withStats(MatchCompositionZone zone) => [
          for (final entry in lineup?.entriesFor(zone) ?? const [])
            entry.copyWith(
              goals: goals[entry.participantId] ?? 0,
              assists: assists[entry.participantId] ?? 0,
            ),
        ];

    final faits = [
      for (final event in bundle.events.reversed)
        if (event.type != MatchLiveEventType.substitution) event,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.header != null) widget.header!,
        ScoreLiveNuit(
          session: session,
          adversaire: opponentName,
          chezNous: ownIsHome,
        ),
        if (lineup != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NuitMesures.espace),
            child: MatchCompositionKitScope(
              matchId: session.matchId,
              child: CompoTermineeNuit(
                onze: withStats(MatchCompositionZone.field),
                banc: withStats(MatchCompositionZone.bench),
              ),
            ),
          ),
        NuitBullePliable(
          titre: 'Faits du match',
          droite: '${faits.length}',
          teinte: NuitTeinte.marine,
          ouverte: _journalExpanded,
          surOuverture: (value) => _journalExpanded = value,
          child: faits.isEmpty
              ? Padding(
                  padding: NuitBulle.dans,
                  child: Text(
                    'Aucun but pour le moment.',
                    style: NuitTexte.texte.enGris,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, but) in faits.indexed)
                      i == 0
                          ? ButLiveNuit(but)
                          : SousUnTraitNuit(child: ButLiveNuit(but)),
                  ],
                ),
        ),
      ],
    );
  }
}
