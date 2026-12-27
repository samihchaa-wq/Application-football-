part of 'match_live_running_page.dart';

/// Bandeau du direct sur une seule ligne : chrono, commandes du match (en
/// icônes) et tableau d'affichage.
class _LiveHeaderBar extends ConsumerWidget {
  const _LiveHeaderBar({
    required this.bundle,
    required this.canEdit,
    required this.onPause,
    required this.onResume,
    required this.onResumeSecondHalf,
    required this.onHalftime,
    required this.onRestart,
    required this.onEndMatch,
    this.onlyClockAction = false,
    this.showClockAction = true,
    this.bottom,
  });

  final MatchLiveStateBundle bundle;
  final bool canEdit;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onResumeSecondHalf;
  final VoidCallback onHalftime;
  final VoidCallback onRestart;
  final VoidCallback onEndMatch;

  /// Mode match : seul le bouton pause / reprendre reste dans la ligne, les
  /// autres commandes passent sur la seconde ligne ([bottom]).
  final bool onlyClockAction;

  /// Mode match : pause / reprendre passe sur la seconde ligne.
  final bool showClockAction;

  /// Seconde ligne du bandeau (commandes occasionnelles du mode match).
  final Widget? bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = bundle.session;
    final matchId = session.matchId;
    final controller = ref.read(matchLiveStateProvider(matchId).notifier);
    final fixture =
        ref.watch(upcomingMatchFixtureProvider(matchId)).valueOrNull;
    final opponentName = fixture?.opponentName ?? 'Adversaire';
    final ownIsHome = fixture?.ownIsHome ?? true;

    _LiveScore team(bool own, {bool wide = false}) => _LiveScore(
          wide: wide,
          shortName: own ? ClubIdentity.shortName : _shortName(opponentName),
          fullName: own ? ClubIdentity.name : opponentName,
          score: own ? session.scoreOwn : session.scoreAdverse,
          canEdit: canEdit,
          onIncrement: () {
            HapticFeedback.heavyImpact();
            controller.adjustScore(team: own ? 'us' : 'them', delta: 1);
          },
          onDecrement: () =>
              controller.adjustScore(team: own ? 'us' : 'them', delta: -1),
        );

    final firstAction = switch (session.state) {
      MatchLiveState.running => (
          tooltip: 'Pause',
          icon: Icons.pause_outlined,
          callback: ClubRules.enabled(ClubFeature.livePause)
              ? onPause as VoidCallback?
              : null,
          filled: false,
        ),
      MatchLiveState.paused => (
          tooltip: 'Reprendre',
          icon: Icons.play_arrow_outlined,
          callback: onResume as VoidCallback?,
          filled: false,
        ),
      MatchLiveState.halftime => (
          tooltip: 'Reprendre la 2ᵉ mi-temps',
          icon: Icons.play_arrow_outlined,
          callback: onResumeSecondHalf as VoidCallback?,
          filled: true,
        ),
      _ => (
          tooltip: 'Pause',
          icon: Icons.pause_outlined,
          callback: null,
          filled: false,
        ),
    };
    final canGoHalftime =
        session.half == 1 && session.state != MatchLiveState.halftime;

    Widget action({
      required String tooltip,
      required IconData icon,
      required VoidCallback? onPressed,
      bool filled = false,
      bool danger = false,
    }) {
      final scheme = Theme.of(context).colorScheme;
      const size = BoxConstraints.tightFor(width: 36, height: 36);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1.5),
        child: filled
            ? IconButton.filled(
                tooltip: tooltip,
                onPressed: onPressed,
                constraints: size,
                padding: EdgeInsets.zero,
                iconSize: 20,
                icon: Icon(icon),
              )
            : IconButton.outlined(
                tooltip: tooltip,
                onPressed: onPressed,
                constraints: size,
                padding: EdgeInsets.zero,
                iconSize: 20,
                color: danger ? scheme.error : null,
                icon: Icon(icon),
              ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        // Sur un écran étroit, la ligne se réduit d'un bloc plutôt que de
        // passer sur deux lignes.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!showClockAction)
              // Mode match : la ligne ne porte plus que le chrono et le
              // score, étalés sur toute la largeur et agrandis.
              // La hauteur suit les noms d'équipe, qui peuvent passer sur
              // plusieurs lignes ; le score reste aligné en bas.
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Chrono : un cinquième de la ligne.
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        alignment: Alignment.centerLeft,
                        child: MatchLiveClock(session: session, compact: true),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Score : les quatre cinquièmes restants.
                  Expanded(
                    flex: 4,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: team(ownIsHome, wide: true)),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: _scoreDash(context),
                        ),
                        Expanded(child: team(!ownIsHome, wide: true)),
                      ],
                    ),
                  ),
                ],
              )
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 72,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MatchLiveClock(session: session, compact: true),
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (canEdit) ...[
                      if (showClockAction)
                        action(
                          tooltip: firstAction.tooltip,
                          icon: firstAction.icon,
                          onPressed: firstAction.callback,
                          filled: firstAction.filled,
                        ),
                      if (!onlyClockAction) ...[
                        action(
                          tooltip: 'Mi-temps',
                          icon: Icons.sports_outlined,
                          onPressed: canGoHalftime ? onHalftime : null,
                        ),
                        action(
                          tooltip: 'Recommencer',
                          icon: Icons.restart_alt_outlined,
                          onPressed: ClubRules.enabled(ClubFeature.liveRestart)
                              ? onRestart
                              : null,
                        ),
                        action(
                          tooltip: 'Fin du match',
                          icon: Icons.flag_outlined,
                          onPressed: onEndMatch,
                          danger: true,
                        ),
                      ],
                      const SizedBox(width: 8),
                    ],
                    team(ownIsHome),
                    _scoreDash(context),
                    team(!ownIsHome),
                  ],
                ),
              ),
            if (bottom != null) ...[const Divider(height: 12), bottom!],
          ],
        ),
      ),
    );
  }
}

/// Commande de la seconde ligne du mode match : icône et petit libellé.
class _MatchModeAction extends StatelessWidget {
  const _MatchModeAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
    this.danger = false,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final String? tooltip;
  final VoidCallback? onPressed;
  final bool danger;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final color = !enabled
        ? scheme.onSurface.withValues(alpha: .38)
        : danger
            ? scheme.error
            : scheme.onSurface;
    return Expanded(
      child: Tooltip(
        message: tooltip ?? label,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Badge.count(
                  count: badgeCount,
                  isLabelVisible: badgeCount > 0,
                  child: Icon(icon, size: 22, color: color),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Barre du bas du mode match : un but de l'équipe attend son buteur.
class _GoalToAttributeBar extends StatelessWidget {
  const _GoalToAttributeBar({required this.event, required this.onChoose});

  final MatchLiveEvent event;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Icons.sports_soccer_outlined),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'But à la ${AppFormats.ordinalFeminine(event.minute)} '
                'minute · buteur à désigner',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: onChoose, child: const Text('Choisir')),
          ],
        ),
      ),
    );
  }
}

/// Petit bouton du pied de la colonne du banc : icône et libellé.
class _BenchAction extends StatelessWidget {
  const _BenchAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = onPressed == null
        ? scheme.onSurface.withValues(alpha: .38)
        : scheme.onSurface;
    return Tooltip(
      message: tooltip ?? label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tiret du tableau d'affichage, aligné sur les scores (sous les sigles).
Widget _scoreDash(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(' ', style: Theme.of(context).textTheme.labelSmall),
          Text('–', style: Theme.of(context).textTheme.headlineSmall),
        ],
      ),
    );

/// Trois premières lettres du nom, en capitales (« TOU » pour Toulouse).
String _shortName(String name) {
  final letters = name.replaceAll(RegExp(r'[^A-Za-zÀ-ÿ]'), '');
  if (letters.isEmpty) return 'ADV';
  return letters
      .substring(0, letters.length < 3 ? letters.length : 3)
      .toUpperCase();
}

/// Score d'une équipe dans le bandeau : sigle, puis « − », score et « + ».
class _LiveScore extends StatelessWidget {
  const _LiveScore({
    required this.shortName,
    required this.fullName,
    required this.score,
    required this.canEdit,
    required this.onIncrement,
    required this.onDecrement,
    this.wide = false,
  });

  /// Mode match : « − », score et « + » répartis sur toute la largeur
  /// disponible, score en grand.
  final bool wide;

  final String shortName;
  final String fullName;
  final int score;
  final bool canEdit;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final number = Text(
      '$score',
      style:
          (wide ? theme.textTheme.displaySmall : theme.textTheme.headlineSmall)
              ?.copyWith(
        fontWeight: FontWeight.w400,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    // Le coach marque un but au bord du terrain, souvent d'une main : des
    // boutons plus visibles. (La zone tactile, elle, fait déjà 48 px.)
    final buttonSize = wide ? 44.0 : 40.0;
    final iconSize = wide ? 30.0 : 26.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Mode match : nom complet en blanc, sur toute la largeur de son bloc
        // (du « − » au « + »), réduit s'il est trop long.
        if (wide)
          // Même règle que le calendrier : taille et écriture fixes, retour
          // à la ligne équilibré si le nom ne tient pas.
          SizedBox(
            width: double.infinity,
            child: CalendarTeamName(name: fullName, color: Colors.white),
          )
        else
          Text(
            shortName,
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: .5),
          ),
        Row(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment:
              wide ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.center,
          children: [
            if (canEdit)
              IconButton(
                tooltip: 'Retirer un but à $fullName',
                onPressed: score > 0 &&
                        ClubRules.enabled(ClubFeature.liveEventDeletion)
                    ? onDecrement
                    : null,
                padding: EdgeInsets.zero,
                constraints: BoxConstraints.tightFor(
                  width: buttonSize,
                  height: buttonSize,
                ),
                iconSize: iconSize,
                icon: const Icon(Icons.remove_circle_outlined),
              ),
            // Le score rétrécit plutôt que de déborder si la place manque.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: number,
                ),
              ),
            ),
            if (canEdit)
              IconButton(
                tooltip: 'Ajouter un but à $fullName',
                onPressed: onIncrement,
                padding: EdgeInsets.zero,
                constraints: BoxConstraints.tightFor(
                  width: buttonSize,
                  height: buttonSize,
                ),
                iconSize: iconSize,
                icon: const Icon(Icons.add_circle_outlined),
              ),
          ],
        ),
      ],
    );
  }
}

const double _benchGap = AppSpacing.contentGap;
const double _benchColumnMargin = AppSpacing.compactCardPadding;

FormationMarkerMetrics benchAndPitchMetrics(double availableWidth) {
  final pitchWidth =
      (availableWidth - _benchGap - _benchColumnMargin) * 5.6 / 6.6;
  return FormationMarkerMetrics.forPitch(pitchWidth);
}

double benchColumnWidth(FormationMarkerMetrics metrics) =>
    metrics.width + _benchColumnMargin;

class _BenchColumn extends StatelessWidget {
  const _BenchColumn({
    required this.bench,
    required this.bundle,
    required this.canEdit,
    required this.metrics,
    required this.pendingOutIds,
    required this.onFieldPlayerDropped,
    this.footer,
  });

  /// Actions collées en bas de la colonne (Ajouter / Retirer en mode match).
  final Widget? footer;

  final List<MatchCompositionEntry> bench;
  final MatchLiveStateBundle bundle;
  final bool canEdit;
  final FormationMarkerMetrics metrics;
  final Set<String> pendingOutIds;
  final void Function(MatchCompositionEntry, MatchCompositionEntry)
      onFieldPlayerDropped;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastExits = lastExitMarksByParticipant(bundle.events);
    return SizedBox(
      width: benchColumnWidth(metrics),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _benchColumnMargin / 2,
            vertical: 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (bench.isEmpty)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Personne',
                    maxLines: 1,
                    softWrap: false,
                    style: theme.textTheme.bodySmall,
                  ),
                )
              else
                for (final entry in bench)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: DragTarget<MatchCompositionEntry>(
                      onWillAcceptWithDetails: (details) =>
                          canEdit &&
                          details.data.zone == MatchCompositionZone.field,
                      onAcceptWithDetails: (details) =>
                          onFieldPlayerDropped(details.data, entry),
                      builder: (context, candidates, rejected) {
                        final isPendingOut = pendingOutIds.contains(
                          entry.participantId,
                        );
                        return LiveBenchTile(
                          outlineColor: candidates.isNotEmpty
                              ? theme.colorScheme.primary
                              : isPendingOut
                                  ? theme.colorScheme.error
                                  : Colors.transparent,
                          entry: entry,
                          draggable: canEdit,
                          metrics: metrics,
                          timesBenched:
                              ClubRules.enabled(ClubFeature.liveShowBenchCounts)
                                  ? bundle.timesBenched(entry.participantId)
                                  : 0,
                          lastExit: lastExits[entry.participantId],
                          namesOnly: ClubRules.enabled(
                            ClubFeature.liveNamesOnly,
                          ),
                        );
                      },
                    ),
                  ),
              if (footer != null) ...[const Spacer(), footer!],
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingSubstitutions extends StatefulWidget {
  const _PendingSubstitutions({
    required this.pending,
    required this.nameOf,
    required this.busy,
    required this.onRemove,
    required this.onClear,
    required this.onValidate,
  });

  final List<PendingSubstitution> pending;
  final String Function(String participantId) nameOf;
  final bool busy;
  final ValueChanged<PendingSubstitution> onRemove;
  final VoidCallback onClear;
  final VoidCallback onValidate;

  @override
  State<_PendingSubstitutions> createState() => _PendingSubstitutionsState();
}

class _PendingSubstitutionsState extends State<_PendingSubstitutions> {
  int _shown = 0;

  /// « Valider » apparaît sous le terrain, souvent plus bas que l'écran d'un
  /// téléphone : la page descend jusqu'à lui à chaque changement ajouté. Sans
  /// cela, le terrain montre déjà l'échange et rien ne dit qu'il attend.
  void _reveal() {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
    );
  }

  @override
  Widget build(BuildContext context) {
    final _PendingSubstitutions(
      :pending,
      :nameOf,
      :busy,
      :onRemove,
      :onClear,
      :onValidate,
    ) = widget;
    if (pending.length > _shown) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
    _shown = pending.length;
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.compactCardPadding,
          10,
          AppSpacing.compactCardPadding,
          10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.swap_horiz_outlined,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: AppSpacing.contentGap),
                Expanded(
                  child: Text(
                    pending.length == 1
                        ? 'Changement en attente'
                        : '${pending.length} changements en attente',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w400,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final pair in pending)
              Row(
                children: [
                  Expanded(
                    child: LiveSubstitutionLine(
                      playerInName: nameOf(pair.playerIn),
                      playerOutName: nameOf(pair.playerOut),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Annuler ce changement',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.undo_outlined),
                    onPressed: busy ? null : () => onRemove(pair),
                  ),
                ],
              ),
            const SizedBox(height: AppSpacing.microGap),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : onClear,
                    child: const Text('Annuler'),
                  ),
                ),
                const SizedBox(width: AppSpacing.contentGap),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: busy ? null : onValidate,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (busy) ...[
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: PfProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8)
                      ],
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            pending.length == 1
                                ? 'Valider'
                                : 'Valider (${pending.length})',
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return MessageLiveNuit(message, gris: true);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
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

    _LiveScore team(bool own) => _LiveScore(
          shortName: own ? ClubIdentity.shortName : _shortName(opponentName),
          fullName: own ? ClubIdentity.name : opponentName,
          score: own ? session.scoreOwn : session.scoreAdverse,
          canEdit: false,
          wide: true,
          onIncrement: () {},
          onDecrement: () {},
        );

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

    if (NouveauDesign.actif) {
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
              padding:
                  const EdgeInsets.symmetric(horizontal: NuitMesures.espace),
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.liveScreenGutter,
        AppSpacing.sectionGap,
        AppSpacing.liveScreenGutter,
        32,
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        if (widget.header != null) ...[
          widget.header!,
          const SizedBox(height: 10),
        ],
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            // Même ligne que le pilote : chrono sur un cinquième, noms
            // complets des équipes et score sur le reste.
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: SizedBox(
                    height: 64,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      alignment: Alignment.centerLeft,
                      child: MatchLiveClock(session: session, compact: true),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: team(ownIsHome)),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: _scoreDash(context),
                      ),
                      Expanded(child: team(!ownIsHome)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        // Composition dessinée à taille fixe : sans ce plafond, le grossissement
        // de texte de l'application faisait déborder les prénoms d'un pixel.
        if (lineup != null)
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1,
            child: MatchCompositionKitScope(
              matchId: session.matchId,
              child: CompositionPitchWithBench(
                field: withStats(MatchCompositionZone.field),
                bench: withStats(MatchCompositionZone.bench),
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.sectionGap),
        // Spectateur : seulement les buts.
        _LiveJournal(
          events: [
            for (final event in bundle.events)
              if (event.type != MatchLiveEventType.substitution) event,
          ],
          expanded: _journalExpanded,
          canEdit: false,
          plain: true,
          title: 'Faits du match',
          emptyText: 'Aucun but pour le moment.',
          onExpandedChanged: (value) =>
              setState(() => _journalExpanded = value),
          onEditScorer: (_) {},
          onEditAssist: (_) {},
          onDelete: (_) {},
        ),
      ],
    );
  }
}
