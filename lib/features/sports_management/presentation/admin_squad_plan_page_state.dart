part of 'admin_squad_plan_page.dart';

class _AdminSquadPlanPageState extends ConsumerState<AdminSquadPlanPage> {
  List<AdminSportMatch> _matches = const [];
  String? _selectedMatchId;
  MatchConvocations? _convocations;
  MatchComposition? _composition;
  Map<String, ConvocationStatus> _desiredEffectifStatuses = {};
  Set<String> _goalkeeperIds = {};
  Set<String> _actualPresent = {};
  Map<String, int> _finishedBenchCounts = {};
  Set<String> _benchedLastTime = {};
  Map<String, String> _canonicalPlayerIds = {};
  Map<String, PlayerPositionProfile> _positionProfiles =
      kPlayerPositionProfiles;
  bool _postMatch = false;
  bool _compositionExisted = false;
  AvailabilityReminderSummary? _reminders;
  late _AdminStep _step;
  late final TextEditingController _limitController;
  Timer? _effectifAutosave;

  /// La limite est en train d'être tapée.
  bool _limitFocused = false;

  /// La limite tapée n'est pas encore partie : une relecture ne l'efface pas.
  bool _limitPending = false;
  bool _effectifSaving = false;
  Future<MatchConvocations>? _effectifWrite;

  /// Compteur des décisions prises à l'écran.
  ///
  /// Il distingue une réponse du serveur encore d'actualité d'une réponse
  /// doublée par un nouveau geste pendant l'aller-retour : dans ce cas les
  /// décisions affichées restent celles de l'admin, et c'est l'écriture
  /// suivante qui les portera.
  int _effectifRevision = 0;
  bool _compositionDirty = false;
  bool _editingPublishedComposition = false;

  /// Matchs dont le lancement automatique de la vidéo a déjà été examiné.
  final Set<String> _videoAutoChecked = {};

  /// Terrain de la compo publiée, sur lequel la vidéo se pose.
  final CompositionLanding _publishedLanding = CompositionLanding();
  bool _loading = true;
  bool _busy = false;

  /// Match entre nous : les équipes ouvertes restent en place derrière les
  /// autres onglets, sinon aller voir l'effectif effaçait la saisie.
  bool _internalTeamsOpened = false;

  /// L'effectif a bougé pendant que l'écran était occupé : à relire ensuite.
  bool _squadSyncPending = false;
  String? _error;

  _AdminStep _stepFrom(String? value) {
    if (widget.showPredictionStep && value == 'prediction') {
      return _AdminStep.prediction;
    }
    if (value == 'info') return _AdminStep.info;
    if (value == 'composition') return _AdminStep.composition;
    if (value == 'live') return _AdminStep.live;
    return _AdminStep.effectif;
  }

  @override
  void initState() {
    super.initState();
    _selectedMatchId = widget.initialMatchId;
    _step = _stepFrom(widget.initialStep);
    _limitController = TextEditingController(text: '14');
    Future.microtask(_loadMatches);
  }

  @override
  void didUpdateWidget(covariant AdminSquadPlanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Une notification de la compo touchée alors que l'écran est déjà ouvert
    // relance l'examen : la vidéo doit partir comme à une ouverture à froid.
    if (widget.fromNotification && !oldWidget.fromNotification) {
      final matchId = widget.initialMatchId ?? _selectedMatchId;
      if (matchId != null) _videoAutoChecked.remove(matchId);
    }
    // Seule une nouvelle demande explicite (une autre section dans l'URL)
    // change l'onglet affiché. showPredictionStep, lui, bascule tout seul à
    // T-15 quand les pronostics ferment : le prendre pour une demande de
    // navigation renvoyait le coach sur l'onglet d'arrivée — typiquement Info —
    // en plein Tableau Blanc, dès le premier rafraîchissement suivant.
    if (oldWidget.initialStep != widget.initialStep) {
      _step = _stepFrom(widget.initialStep);
      return;
    }
    // L'onglet Prono disparaît à T-15 : s'il était affiché, il faut bien
    // reprendre la main, mais uniquement dans ce cas-là.
    if (!widget.showPredictionStep && _step == _AdminStep.prediction) {
      _step = _stepFrom(widget.initialStep);
    }
  }

  void _clearEffectifTapSelection() {
    if (_EffectifTapSelection.selectedFor(
          owner: this,
          matchId: _selectedMatchId,
        ) !=
        null) {
      _EffectifTapSelection.clear();
    }
  }

  @override
  void deactivate() {
    _saveEffectifOnLeave();
    super.deactivate();
  }

  /// Nouveau design : le joueur ou la place touchée sur le terrain.
  final _choix = ChoixNuit();

  @override
  void dispose() {
    _effectifAutosave?.cancel();
    _clearEffectifTapSelection();
    _limitController.dispose();
    _choix.dispose();
    super.dispose();
  }

  void _updateState(VoidCallback callback) => setState(callback);

  bool get _locked {
    final kickoff = _convocations?.kickoffAt;
    return kickoff != null && isMatchAdminEditLocked(kickoff);
  }

  /// L'effectif du match existe-t-il déjà côté serveur ?
  ///
  /// Ce n'est plus une étape que l'admin doit franchir : l'écran l'écrit
  /// lui-même. La composition ne s'appuie dessus que pour sa publication.
  bool get _effectifWritten => _convocations?.isPublished ?? false;

  bool get _canSaveEffectifNow => canSaveEffectifNow(
        busy: _busy,
        locked: _locked,
        postMatch: _postMatch,
        saving: _effectifSaving,
      );

  bool get _compositionLocked => _busy || (!_postMatch && _locked);

  /// Tirer pour rafraîchir ne doit jamais écraser une saisie en cours : la
  /// composition modifiée mais pas enregistrée, ou une écriture qui tourne.
  Future<void> _refreshMatches() async {
    // Composition, équipes entre nous ou compte rendu : tout repartirait de
    // zéro.
    if (_busy || hasUnsavedChanges(Navigator.of(context))) {
      _showMessage(
        _busy
            ? 'Une opération est en cours\u00A0: réessaie dans un instant.'
            : 'Enregistre d’abord ta saisie\u00A0: actualiser la page '
                'l’effacerait.',
      );
      return;
    }
    await _loadMatches();
  }

  Future<void> _loadMatches() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final matches = await ref
          .read(sportWaitlistRepositoryProvider)
          .fetchUpcomingMatches();
      if (!mounted) return;
      final requestedMissing = _selectedMatchId != null &&
          _selectedMatchId == widget.initialMatchId &&
          !matches.any((match) => match.id == _selectedMatchId);
      // Match demandé absent de la liste : on le dit, on n'en ouvre pas un
      // autre en silence.
      final selected = requestedMissing
          ? null
          : _selectedMatchId != null &&
                  matches.any((match) => match.id == _selectedMatchId)
              ? _selectedMatchId
              : defaultAdminMatchId(matches);
      if (selected != _selectedMatchId) {
        _clearEffectifTapSelection();
      }
      setState(() {
        _matches = matches;
        _selectedMatchId = selected;
        _loading = false;
        if (requestedMissing) {
          _error = 'Match introuvable : il n’est plus dans la liste '
              '(terminé, annulé ou supprimé).';
        }
      });
      if (selected != null) {
        ref
          ..invalidate(matchCoreProvider(selected))
          ..invalidate(upcomingMatchFixtureProvider(selected));
        await _loadWorkspace(selected);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = humanizeError(error);
      });
    }
  }

  /// [keepEditing] : la composition publiée que l'admin vient de rouvrir pour
  /// la modifier ne se referme pas toute seule quand un joueur répond.
  Future<void> _loadWorkspace(
    String matchId, {
    bool keepEditing = false,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final waitlistRepository = ref.read(sportWaitlistRepositoryProvider);
      final compositionRepository = ref.read(
        matchCompositionRepositoryProvider,
      );
      final results = await Future.wait<Object?>([
        waitlistRepository.fetchMatchConvocations(matchId),
        compositionRepository.fetchAdminComposition(matchId),
        waitlistRepository.fetchReminderSummary(matchId),
        compositionRepository.fetchFinishedBenchHistory(matchId),
      ]);
      final convocations = results[0] as MatchConvocations;
      final saved = results[1] as MatchComposition?;
      final reminders = results[2] as AvailabilityReminderSummary;
      final benchHistory = results[3] as FinishedBenchHistory;
      final kickoffPassed = !ServerClock.now().isBefore(convocations.kickoffAt);
      final finalization = kickoffPassed
          ? await ref
              .read(sportMatchFinalizationRepositoryProvider)
              .fetchAdminContext(matchId)
          : null;
      final postMatch = finalization != null &&
          finalization.isValidated &&
          (finalization.matchStatus == 'termine' ||
              finalization.matchStatus == 'archive');
      final actualPresent = <String>{
        for (final participant in finalization?.participants ?? const [])
          if (participant.present) participant.participantId,
      };
      final seasonPlayerIds = [
        for (final player in convocations.players)
          if (player.seasonPlayerId.isNotEmpty) player.seasonPlayerId,
      ];
      var goalkeeperIds = const <String>{};
      var canonicalPlayerIds = const <String, String>{};
      var positionProfiles = kPlayerPositionProfiles;
      if (!postMatch) {
        // Lectures indépendantes : elles partent ensemble au lieu de
        // s'enchaîner. L'historique des postes garde son repli sur l'archive
        // en cas d'échec, sans faire échouer le reste.
        final preparation = await Future.wait<Object?>([
          compositionRepository.fetchGoalkeeperSeasonPlayerIds(
            seasonPlayerIds,
          ),
          compositionRepository.fetchCanonicalPlayerIds(seasonPlayerIds),
          ref.read(playerPositionArchiveProvider.future),
          compositionRepository
              .fetchPlayerPositionHistory(kLivePositionHistoryStart)
              .then<Object?>((history) => history)
              .catchError((Object _) => null),
        ]);
        goalkeeperIds = preparation[0]! as Set<String>;
        canonicalPlayerIds = preparation[1]! as Map<String, String>;
        final archive = preparation[2]! as Map<String, PlayerPositionProfile>;
        final history = preparation[3];
        positionProfiles = archive;
        if (history != null) {
          try {
            positionProfiles = mergePlayerPositionProfiles(
              history: history as List<PlayedPosition>,
              archive: archive,
            );
          } catch (_) {
            positionProfiles = archive;
          }
        }
      }
      // Une composition déjà enregistrée est la source de vérité, y compris
      // après le match. La finalisation sert à créer une composition seulement
      // lorsqu'il n'en existe pas encore ; elle ne doit jamais reconstruire ou
      // filtrer une feuille historique au simple chargement de l'éditeur.
      final composition = postMatch
          ? saved != null
              ? _preserveSavedLayout(saved)
              : _normalizePostMatchComposition(finalization, null)
          : _normalizeComposition(convocations, saved, goalkeeperIds);
      if (!mounted || _selectedMatchId != matchId) return;
      setState(() {
        _convocations = convocations;
        _composition = composition;
        _postMatch = postMatch;
        _compositionExisted = saved != null;
        _actualPresent = actualPresent;
        _finishedBenchCounts = benchHistory.counts;
        _benchedLastTime = benchHistory.benchedLastTime;
        _canonicalPlayerIds = canonicalPlayerIds;
        _goalkeeperIds = goalkeeperIds;
        _positionProfiles = positionProfiles;
        _reminders = reminders;
        _desiredEffectifStatuses = _effectifStatusesFor(
          convocations: convocations,
          postMatch: postMatch,
          actualPresent: actualPresent,
        );
        if (!_limitPending) {
          _limitController.text = '${convocations.squadSizeLimit}';
        }
        _compositionDirty = false;
        _editingPublishedComposition &= keepEditing;
      });
    } catch (error) {
      if (mounted) setState(() => _error = humanizeError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // Un match dont l'effectif n'a jamais été écrit reste impubliable côté
    // serveur. On l'écrit ici, une fois le chargement terminé, avec les
    // convocations que le serveur a déjà calculées : plus rien à valider à la
    // main avant de poser la composition.
    if (mounted &&
        _selectedMatchId == matchId &&
        _convocations?.matchId == matchId &&
        needsInitialEffectifWrite(
          convocationPublished: _effectifWritten,
          busy: _busy,
          locked: _locked,
          postMatch: _postMatch,
        )) {
      // Sans ce garde-fou, un refus du serveur relancerait un chargement, qui
      // relancerait l'écriture : l'écran tournerait en rond.
      await _persistEffectif(recoverOnError: false);
    }
  }

  /// Change d'onglet et resynchronise l'écran.
  ///
  /// L'écran ne bouge pas tout seul quand un joueur répond pendant qu'on
  /// prépare le match : sans ce rechargement, « en direct » voudrait dire « au
  /// prochain rafraîchissement manuel ». Une composition en cours d'édition
  /// n'est jamais écrasée : on la laisse telle quelle.
  Future<void> _selectStep(_AdminStep next) async {
    // Compte rendu (saisi dans l'onglet Live) ou pronostic : changer d'onglet
    // l'efface.
    if ((_step == _AdminStep.live || _step == _AdminStep.prediction) &&
        (!await confirmLeaving(context, Navigator.of(context)) || !mounted)) {
      return;
    }
    // La vidéo de la compo peut se lancer à l'arrivée : l'appui la débloque
    // sur iPhone.
    if (next == _AdminStep.composition) primeStadiumVideo();
    setState(() => _step = next);
    if (next != _AdminStep.effectif && next != _AdminStep.composition) return;
    final matchId = _selectedMatchId;
    if (matchId == null || _loading || _busy || _compositionDirty) return;
    unawaited(_loadWorkspace(matchId));
  }

  /// Décisions d'effectif telles qu'elles doivent apparaître à l'écran.
  ///
  /// Avant le match, le serveur convoque déjà tout joueur disponible : on
  /// reprend sa décision telle quelle, et un disponible encore sans décision
  /// est présenté hors effectif tant que l'admin n'a pas tranché.
  Map<String, ConvocationStatus> _effectifStatusesFor({
    required MatchConvocations convocations,
    required bool postMatch,
    required Set<String> actualPresent,
  }) {
    return {
      for (final player in convocations.players)
        if (postMatch && actualPresent.contains(player.participantId))
          player.participantId: ConvocationStatus.convoked
        else if (postMatch && player.isAvailable && !player.isGuest)
          player.participantId: ConvocationStatus.notConvoked
        else if (!postMatch && player.isGuest)
          player.participantId: ConvocationStatus.convoked
        else if (!postMatch &&
            player.convocationStatus != ConvocationStatus.notApplicable)
          player.participantId: player.convocationStatus
        else if (!postMatch && player.isAvailable)
          player.participantId: ConvocationStatus.notConvoked,
    };
  }

  Future<bool> _confirmAction({
    required String title,
    required Widget content,
    required String actionLabel,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => PfDialogue(
            title: Text(title),
            content: SingleChildScrollView(child: content),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(actionLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showMessage(
    String message, {
    Duration duration = const Duration(seconds: 4),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: duration),
    );
  }

  /// Un joueur répond « Présent » ou « Absent », un autre admin modifie
  /// l'effectif : la base émet un signal sportif. Sans lui, l'écran ouvert
  /// gardait les anciennes réponses jusqu'à ce qu'on le rouvre.
  void _reloadAfterSportsSignal(int? previous, int? next) {
    if (previous == null || next == null || next == previous) return;
    _syncSquad();
  }

  /// Relit l'effectif, tout de suite ou dès que l'écran a fini ce qu'il fait.
  void _syncSquad() {
    final matchId = _selectedMatchId;
    if (matchId == null) return;
    _squadSyncPending = _loading ||
        _busy ||
        _effectifSaving ||
        (_effectifAutosave?.isActive ?? false);
    if (_squadSyncPending) return;
    unawaited(
      _compositionDirty
          ? _followSquad(matchId)
          : _loadWorkspace(matchId, keepEditing: true),
    );
  }

  /// L'effectif bouge pendant que l'admin compose : ses placements restent,
  /// un joueur qui se désiste libère sa place, un nouveau rejoint le banc.
  /// Sans cela, le serveur refusait ensuite toute la composition.
  Future<void> _followSquad(String matchId) async {
    final MatchConvocations convocations;
    try {
      convocations = await ref
          .read(sportWaitlistRepositoryProvider)
          .fetchMatchConvocations(matchId);
    } catch (_) {
      // Sans réseau, l'enregistrement le dira.
      return;
    }
    if (!mounted || _selectedMatchId != matchId || _postMatch) return;
    if (_busy || _effectifSaving || (_effectifAutosave?.isActive ?? false)) {
      _squadSyncPending = true;
      return;
    }
    final before = _convokedPlayers;
    _applyConvocations(convocations, adoptDecisions: true);
    final after = _convokedPlayers;
    String names(List<ConvocationPlayer> from, List<ConvocationPlayer> minus) {
      final known = {for (final player in minus) player.participantId};
      return [
        for (final player in from)
          // Le coach n'est jamais sur la feuille de match.
          if (!player.isCoach && !known.contains(player.participantId))
            player.displayName,
      ].join(', ');
    }

    final gone = names(before, after);
    final arrived = names(after, before);
    if (gone.isEmpty && arrived.isEmpty) return;
    _showMessage([
      if (gone.isNotEmpty) 'Plus dans l’effectif\u00A0: $gone.',
      if (arrived.isNotEmpty) 'Sur le banc\u00A0: $arrived.',
    ].join(' '));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(
      sharedDataSignalProvider.select((s) => s.valueOrNull?.sportsRevision),
      _reloadAfterSportsSignal,
    );
    if (_squadSyncPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _squadSyncPending) _syncSquad();
      });
    }
    // Pas de barre supérieure : la flèche retour se place à gauche du
    // bandeau du match. Tirer l'écran vers le bas recharge la fiche.
    return UnsavedChangesGuard(
      hasChanges: () => _compositionDirty && !_busy,
      child: NouveauDesign.actif
          ? _buildBody()
          : Scaffold(body: SafeArea(bottom: false, child: _buildBody())),
    );
  }

  Widget _buildBody() {
    Widget withBackArrow(Widget child) => NouveauDesign.actif
        ? FicheNuit(surTire: _refreshMatches, enfants: [child])
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  0,
                  AppSpacing.sectionGap,
                  AppSpacing.screenGutter,
                  0,
                ),
                child: MatchSheetTopRow(bottomSpacing: 0),
              ),
              Expanded(child: Center(child: child)),
            ],
          );
    // Nouveau design : le match demandé s'affiche dès l'ouverture, sans
    // attendre la liste des matchs.
    final dejaLa =
        NouveauDesign.actif && _selectedMatchId != null && _matches.isEmpty;
    if (_loading && !dejaLa) {
      return withBackArrow(
        NouveauDesign.actif
            ? const PfDelayedReveal(child: NuitSeule.attend())
            : const PfProgressIndicator(),
      );
    }
    if (_matches.isEmpty && _error != null) {
      // Sans ce cas, une coupure réseau affichait « Aucun match disponible ».
      return withBackArrow(
        PfErrorRetry(message: _error!, onRetry: _loadMatches),
      );
    }
    if (_matches.isEmpty && !_loading) {
      return withBackArrow(
        const PfEmptyState(
          icon: Icons.event_busy_outlined,
          title: 'Aucun match disponible',
          message: 'Crée un match depuis l’onglet Matchs pour préparer '
              'l’effectif et la composition.',
        ),
      );
    }
    final matchInfo = _selectedMatchId == null
        ? null
        : ref.watch(matchInfoProvider(_selectedMatchId!)).valueOrNull;
    final isInternal = matchInfo?.isInternal ?? false;
    final kickoffAt = matchInfo?.kickoffAt ?? _convocations?.kickoffAt;
    final tooFarAway = isMatchTooFarAway(
      kickoffAt,
      availabilityOpensAt: matchInfo?.availabilityOpensAt,
    );
    final liveTooEarly = isMatchLiveTooEarly(kickoffAt);
    final predictionClosed = isMatchPredictionClosed(kickoffAt);
    final step = tooFarAway
        ? _AdminStep.info
        : (_step == _AdminStep.live && liveTooEarly)
            ? _AdminStep.effectif
            : (_step == _AdminStep.prediction && predictionClosed)
                ? (!isInternal && !liveTooEarly
                    ? _AdminStep.live
                    : _AdminStep.effectif)
                : _step;

    final showInternalTeams = isInternal && step == _AdminStep.composition;
    _internalTeamsOpened |= showInternalTeams;

    final steps = <(_AdminStep, String)>[
      (_AdminStep.info, 'Info'),
      if (!tooFarAway) (_AdminStep.effectif, 'Effectif'),
      if (!tooFarAway) (_AdminStep.composition, 'Compo'),
      if (!isInternal && !tooFarAway && !liveTooEarly)
        (_AdminStep.live, 'Live'),
      if (widget.showPredictionStep &&
          !isInternal &&
          !tooFarAway &&
          !predictionClosed)
        (_AdminStep.prediction, 'Prono'),
    ];
    // Chaque onglet a sa clé : la barre de chargement, qui s'insère
    // au-dessus dès qu'un joueur répond, faisait repartir de zéro ce que
    // l'admin était en train de saisir.
    final panels = <Widget>[
      if (_internalTeamsOpened && isInternal && _selectedMatchId != null)
        Visibility(
          key: const ValueKey('internal-teams'),
          visible: showInternalTeams,
          maintainState: true,
          child: MorceauNuit(
            PieceNuit.panneau,
            child: InternalTeamCompositionView(
              matchId: _selectedMatchId!,
              editable: !_locked,
            ),
          ),
        ),
      if (_selectedMatchId != null && !showInternalTeams)
        KeyedSubtree(
          key: ValueKey(step),
          // Info fait arriver ses bulles une à une.
          child: step == _AdminStep.info
              ? PanDroit(
                  child: _buildStep(step, _selectedMatchId!, isInternal),
                )
              : MorceauNuit(
                  PieceNuit.panneau,
                  child: _buildStep(step, _selectedMatchId!, isInternal),
                ),
        ),
    ];

    if (NouveauDesign.actif) {
      return FicheNuit(
        surTire: _refreshMatches,
        cote: true,
        fenetre: _selectedMatchId == null
            ? null
            : UpcomingMatchFixtureHeader(
                matchId: _selectedMatchId!,
                bottomSpacing: NuitMesures.espace,
              ),
        bas: _selectedMatchId == null || step != _AdminStep.info
            ? null
            : MaReponseNuit(matchId: _selectedMatchId!),
        enfants: [
          // Trop tôt : il n'y a qu'Info, donc aucun onglet.
          if (steps.length > 1)
            TraceNuit(
              PieceNuit.onglets,
              child: MorceauNuit(
                PieceNuit.onglets,
                child: NuitOnglets<_AdminStep>(
                  nom: 'Le match',
                  choix: steps,
                  valeur: step,
                  onChange: (value) {
                    if (!_busy) _selectStep(value);
                  },
                ),
              ),
            ),
          if (_error != null)
            NuitAvis(texte: _error!, icone: NuitIcones.erreur),
          GlisseOnglet(
            onglet: step.index,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: panels,
            ),
          ),
        ],
      );
    }

    // À partir de T-15 le Live s'ouvre en premier, mais les onglets Info /
    // Effectif / Compo restent accessibles.
    return RefreshIndicator(
      onRefresh: _refreshMatches,
      child: MatchSheetListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenGutter,
          AppSpacing.sectionGap,
          AppSpacing.screenGutter,
          40,
        ),
        children: [
          MatchSheetTopRow(
            header: _selectedMatchId == null
                ? null
                : UpcomingMatchFixtureHeader(
                    matchId: _selectedMatchId!,
                    bottomSpacing: 0,
                  ),
          ),
          SegmentedButton<_AdminStep>(
            showSelectedIcon: false,
            segments: [
              for (final (value, label) in steps)
                ButtonSegment(value: value, label: Text(label)),
            ],
            selected: {step},
            onSelectionChanged:
                _busy ? null : (value) => _selectStep(value.first),
          ),
          if (_busy) ...[
            const SizedBox(height: AppSpacing.contentGap),
            const PfLinearProgressIndicator(),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sectionGap),
            Text(_error!),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          ...panels,
        ],
      ),
    );
  }

  Widget _buildStep(_AdminStep step, String matchId, bool isInternal) {
    if (step == _AdminStep.info) return MatchInfoTab(matchId: matchId);
    if (step == _AdminStep.live) return MatchLiveTab(matchId: matchId);
    if (step == _AdminStep.prediction) {
      return PanDroit(child: InlineMatchPredictionCard(matchId: matchId));
    }
    if (_convocations != null && _composition != null) {
      return MatchCompositionKitScope(
        matchId: isInternal ? null : matchId,
        child: step == _AdminStep.effectif
            ? _buildEffectif()
            : _buildComposition(),
      );
    }
    if (_error != null) return const SizedBox.shrink();
    // Effectif et composition se chargent encore : sans ceci, la page restait
    // vide, sans aucun signe de chargement.
    if (NouveauDesign.actif) {
      return const PfDelayedReveal(child: NuitSeule.attend());
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.sectionGap),
      child: Center(child: PfProgressIndicator()),
    );
  }
}
