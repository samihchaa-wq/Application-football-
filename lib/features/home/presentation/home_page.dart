import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/count_up.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/fixture_score.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/calendar_scoreline.dart';
import 'package:petit_filet/core/widgets/match_address_sheet.dart';
import 'package:petit_filet/core/widgets/match_fixture.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/home/presentation/accueil_nuit.dart';
import 'package:petit_filet/features/home/presentation/home_last_notification.dart';
import 'package:petit_filet/features/home/presentation/home_subscription_notice.dart';
import 'package:petit_filet/features/home/presentation/home_zone.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/calendar_entry_form_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/motm_vote_sheet.dart';

/// Accueil : « maintenant ». Le dernier match, le prochain, les derniers
/// badges, sur une seule page.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(matchesControllerProvider.notifier).load(allSeasons: true);
    });
  }

  Future<void> _createFirstMatch() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CalendarEntryFormPage()),
    );
    if (!mounted || created != true) return;
    await ref
        .read(matchesControllerProvider.notifier)
        .load(allSeasons: true, forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(matchesControllerProvider);
    final now = ServerClock.now();
    final active = [
      for (final m in state.matches)
        if (!m.isCancelled) m,
    ];
    // « Dernier » : le plus récent déjà joué (même sans compte rendu validé),
    // matchs passés ajoutés par le club compris.
    // « Prochain » : le premier à venir, ou celui qui se joue en ce moment.
    final past = active.where((m) {
      final phase = m.phase(now: now);
      return phase == MatchDisplayPhase.past ||
          phase == MatchDisplayPhase.awaitingValidation;
    }).toList()
      ..sort((a, b) => b.kickoffAt.compareTo(a.kickoffAt));
    final historyState = ref.watch(allHistoricalMatchesProvider);
    final history = [
      for (final m
          in historyState.valueOrNull ?? const <HistoricalMatchResult>[])
        _fromHistory(m),
    ]..sort((a, b) => b.kickoffAt.compareTo(a.kickoffAt));
    final lastIsHistory = history.isNotEmpty &&
        (past.isEmpty || history.first.kickoffAt.isAfter(past.first.kickoffAt));
    final last = lastIsHistory ? history.first : past.firstOrNull;
    final next = active.where((m) {
      final phase = m.phase(now: now);
      return phase == MatchDisplayPhase.upcoming ||
          phase == MatchDisplayPhase.next ||
          phase == MatchDisplayPhase.live;
    }).toList()
      ..sort((a, b) => a.kickoffAt.compareTo(b.kickoffAt));
    // Un club tout neuf : l'administrateur arrive ici, pas au Calendrier. Il
    // doit y trouver par quoi commencer, pas une page vide. Le guide reste
    // jusqu'au premier match joué : une fois ce match créé, il manque encore
    // les joueurs.
    final showsStartGuide = ref.watch(isAdminViewProvider) &&
        past.isEmpty &&
        !(state.isLoading && state.matches.isEmpty) &&
        state.error == null &&
        ref.watch(clubStartGuideVisibleProvider(active.isNotEmpty));
    if (NouveauDesign.actif) {
      return AccueilNuit(
        prochain: next.firstOrNull,
        dernier: last,
        dernierEstPasse: lastIsHistory,
        charge: active.isEmpty &&
            ((state.isLoading && state.matches.isEmpty) ||
                (last == null && historyState.isLoading)),
        erreur: state.error != null,
        guide: showsStartGuide
            ? ClubStartGuide(
                hasMatches: active.isNotEmpty,
                onCreateMatch: _createFirstMatch,
              )
            : null,
        surReessaie: () => ref
            .read(matchesControllerProvider.notifier)
            .load(allSeasons: true, forceRefresh: true),
      );
    }
    final badgesOn = ref.watch(clubModuleEnabledProvider(ClubModule.badges));
    final statsOn = ref.watch(clubModuleEnabledProvider(ClubModule.statistics));

    return Scaffold(
      appBar: PfAppBar(
        title: const Text('Accueil'),
        actions: pfHomeActions(context),
      ),
      // Tout tient sur un écran : le contenu est réduit si besoin (petits
      // téléphones). Avec un texte très agrandi, on revient au défilement
      // pour garder la lisibilité.
      body: LayoutBuilder(
        builder: (context, constraints) {
          final lastMatch = last != null
              ? _Spaced(
                  child:
                      _LastMatchBubble(match: last, isHistory: lastIsHistory),
                )
              : null;
          final nextMatch = next.isNotEmpty
              ? _Spaced(child: _NextMatchBubble(match: next.first))
              : (last != null
                  ? const _Spaced(child: _NoNextMatchBubble())
                  : null);
          final loading = last == null &&
              active.isEmpty &&
              ((state.isLoading && state.matches.isEmpty) ||
                  historyState.isLoading);
          final placeholder = loading
              ? const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              : (last == null && next.isEmpty
                  ? (state.error != null
                      ? _LoadError(
                          message: state.error!,
                          onRetry: () => ref
                              .read(matchesControllerProvider.notifier)
                              .load(allSeasons: true, forceRefresh: true),
                        )
                      : const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: Text('Aucun match pour le moment.'),
                          ),
                        ))
                  : null);
          final content = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Spaced(child: HomeLastNotification()),
              const HomeSubscriptionNotice(),
              if (showsStartGuide)
                _Spaced(
                  child: ClubStartGuide(
                    hasMatches: active.isNotEmpty,
                    onCreateMatch: _createFirstMatch,
                  ),
                ),
              if (placeholder != null) placeholder,
              if (lastMatch != null) lastMatch,
              if (nextMatch != null) nextMatch,
              HomeZone(
                matches: [...state.matches, ...history],
                badgesEnabled: badgesOn,
                statsEnabled: statsOn,
              ),
              const SizedBox(height: 8),
            ],
          );
          final scale = MediaQuery.textScalerOf(context).scale(1);
          if (scale > 1.15 || showsStartGuide) {
            return SingleChildScrollView(child: content);
          }
          return _FitHeightFullWidth(
            availableHeight: constraints.maxHeight,
            width: constraints.maxWidth,
            child: content,
          );
        },
      ),
    );
  }
}

/// Réduit le contenu pour qu'il tienne en hauteur, SANS réduire ses marges
/// latérales : un simple FittedBox rétrécissait aussi la largeur (cartes
/// décollées des bords). Ici le contenu est mis en page plus large de 1/échelle,
/// puis réduit : après réduction il remplit exactement la largeur de l'écran.
class _FitHeightFullWidth extends StatefulWidget {
  const _FitHeightFullWidth({
    required this.availableHeight,
    required this.width,
    required this.child,
  });

  final double availableHeight;
  final double width;
  final Widget child;

  @override
  State<_FitHeightFullWidth> createState() => _FitHeightFullWidthState();
}

class _FitHeightFullWidthState extends State<_FitHeightFullWidth> {
  final GlobalKey _contentKey = GlobalKey();
  double _scale = 1;
  int _passes = 0;
  bool _scrolls = false;

  void _measure() {
    if (!mounted) return;
    final box = _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.height <= 0) return;
    final raw = widget.availableHeight / box.size.height;
    // Trop à l'étroit en hauteur (fenêtre d'ordinateur peu haute) : réduire
    // tout rendait les textes minuscules. Sous 85 %, on laisse défiler.
    if (raw < .85 && widget.width >= 600 && !_scrolls) {
      setState(() {
        _scrolls = true;
        _scale = 1;
      });
      return;
    }
    if (_scrolls) return;
    final next = raw.clamp(0.5, 1.0);
    // Au plus quelques passes : le texte peut se replier autrement quand la
    // largeur change, on s'arrête dès que l'échelle est stable.
    if ((next - _scale).abs() > .01 && _passes < 4) {
      _passes++;
      setState(() => _scale = next);
    }
  }

  @override
  void didUpdateWidget(covariant _FitHeightFullWidth old) {
    super.didUpdateWidget(old);
    if (old.availableHeight != widget.availableHeight ||
        old.width != widget.width) {
      _passes = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_scrolls) return SingleChildScrollView(child: widget.child);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    return Align(
      alignment: Alignment.topCenter,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: widget.width / _scale,
          child: KeyedSubtree(key: _contentKey, child: widget.child),
        ),
      ),
    );
  }
}

/// Le réseau a lâché : on le dit, au lieu d'écrire « Aucun match ».
class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Impossible de charger les matchs.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ),
      );
}

class _Spaced extends StatelessWidget {
  const _Spaced({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: child);
}

Color _surface(MatchModel m) =>
    CalendarCardPalette.matchSurface(m.matchType, unknownAsFinished: true);

/// Titre des bulles de match : le bleu du liseré, presque blanc, pour rester
/// lisible sur le fond bleu.
Color _titleTint(Color border) => Color.lerp(border, Colors.white, .8)!;
Color _border(MatchModel m) =>
    CalendarCardPalette.matchBorder(m.matchType, unknownAsFinished: true);

/// Un match passé ajouté par le club, sous la même forme que les autres.
MatchModel _fromHistory(HistoricalMatchResult match) => MatchModel(
      id: match.id,
      seasonId: '',
      opponentId: '',
      kickoffAt: match.date,
      isHome: match.isHome,
      plannedDurationMinutes: 90,
      status: 'archive',
      ownScore: match.ownScore,
      opponentScore: match.opponentScore,
      opponentName: match.opponentName,
      matchType: match.matchType ?? '',
      address: match.address,
    );

class _LastMatchBubble extends ConsumerWidget {
  const _LastMatchBubble({required this.match, required this.isHistory});
  final MatchModel match;
  final bool isHistory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final own = match.ownScore;
    final opp = match.opponentScore;
    final opponentName = match.opponentName ?? 'Adversaire';
    final left = match.isHome ? ClubIdentity.name : opponentName;
    final right = match.isHome ? opponentName : ClubIdentity.name;
    // Le score suit l'ordre des noms (domicile d'abord) ; sa couleur dit le
    // résultat de notre club.
    final leftScore = match.isHome ? own : opp;
    final rightScore = match.isHome ? opp : own;
    final scoreText =
        own == null || opp == null ? '– –' : '$leftScore – $rightScore';
    // Un « Match entre nous » n'a pas de victoire ni de défaite pour le club.
    final scoreColor = own == null || opp == null || match.isInternal
        ? (match.isInternal && own != null
            ? AppTheme.textPrimary
            : AppTheme.textSecondary)
        : MatchFixture.resultColor(own, opp);
    // Vote coupé par le club : le serveur refuserait la voix. Un match passé
    // ajouté par le club n'a pas de vote.
    final motmOn = !isHistory &&
        ref.watch(clubModuleEnabledProvider(ClubModule.manOfTheMatch));
    final vote =
        motmOn ? ref.watch(sportMotmVoteProvider(match.id)).valueOrNull : null;
    final canVote = vote != null &&
        vote.state == SportMotmVoteState.open &&
        vote.canVote &&
        !vote.hasVoted;
    final address = match.address?.trim();
    final hasAddress = address != null && address.isNotEmpty;
    return PfBubble(
      surface: _surface(match),
      border: _border(match),
      title: 'DERNIER MATCH',
      titleColor: _titleTint(_border(match)),
      trailing: AppFormats.calendarDateTimeCompact(
        match.kickoffAt,
        includeTime: false,
      ),
      onTap: () => context.push(
        isHistory ? '/matches/history/${match.id}' : '/matches/${match.id}',
      ),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Compartment(
            border: _border(match),
            first: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (match.isInternal)
                  Text(
                    'Match entre nous',
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                if (match.isInternal)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      scoreText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTheme.displayFont,
                        fontSize: 26,
                        fontWeight: FontWeight.w400,
                        height: 1.1,
                        color: scoreColor,
                      ),
                    ),
                  )
                else
                  _TeamsLine(
                    ownIsHome: match.isHome,
                    left: left,
                    right: right,
                    center: FixtureScore(
                      countUp: true,
                      text: scoreText,
                      color: scoreColor,
                      fontSize: 17,
                    ),
                  ),
                if (canVote) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.center,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 36),
                      ),
                      onPressed: () => showMotmVoteSheet(context, match.id),
                      child: const Text('Voter'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasAddress)
            _Compartment(
              border: _border(match),
              dark: true,
              onTap: () => showMatchAddressSheet(context, address),
              child: _AddressRow(address: address),
            ),
        ],
      ),
    );
  }
}

class _NextMatchBubble extends ConsumerWidget {
  const _NextMatchBubble({required this.match});
  final MatchModel match;

  /// « Aujourd'hui · 20:45 », « Demain · 20:45 » ou « Mar. 8 déc. · 20:45 ».
  static String _when(DateTime kickoff) {
    final local = kickoff.toClub();
    final today = ClubTime.now();
    // Jours comptés en UTC : pas de journée de 23 h au changement d'heure.
    final day = DateTime.utc(local.year, local.month, local.day);
    final diff =
        day.difference(DateTime.utc(today.year, today.month, today.day));
    final time = AppFormats.hourMinute(local);
    if (diff.inDays == 0) return 'Aujourd\u2019hui · $time';
    if (diff.inDays == 1) return 'Demain · $time';
    return '${AppFormats.calendarDateTimeCompact(kickoff, includeTime: false)}'
        ' · $time';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final liveNow =
        match.phase(now: ServerClock.now()) == MatchDisplayPhase.live;
    // Direct en cours : le score du direct remplace le « — » de la carte.
    final liveSession = liveNow && !match.isInternal
        ? ref.watch(matchLiveStateProvider(match.id)).valueOrNull?.session
        : null;
    final liveScoreText = liveSession != null && liveSession.sessionExists
        ? (match.isHome
            ? '${liveSession.scoreOwn} – ${liveSession.scoreAdverse}'
            : '${liveSession.scoreAdverse} – ${liveSession.scoreOwn}')
        : null;
    final board = liveNow
        ? null
        : ref.watch(matchAvailabilityBoardProvider(match.id)).valueOrNull;
    final predictionsOn = ref.watch(
      clubModuleEnabledProvider(ClubModule.predictions),
    );
    final now = ServerClock.now();
    final isLive = match.phase(now: now) == MatchDisplayPhase.live;
    // Même fiche que dans le Calendrier : infos, présence et composition.
    final serverAvailability =
        ref.watch(myMatchAvailabilityProvider(match.id)).valueOrNull;
    final availabilityIsOpen = now.isBefore(match.kickoffAt) &&
        (serverAvailability?.canRespond == true ||
            (serverAvailability == null &&
                !now.isBefore(matchFeaturesOpenAt(match.kickoffAt))));
    final detailsRoute = isLive
        ? '/matches/${match.id}/lineup?section=${match.isInternal ? 'composition' : 'live'}'
        : availabilityIsOpen
            ? '/matches/${match.id}/lineup?section=info'
            : '/matches/${match.id}/lineup?section=info&infoOnly=true';
    final closed = match.predictionsClosedAt;
    final predictionOpen = predictionsOn &&
        !match.isInternal &&
        now.isBefore(match.kickoffAt) &&
        (closed == null || closed.isAfter(now)) &&
        // Pronos pas encore ouverts (J-6 à 12 h, ou plus tôt si un admin a
        // ouvert avant) : on ne propose pas le bouton.
        !now.isBefore(
          matchEffectiveFeaturesOpenAt(
            match.kickoffAt,
            availabilityOpensAt: serverAvailability?.opensAt,
          ),
        );
    // Pronostic déjà enregistré : le bouton l'indique au lieu de redemander.
    final predictionSaved = predictionOpen &&
        ref
                .watch(inlineMatchPredictionProvider(match.id))
                .valueOrNull
                ?.isFilled ==
            true;
    // « Joueurs X/N » n'a de sens qu'une fois les convocations parties.
    final showPlayerCount =
        board != null && board.convocationState == 'published';
    // Joueur sur liste d'attente : son « Présent » vert ne doit pas laisser
    // croire qu'il est convoqué.
    final myParticipantId = serverAvailability?.participantId;
    final iAmWaitlisted = showPlayerCount &&
        myParticipantId != null &&
        board.players.any(
          (p) => p.participantId == myParticipantId && p.isWaitlisted,
        );
    final address = match.address?.trim();
    final hasAddress = address != null && address.isNotEmpty;

    final border = _border(match);
    final availabilityState = ref.watch(myMatchAvailabilityProvider(match.id));
    // Le compartiment « Présent / Absent » n'existe que si le sélecteur a
    // quelque chose à montrer (sinon on laisserait une bande vide). Match
    // commencé : plus rien à répondre, donc ni attente ni « Réessayer ».
    final showAvailability = !isLive &&
        ref.watch(sportsManagementEnabledProvider) &&
        availabilityState.when(
          loading: () => true,
          error: (_, __) => true,
          data: (v) =>
              v != null &&
              (v.canRespond ||
                  (v.isUnavailablePeriod && now.isBefore(v.kickoffAt))),
        );

    return PfBubble(
      surface: _surface(match),
      border: border,
      title: isLive ? 'EN DIRECT' : 'PROCHAIN MATCH',
      titleColor: _titleTint(border),
      trailing: match.calendarTypeLabel,
      onTap: () => context.push(detailsRoute),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Compartment(
            border: border,
            first: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (match.isInternal)
                  Text(
                    'Match entre nous',
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  )
                else
                  _TeamsLine(
                    ownIsHome: match.isHome,
                    left: match.isHome
                        ? ClubIdentity.name
                        : (match.opponentName ?? 'Adversaire'),
                    right: match.isHome
                        ? (match.opponentName ?? 'Adversaire')
                        : ClubIdentity.name,
                    center: FixtureScore(
                      text: liveScoreText ?? '—',
                      color: liveScoreText != null
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                      fontSize: 17,
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  _when(match.kickoffAt),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontSize: 19,
                    fontWeight: FontWeight.w400,
                    letterSpacing: .3,
                    height: 1.15,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (hasAddress)
            _Compartment(
              border: border,
              dark: true,
              onTap: () => showMatchAddressSheet(context, address),
              child: _AddressRow(address: address),
            ),
          if (showAvailability)
            _Compartment(
              border: border,
              child: MatchAvailabilitySelector(
                matchId: match.id,
                embeddedOnDark: true,
              ),
            ),
          if (iAmWaitlisted)
            _Compartment(
              border: border,
              child: Row(
                children: [
                  const Icon(
                    Icons.hourglass_top_rounded,
                    size: 18,
                    color: Colors.orangeAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Liste d’attente : tu n’es pas encore convoqué. '
                      'Tu seras prévenu si une place se libère.',
                      key: const Key('home-waitlist-notice'),
                      style: text.bodyMedium?.copyWith(
                        color: Colors.orangeAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (showPlayerCount || predictionOpen)
            _Compartment(
              border: border,
              dark: true,
              // Wrap : sur un petit écran ou avec un texte agrandi, le bouton
              // passe sous « Joueurs » au lieu de déborder.
              child: Wrap(
                alignment: showPlayerCount
                    ? WrapAlignment.spaceBetween
                    : WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                runAlignment: WrapAlignment.end,
                runSpacing: 6,
                children: [
                  if (showPlayerCount)
                    CountUpText(
                      'Joueurs ${board.presentCount}',
                      suffix: '/${board.squadSizeLimit}',
                      style: text.bodyMedium,
                    ),
                  if (predictionOpen)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 36),
                      ),
                      onPressed: () =>
                          context.push('/matches/${match.id}/prediction'),
                      child: Text(predictionSaved
                          ? 'Modifier mon prono'
                          : 'Pronostiquer'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Épingle + adresse du match, dans un compartiment sombre.
class _AddressRow extends StatelessWidget {
  const _AddressRow({required this.address});
  final String address;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.place_outlined,
          size: 18,
          color: AppTheme.textSecondary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            address,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppTheme.textSecondary,
                  fontSize: 12.5,
                  height: 1.25,
                  fontWeight: FontWeight.w400,
                ),
          ),
        ),
      ],
    );
  }
}

/// Un compartiment de la bulle « Prochain match » : un trait au-dessus et,
/// pour les infos secondaires, un fond un peu plus sombre.
class _Compartment extends StatelessWidget {
  const _Compartment({
    required this.border,
    required this.child,
    this.first = false,
    this.dark = false,
    this.onTap,
  });

  final Color border;
  final Widget child;
  final bool first;
  final bool dark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final zone = Container(
      decoration: BoxDecoration(
        color: dark ? Colors.black.withValues(alpha: .22) : null,
        border: first
            ? null
            : Border(top: BorderSide(color: border.withValues(alpha: .45))),
      ),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: child,
    );
    return onTap == null ? zone : InkWell(onTap: onTap, child: zone);
  }
}

class _NoNextMatchBubble extends StatelessWidget {
  const _NoNextMatchBubble();

  @override
  Widget build(BuildContext context) {
    return PfBubble(
      surface: CalendarCardPalette.finishedSurface,
      border: CalendarCardPalette.finishedBorder,
      title: 'PROCHAIN MATCH',
      titleColor: _titleTint(CalendarCardPalette.finishedBorder),
      child: Text(
        'Pas de match programmé',
        textAlign: TextAlign.center,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: AppTheme.textSecondary),
      ),
    );
  }
}

/// « Équipe — score — équipe » : les deux équipes occupent chacune la moitié de
/// la largeur, donc le score (ou le tiret) tombe pile au centre de la bulle,
/// quelle que soit la longueur des noms. Même principe que le calendrier.
class _TeamsLine extends StatelessWidget {
  const _TeamsLine({
    required this.left,
    required this.right,
    required this.center,
    required this.ownIsHome,
  });

  final bool ownIsHome;
  final String left;
  final String right;
  final Widget center;

  @override
  Widget build(BuildContext context) {
    // Le logo du club s'affiche à côté de son nom, comme dans le Calendrier.
    Widget team(String name, {required bool own, required bool home}) =>
        CalendarScorelineTeam(
          name: name,
          isOwnTeam: own,
          isHome: home,
          color: AppTheme.textPrimary,
          nameSize: 17,
          crestSize: 26,
          limitLines: false,
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: team(left, own: ownIsHome, home: true)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: center,
        ),
        Expanded(child: team(right, own: !ownIsHome, home: false)),
      ],
    );
  }
}
