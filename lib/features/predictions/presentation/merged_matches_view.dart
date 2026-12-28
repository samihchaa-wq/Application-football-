import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/utils/server_clock.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/features/matches/domain/calendar_ligne.dart';
import 'package:petit_filet/core/widgets/match_address_sheet.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/match_live/data/match_live_notification_repository.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_notification_bell.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/club_events_repository.dart';
import 'package:petit_filet/features/matches/domain/club_event.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/calendar_entry_form_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/matches/presentation/widgets/club_start_guide.dart';
import 'package:petit_filet/features/matches/presentation/widgets/admin_match_options_button.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_feed_event_card.dart';
import 'package:petit_filet/features/matches/presentation/widgets/historical_match_card.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/match_history_card.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'merged_matches_nuit.dart';

double? _persistedMergedMatchesScrollOffset;

class MergedMatchesView extends ConsumerStatefulWidget {
  const MergedMatchesView({super.key, this.focusMatchId});

  /// Match à amener en haut de l'écran à l'ouverture, par exemple depuis une
  /// notification de disponibilité. Sans lui, ou s'il ne figure pas dans le
  /// calendrier, c'est le dernier match joué pendant 48 h après son coup
  /// d'envoi (le vote de l’Homme du match, clos 24 h après le coup d'envoi, puis
  /// 24 h pour en voir le résultat) ; ensuite, le prochain match.
  final String? focusMatchId;

  @override
  ConsumerState<MergedMatchesView> createState() => _MergedMatchesViewState();
}

class _MergedMatchesViewState extends ConsumerState<MergedMatchesView> {
  final GlobalKey _focusMatchKey = GlobalKey();
  late final ScrollController _scrollController;
  String? _lastFocusSignature;

  /// Carte visée par le dernier affichage. Le positionnement s'arrête si elle
  /// change en cours de route, au lieu de suivre la clé de focus vers une
  /// autre carte.
  String? _builtFocusKey;
  String? _positioningFocusKey;

  /// Faux jusqu'au premier positionnement : la liste reste masquée le temps
  /// de se placer sur le bon match, au lieu de montrer le haut de la liste
  /// puis de défiler sous les yeux.
  bool _revealed = false;
  Timer? _revealFallback;

  void _reveal() {
    if (_revealed || !mounted) return;
    setState(() => _revealed = true);
  }

  /// Liste qui contient la carte visée, et place de la carte dans cette liste.
  final GlobalKey _focusListKey = GlobalKey();
  double _focusOffsetInList = 0;

  /// Les hauteurs des cartes, mesurées une fois par largeur.
  CalendarMesuresNuit? _mesuresNuit;

  /// Et pour une seule carte, quand il y en a plusieurs par ligne.
  CalendarMesuresNuit? _mesuresCarte;

  /// Une police chargée après coup (un émoji dans une adresse) peut faire
  /// passer un texte à la ligne : les hauteurs sont à refaire.
  void _remeasureRows() => setState(() {
        _mesuresNuit = null;
        _mesuresCarte = null;
      });

  bool _userScrollInterrupted = false;

  /// Vrai dès que la personne fait défiler elle-même. Une mise à jour des
  /// données ne la ramène plus alors sur le match mis en avant ; seule une
  /// vraie demande (retour sur l'onglet, notification) le fait.
  bool _userHasScrolled = false;
  String? _lastRequestToken;

  /// Moment où la liste a été placée sur le match mis en avant.
  DateTime? _positionedAt;

  /// Juste après l'ouverture, une carte peut encore grandir (bloc Présent /
  /// Absent chargé après coup) et repousser le match mis en avant sous le bas
  /// de l'écran. Pendant quelques secondes, et tant que la personne n'a pas
  /// fait défiler, on se recale dessus.
  bool _handleScrollMetrics(ScrollMetricsNotification notification) {
    final placedAt = _positionedAt;
    if (placedAt == null ||
        _userHasScrolled ||
        DateTime.now().difference(placedAt) > const Duration(seconds: 5)) {
      return false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _focusMatchKey.currentContext;
      if (!mounted || _userHasScrolled || ctx == null || !ctx.mounted) return;
      _showFocusCard(ctx);
    });
    return false;
  }

  /// Vrai pendant un placement fait par l'application.
  bool _placing = false;

  void _place(VoidCallback move) {
    _placing = true;
    move();
    _placing = false;
  }

  void _showFocusCard(BuildContext card) => _place(
        () => Scrollable.ensureVisible(
          card,
          alignment: 0,
          alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
          duration: Duration.zero,
        ),
      );

  bool _handleScrollNotification(ScrollNotification notification) {
    // Doigt, molette, clavier ou clic dans la barre de défilement : tout ce
    // qui n'est pas un placement fait par l'application vient de la personne.
    if (!_placing && notification is ScrollUpdateNotification) {
      _userScrollInterrupted = true;
      _userHasScrolled = true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController(
      initialScrollOffset: _persistedMergedMatchesScrollOffset ?? 0,
    );
    Future.microtask(
      () => ref.read(matchesControllerProvider.notifier).load(allSeasons: true),
    );
    PaintingBinding.instance.systemFonts.addListener(_remeasureRows);
    // Filet de sécurité : la liste s'affiche quoi qu'il arrive.
    _revealFallback = Timer(const Duration(seconds: 3), _reveal);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_remeasureRows);
    _revealFallback?.cancel();
    if (_scrollController.hasClients) {
      _persistedMergedMatchesScrollOffset = _scrollController.offset;
    }
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openCreateMatch() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CalendarEntryFormPage()),
    );
    if (!mounted || changed != true) return;
    await _refresh();
  }

  Future<void> _refresh() async {
    final state = ref.read(matchesControllerProvider);
    ref.invalidate(clubEventsProvider);
    ref.invalidate(allHistoricalMatchesProvider);
    await ref
        .read(matchesControllerProvider.notifier)
        .load(seasonId: state.selectedSeasonId, allSeasons: true);
  }

  void _focusRelevantMatch({
    required String? focusKey,
    required bool cardIsReady,
    required String requestToken,
    required int dataVersion,
  }) {
    if (focusKey == null || !cardIsReady) return;

    // Des matchs ajoutés au-dessus (historique relu depuis le serveur, par
    // exemple) décalent la liste : on se recale sur la même carte, sauf si la
    // personne a déjà fait défiler.
    final explicitRequest = requestToken != _lastRequestToken;
    if (!explicitRequest && _userHasScrolled) return;
    final signature = '$focusKey:$requestToken:$dataVersion';
    if (_lastFocusSignature == signature) return;
    _lastRequestToken = requestToken;
    if (explicitRequest) _userHasScrolled = false;
    _lastFocusSignature = signature;
    _positioningFocusKey = focusKey;
    _userScrollInterrupted = false;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _positionRelevantMatch(signature);
    });
  }

  Future<void> _positionRelevantMatch(
    String signature, {
    int attempt = 0,
  }) async {
    // Un positionnement plus récent a pris le relais (par exemple quand les
    // matchs de la saison arrivent après l'historique) : c'est lui qui
    // montrera la liste, une fois placé.
    if (!mounted || _lastFocusSignature != signature) return;
    if (_userScrollInterrupted) {
      _reveal();
      return;
    }

    // Le saut ne sert qu'à faire construire une carte encore hors de portée.
    // Quand elle est déjà là, il faisait dépasser le bon match avant de
    // revenir dessus.
    final list = _focusListKey.currentContext?.findRenderObject();
    if (_focusMatchKey.currentContext == null &&
        _scrollController.hasClients &&
        list is RenderSliver) {
      final position = _scrollController.position;
      final target =
          list.constraints.precedingScrollExtent + _focusOffsetInList;
      _place(
        () => position.jumpTo(target.clamp(0.0, position.maxScrollExtent)),
      );
    }

    final targetContext = _focusMatchKey.currentContext;
    if (targetContext == null) {
      if (attempt >= 20) {
        _lastFocusSignature = null;
        _reveal();
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted || _lastFocusSignature != signature) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _positionRelevantMatch(signature, attempt: attempt + 1);
      });
      return;
    }

    for (var i = 0; i < 6; i += 1) {
      if (!mounted ||
          _lastFocusSignature != signature ||
          _builtFocusKey != _positioningFocusKey) {
        return;
      }
      if (_userScrollInterrupted) {
        _reveal();
        return;
      }
      final ctx = _focusMatchKey.currentContext;
      if (ctx == null || !ctx.mounted) return;
      _showFocusCard(ctx);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    // Placée et stable : la liste peut apparaître.
    if (mounted && _lastFocusSignature == signature) {
      _positionedAt = DateTime.now();
      _reveal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(matchesControllerProvider);
    final isAdmin = ref.watch(isAdminViewProvider);
    final eventsAsync = ref.watch(clubEventsProvider);
    final historyAsync = ref.watch(allHistoricalMatchesProvider);
    final events = eventsAsync.valueOrNull ?? const <ClubEvent>[];
    final historicalMatches =
        historyAsync.valueOrNull ?? const <HistoricalMatchResult>[];
    final now = ServerClock.now();

    final entries = <_FeedEntry>[];
    for (final match in state.matches) {
      switch (match.phase(now: now)) {
        case MatchDisplayPhase.upcoming:
          entries.add(_FeedEntry.match(match, _FeedKind.upcomingMatch));
        case MatchDisplayPhase.next:
          entries.add(_FeedEntry.match(match, _FeedKind.nextMatch));
        case MatchDisplayPhase.live:
          entries.add(_FeedEntry.match(match, _FeedKind.liveMatch));
        case MatchDisplayPhase.awaitingValidation:
          entries.add(
            _FeedEntry.match(match, _FeedKind.awaitingValidationMatch),
          );
        case MatchDisplayPhase.past:
          entries.add(_FeedEntry.match(match, _FeedKind.pastMatch));
        case MatchDisplayPhase.cancelled:
          entries.add(
            _FeedEntry.match(
              match,
              match.kickoffAt.isAfter(now)
                  ? _FeedKind.upcomingMatch
                  : _FeedKind.pastMatch,
            ),
          );
      }
    }
    // Même règle que l'accueil : le guide lance un club, il n'a plus rien à
    // dire dès le premier match joué, même entre deux saisons.
    final hasPlayed = entries.any(
      (entry) =>
          entry.kind == _FeedKind.awaitingValidationMatch ||
          (entry.kind == _FeedKind.pastMatch && !entry.match!.isCancelled),
    );
    final hasMatches = state.matches.any((match) => !match.isCancelled);
    entries.addAll(events.map((event) => _FeedEntry.event(event, now: now)));
    entries.addAll(historicalMatches.map(_FeedEntry.historical));

    entries.sort(_compareFeedEntries);

    final requestedIndex = widget.focusMatchId == null
        ? -1
        : entries.indexWhere((entry) => entry.match?.id == widget.focusMatchId);
    int? focusIndex = requestedIndex >= 0 ? requestedIndex : null;
    if (focusIndex == null) {
      for (var i = 0; i < entries.length; i += 1) {
        if (entries[i].date.isAfter(now)) break;
        focusIndex = i;
      }
    }
    if (focusIndex == null && entries.isNotEmpty) {
      focusIndex = 0;
    }

    // Par défaut, le dernier match joué reste en haut pendant 48 h après son
    // coup d'envoi, puis le prochain match prend sa place. La règle se calcule
    // sur place, sans attendre le serveur : l'écran se positionne dès que les
    // matchs sont là.
    if (requestedIndex < 0) {
      final lastPlayedIndex = _lastPlayedMatchIndex(entries, now);
      final nextIndex = _nextMatchIndex(entries, now);
      if (lastPlayedIndex != null &&
          nextIndex != null &&
          _lastPlayedMatchIsStale(entries[lastPlayedIndex].match!, now)) {
        focusIndex = nextIndex;
      }
    }

    final focusKey = focusIndex == null ? null : _entryKey(entries[focusIndex]);
    _builtFocusKey = focusKey;
    final focusRequest = ref.watch(matchesFocusRequestProvider);
    // Toutes les sources du calendrier doivent être là avant de se placer :
    // une source arrivée après coup déplacerait la liste sous les yeux.
    // `includesAllSeasons` : vrai une fois les matchs lus, même s'il n'y en a
    // aucun (club qui n'a encore entré que son passé).
    final dataComplete = !state.isLoading &&
        (state.matches.isNotEmpty || state.includesAllSeasons) &&
        (eventsAsync.hasValue || eventsAsync.hasError) &&
        (historyAsync.hasValue || historyAsync.hasError);
    final focusCardIsReady = focusKey != null && dataComplete;

    _focusRelevantMatch(
      focusKey: focusKey,
      cardIsReady: focusCardIsReady,
      requestToken: '$focusRequest',
      dataVersion: entries.length,
    );

    const cacheExtent = 1800.0;

    // À l'ouverture, rien n'est montré tant que la liste n'est pas placée sur
    // le bon match : seulement l'indicateur de chargement. Une erreur ou un
    // calendrier vide s'affichent tout de suite.
    // Un club neuf n'a aucun match : `dataComplete` ne sera jamais vrai, mais
    // le message « Aucun match » doit quand même apparaître.
    final sourcesSettled = !state.isLoading &&
        (eventsAsync.hasValue || eventsAsync.hasError) &&
        (historyAsync.hasValue || historyAsync.hasError);
    final nothingToPlace =
        state.error != null || (sourcesSettled && entries.isEmpty);
    final hideUntilPositioned = !_revealed && !nothingToPlace;

    return Stack(
      children: [
        AnimatedOpacity(
          opacity: hideUntilPositioned ? 0 : 1,
          duration: const Duration(milliseconds: 120),
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _handleScrollMetrics,
              child: NotificationListener<ScrollNotification>(
                onNotification: _handleScrollNotification,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Sur grand écran, les cartes gardent une largeur de lecture
                    // au lieu d'écarter les deux équipes de 1 000 px : il y en a alors
                    // plusieurs par ligne.
                    // La marge est mise dans la liste, pas autour : la molette
                    // fait défiler même pointée sur les côtés.
                    final inset =
                        ((constraints.maxWidth - NuitPlace.maximum(context)) /
                                2)
                            .clamp(0.0, double.infinity);
                    final cardWidth =
                        constraints.maxWidth - 2 * (inset + NuitMesures.espace);
                    final echelle = MediaQuery.textScalerOf(context);
                    if (_mesuresNuit?.largeur != cardWidth ||
                        _mesuresNuit?.echelle != echelle) {
                      _mesuresNuit = CalendarMesuresNuit(
                        largeur: cardWidth,
                        echelle: echelle,
                      );
                    }
                    return CustomScrollView(
                      controller: _scrollController,
                      scrollCacheExtent: const ScrollCacheExtent.pixels(
                        cacheExtent,
                      ),
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.symmetric(horizontal: inset),
                          sliver: SliverMainAxisGroup(
                            slivers: [
                              if (isAdmin &&
                                  !hasPlayed &&
                                  !state.isLoading &&
                                  state.error == null)
                                SliverPadding(
                                  // Marge au-dessus : le guide ne doit pas coller
                                  // (ni passer sous) le bouton « Nouvel événement ».
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: NuitMesures.espace),
                                  sliver: SliverToBoxAdapter(
                                    child: ClubStartGuide(
                                      hasMatches: hasMatches,
                                      onCreateMatch: _openCreateMatch,
                                    ),
                                  ),
                                ),
                              if (state.isLoading ||
                                  state.error != null ||
                                  entries.isEmpty)
                                SliverToBoxAdapter(child: _sansMatchNuit(state))
                              // Une liste encore cachée et incomplète serait
                              // construite pour rien.
                              else if (_revealed || dataComplete)
                                ..._moisNuit(
                                  context,
                                  entrees: entries,
                                  focusKey: focusKey,
                                  isAdmin: isAdmin,
                                ),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 40),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        // Positionnement très bref : rien à afficher par-dessus.
        if (hideUntilPositioned)
          const Positioned.fill(child: IgnorePointer(child: SizedBox.expand())),
      ],
    );
  }

  Widget _sansMatchNuit(MatchesState state) => state.isLoading
      ? const NuitSeule.attend()
      : state.error != null
          ? NuitSeule(
              icone: NuitIcones.wifiOff,
              titre: 'Matchs indisponibles',
              texte: state.error,
              bouton: NuitBouton.noir('Réessayer', onTap: _refresh),
            )
          : const NuitSeule(
              icone: NuitIcones.ballon,
              titre: 'Aucun match',
              texte: 'Le premier match apparaîtra ici dès qu’il sera créé.',
            );
}

/// Durée pendant laquelle le dernier match joué reste en haut du calendrier
/// après son coup d'envoi. Le vote de l’Homme du match se ferme 24 h après la
/// validation du résultat (`private.match_motm_closes_at`) ; le résultat reste
/// ensuite en vue.
const lastMatchFocusDuration = Duration(hours: 48);

int? _lastPlayedMatchIndex(List<_FeedEntry> entries, DateTime now) {
  int? index;
  for (var i = 0; i < entries.length; i += 1) {
    final match = entries[i].match;
    if (entries[i].date.isAfter(now)) break;
    if (match != null && match.phase(now: now) != MatchDisplayPhase.cancelled) {
      index = i;
    }
  }
  return index;
}

int? _nextMatchIndex(List<_FeedEntry> entries, DateTime now) {
  int? fallback;
  for (var i = 0; i < entries.length; i += 1) {
    final match = entries[i].match;
    if (match == null || !entries[i].date.isAfter(now)) continue;
    if (match.phase(now: now) != MatchDisplayPhase.cancelled) return i;
    fallback ??= i;
  }
  return fallback;
}

/// Vrai quand le dernier match joué doit céder la place au prochain.
bool _lastPlayedMatchIsStale(MatchModel match, DateTime now) =>
    now.isAfter(match.kickoffAt.add(lastMatchFocusDuration));

String _entryKey(_FeedEntry entry) {
  if (entry.match != null) return 'match:${entry.match!.id}';
  if (entry.event != null) return 'event:${entry.event!.id}';
  if (entry.historical != null) return 'historical:${entry.historical!.id}';
  return 'unknown';
}

/// Liste dont chaque hauteur est connue d'avance : la barre de défilement est
/// juste, et rien n'est construit pour savoir où se trouve un match.
class _KnownHeightsDelegate extends SliverChildBuilderDelegate {
  _KnownHeightsDelegate(super.builder, this.heights)
      : super(childCount: heights.length);

  final List<double> heights;

  @override
  double estimateMaxScrollOffset(
    int firstIndex,
    int lastIndex,
    double leadingScrollOffset,
    double trailingScrollOffset,
  ) =>
      heights.fold(0, (total, height) => total + height);
}

/// Hauteur approchée d'une carte à venir, pour aller chercher un match plus
/// loin dans la liste.
const double _upcomingCardHeight = 160;

Widget _buildEntryCard(_FeedEntry entry, bool isAdmin) {
  switch (entry.kind) {
    case _FeedKind.upcomingMatch:
      return _UpcomingMatchCard(match: entry.match!, isAdmin: isAdmin);
    case _FeedKind.nextMatch:
      return _UpcomingMatchCard(match: entry.match!, isAdmin: isAdmin);
    case _FeedKind.liveMatch:
      final match = entry.match!;
      return _UpcomingMatchCard(
        match: match,
        isAdmin: isAdmin,
        phase: entry.kind,
        route:
            '/matches/${match.id}/lineup?section=${match.isInternal ? 'composition' : 'live'}',
      );
    case _FeedKind.awaitingValidationMatch:
      final match = entry.match!;
      final section = match.liveState == null
          ? 'info'
          : match.isInternal
              ? 'composition'
              : 'live';
      return _UpcomingMatchCard(
        match: match,
        isAdmin: isAdmin,
        phase: entry.kind,
        route: '/matches/${match.id}/lineup?section=$section',
      );
    case _FeedKind.pastMatch:
      final match = entry.match!;
      return MatchHistoryCard(
        match: match,
        boutons: [
          if (isAdmin && AdminMatchOptionsButton.hasOptions(match))
            _crayon(match),
        ],
      );
    case _FeedKind.historicalMatch:
      return HistoricalMatchCard(match: entry.historical!);
    case _FeedKind.pastEvent:
    case _FeedKind.event:
      return CalendarFeedEventCard(event: entry.event!, isAdmin: isAdmin);
  }
}

class _UpcomingMatchCard extends ConsumerWidget {
  const _UpcomingMatchCard({
    required this.match,
    required this.isAdmin,
    this.route,
    this.phase = _FeedKind.upcomingMatch,
  });

  final _FeedKind phase;

  /// Page à ouvrir au toucher (sinon la fiche d'avant-match).
  final String? route;

  final MatchModel match;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opponent = match.opponentName ?? 'Adversaire';
    final now = ServerClock.now();
    final availability = ref.watch(myMatchAvailabilityProvider(match.id));
    final serverAvailability = availability.valueOrNull;
    final fallbackOpensAt = matchFeaturesOpenAt(match.kickoffAt);
    final availabilityIsOpen = !match.isCancelled &&
        now.isBefore(match.kickoffAt) &&
        (serverAvailability?.canRespond == true ||
            (serverAvailability == null && !now.isBefore(fallbackOpensAt)));
    final detailsRoute = route ??
        (availabilityIsOpen
            ? '/matches/${match.id}/lineup?section=info'
            : '/matches/${match.id}/lineup?section=info&infoOnly=true');
    final canHaveGoalAlerts = ClubRules.liveGoalAlertsAvailable &&
        !match.isInternal &&
        !match.isCancelled &&
        !match.isFinished &&
        !match.isLiveSessionFinished;
    final goalAlertStatus = canHaveGoalAlerts
        ? ref.watch(matchLiveNotificationStatusProvider(match.id)).valueOrNull
        : null;
    final showGoalBell = goalAlertStatus?.eligible == true;
    final bell = showGoalBell
        ? SizedBox.square(
            dimension: 40,
            child: MatchLiveNotificationBell(
              matchId: match.id,
              subscribed: goalAlertStatus!.subscribed,
            ),
          )
        : null;
    final ligne = CalendarLigne(
      when: match.kickoffAt,
      title: match.isInternal ? 'Match entre nous' : opponent,
      homeName: match.isInternal
          ? null
          : (match.isHome ? ClubIdentity.name : opponent),
      awayName: match.isInternal
          ? null
          : (match.isHome ? opponent : ClubIdentity.name),
      strikeTitle: match.isCancelled,
      address: match.address,
      onAddressTap: match.address?.trim().isNotEmpty == true
          ? () => showMatchAddressSheet(context, match.address!.trim())
          : null,
      onTap: match.isCancelled ? null : () => context.push(detailsRoute),
    );

    final genre = CalendarGenreNuit.duMatch(
      match.matchType,
      annule: match.isCancelled,
    );
    final suivi = ref.watch(sportsManagementEnabledProvider);
    final indisponible = suivi &&
        !match.isCancelled &&
        serverAvailability != null &&
        serverAvailability.isUnavailablePeriod &&
        now.isBefore(match.kickoffAt);
    // Le même réglage que la cloche elle-même : sans le Live, elle s'efface.
    final cloche = showGoalBell &&
        ref.watch(clubModuleEnabledProvider(ClubModule.liveMode));
    return CalendarCarteNuit(
      ligne: ligne,
      genre: genre,
      type: match.isInternal ? '' : match.calendarTypeLabel,
      nousAGauche: match.isInternal || match.isHome,
      action: switch (phase) {
        _FeedKind.liveMatch =>
          NuitBouton.rouge('En direct', onTap: ligne.onTap),
        _FeedKind.awaitingValidationMatch when isAdmin => NuitBouton.rouge(
            'Saisir le résultat',
            // Entre nous, il n'y a pas de compte rendu : le match s'ouvre.
            onTap: match.isInternal
                ? ligne.onTap
                : () => context.push('/matches/${match.id}/finalize'),
          ),
        _FeedKind.awaitingValidationMatch => CalendarNoteNuit(
            NuitIcones.sablier,
            'Résultat en attente',
            fond: genre.pied,
          ),
        _ when indisponible => CalendarNoteNuit(
            NuitIcones.absence,
            'Indisponibilité déclarée',
            fond: genre.pied,
          ),
        // Lu, et rien à répondre : aucune place vide.
        _
            when !suivi ||
                (availability.hasValue && serverAvailability == null) =>
          null,
        _ when availabilityIsOpen => _ReponseNuit(match.id),
        _ => null,
      },
      boutons: [
        if (cloche)
          CalendarBoutonNuit(
            NuitIcones.notifications,
            allume: goalAlertStatus!.subscribed,
            dessous: bell,
          ),
        if (isAdmin && AdminMatchOptionsButton.hasOptions(match))
          _crayon(match),
      ],
    );
  }
}

/// Présent, Absent, à la hauteur du calendrier.
class _ReponseNuit extends StatelessWidget {
  const _ReponseNuit(this.matchId);

  final String matchId;

  @override
  Widget build(BuildContext context) {
    final boutons = MatchAvailabilitySelector(
      matchId: matchId,
      embeddedOnDark: true,
      compact: true,
    );
    // Texte agrandi : la hauteur suit les mots.
    return MediaQuery.textScalerOf(context).scale(1) > 1.2
        ? boutons
        : SizedBox(height: 50, child: boutons);
  }
}

enum _FeedKind {
  upcomingMatch,
  nextMatch,
  liveMatch,
  awaitingValidationMatch,
  pastMatch,
  historicalMatch,
  pastEvent,
  event,
}

class _FeedEntry {
  const _FeedEntry._({
    required this.kind,
    required this.date,
    this.match,
    this.event,
    this.historical,
  });

  final _FeedKind kind;
  final DateTime date;
  final MatchModel? match;
  final ClubEvent? event;
  final HistoricalMatchResult? historical;

  factory _FeedEntry.match(MatchModel match, _FeedKind kind) =>
      _FeedEntry._(kind: kind, date: match.kickoffAt, match: match);

  factory _FeedEntry.event(ClubEvent event, {required DateTime now}) =>
      _FeedEntry._(
        kind:
            event.startsAt.isAfter(now) ? _FeedKind.event : _FeedKind.pastEvent,
        date: event.startsAt,
        event: event,
      );

  factory _FeedEntry.historical(HistoricalMatchResult historical) =>
      _FeedEntry._(
        kind: _FeedKind.historicalMatch,
        date: historical.date,
        historical: historical,
      );
}

enum _FeedSectionKind { finished, toComplete, upcoming }

class _FeedSection {
  _FeedSection();

  static String titleOf(_FeedSectionKind kind, {required bool isAdmin}) {
    switch (kind) {
      case _FeedSectionKind.finished:
        return 'Terminés';
      case _FeedSectionKind.toComplete:
        return isAdmin ? 'Résultat à saisir' : 'Résultat en attente';
      case _FeedSectionKind.upcoming:
        return 'À venir';
    }
  }
}

String _seasonNameFor(DateTime date) {
  final startYear = date.month >= DateTime.july ? date.year : date.year - 1;
  return '$startYear-${startYear + 1}';
}

/// Tout ce qui est terminé précède tout ce qui est à venir, puis par date : un
/// match en attente de compte rendu, plus ancien qu'un match terminé, faisait
/// sinon apparaître « À venir » deux fois.
int _compareFeedEntries(_FeedEntry a, _FeedEntry b) {
  final bySection =
      _feedSectionKind(a.kind).index.compareTo(_feedSectionKind(b.kind).index);
  return bySection != 0 ? bySection : a.date.compareTo(b.date);
}

_FeedSectionKind _feedSectionKind(_FeedKind kind) {
  switch (kind) {
    case _FeedKind.pastMatch:
    case _FeedKind.historicalMatch:
    case _FeedKind.pastEvent:
      return _FeedSectionKind.finished;
    case _FeedKind.awaitingValidationMatch:
      return _FeedSectionKind.toComplete;
    case _FeedKind.upcomingMatch:
    case _FeedKind.nextMatch:
    case _FeedKind.liveMatch:
    case _FeedKind.event:
      return _FeedSectionKind.upcoming;
  }
}
