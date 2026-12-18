part of 'calendar_matches_view.dart';

class _CalendarToolbar extends StatelessWidget {
  const _CalendarToolbar({
    required this.displayMode,
    required this.onCreate,
    required this.seasons,
    required this.selectedSeasonName,
    required this.currentSeasonName,
    required this.monthCursor,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onSeasonChanged,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final _CalendarDisplayMode displayMode;
  final VoidCallback? onCreate;
  final List<Map<String, dynamic>> seasons;
  final String? selectedSeasonName;
  final String? currentSeasonName;
  final DateTime monthCursor;
  final bool canGoPrevious;
  final bool canGoNext;
  final ValueChanged<String?> onSeasonChanged;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // En liste, même largeur que les cartes du calendrier (760 px) :
        // le bouton « Nouvel événement » s'aligne sur leur bord droit.
        final maxContent =
            displayMode == _CalendarDisplayMode.month ? 1120.0 : 760.0;
        final outerInset = math.max(
          AppSpacing.screenGutter,
          (constraints.maxWidth - maxContent) / 2 + AppSpacing.screenGutter,
        );
        final compact = constraints.maxWidth < 720;

        // Les deux actions du calendrier forment un seul ensemble lisible,
        // sans deuxième rangée d'icônes flottantes sous l'en-tête.
        final hasActions = onCreate != null;
        // Les saisons arrivent triées de la plus récente à la plus ancienne :
        // la flèche gauche recule donc vers l'index suivant.
        final seasonNames = [
          for (final season in seasons) season['name'].toString(),
        ];
        final selectedName = selectedSeasonName;
        final seasonIndex =
            selectedName == null ? -1 : seasonNames.indexOf(selectedName);
        final seasonSelector = selectedName == null || seasonIndex < 0
            ? null
            : _StepNavigator(
                label: selectedName == currentSeasonName
                    ? '$selectedName — actuelle'
                    : selectedName,
                previousTooltip: 'Saison précédente',
                nextTooltip: 'Saison suivante',
                onPrevious: seasonIndex < seasonNames.length - 1
                    ? () => onSeasonChanged(seasonNames[seasonIndex + 1])
                    : null,
                onNext: seasonIndex > 0
                    ? () => onSeasonChanged(seasonNames[seasonIndex - 1])
                    : null,
              );

        final monthNavigator = _StepNavigator(
          label: _monthLabel(monthCursor),
          previousTooltip: 'Mois précédent',
          nextTooltip: 'Mois suivant',
          onPrevious: canGoPrevious ? onPreviousMonth : null,
          onNext: canGoNext ? onNextMonth : null,
        );

        return Padding(
          padding: EdgeInsets.fromLTRB(
            outerInset,
            AppSpacing.contentGap,
            outerInset,
            AppSpacing.microGap,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasActions)
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: math.min(
                      440.0,
                      constraints.maxWidth - 2 * outerInset,
                    ),
                    child: CalendarActionsBar(
                      onCreate: onCreate,
                    ),
                  ),
                ),
              if (displayMode == _CalendarDisplayMode.month) ...[
                const SizedBox(height: AppSpacing.contentGap),
                if (compact) ...[
                  if (seasonSelector != null) seasonSelector,
                  const SizedBox(height: AppSpacing.microGap),
                  monthNavigator,
                ] else
                  Row(
                    children: [
                      if (seasonSelector != null)
                        SizedBox(width: 300, child: seasonSelector),
                      const Spacer(),
                      SizedBox(width: 320, child: monthNavigator),
                    ],
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Sélecteur « ‹ libellé › » partagé par le choix de la saison et du mois.
/// Une flèche passée à `null` est affichée désactivée.
class _StepNavigator extends StatelessWidget {
  const _StepNavigator({
    required this.label,
    required this.previousTooltip,
    required this.nextTooltip,
    required this.onPrevious,
    required this.onNext,
  });

  final String label;
  final String previousTooltip;
  final String nextTooltip;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.outline.withValues(alpha: .28)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: previousTooltip,
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_outlined),
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w400),
            ),
          ),
          IconButton(
            tooltip: nextTooltip,
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_outlined),
          ),
        ],
      ),
    );
  }
}

class _ModernMonthView extends ConsumerWidget {
  const _ModernMonthView({
    required this.month,
    required this.seasonName,
    required this.matches,
    required this.events,
    required this.onRefresh,
    this.onJumpToMonth,
  });

  final DateTime month;
  final String seasonName;
  final List<MatchModel> matches;
  final List<ClubEvent> events;
  final Future<void> Function() onRefresh;

  /// Saute à un autre mois : proposé quand le mois affiché est vide.
  final ValueChanged<DateTime>? onJumpToMonth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminViewProvider);
    final historical = ref.watch(allHistoricalMatchesProvider).valueOrNull ??
        const <HistoricalMatchResult>[];
    final entries = <_ModernMonthEntry>[
      for (final match in matches)
        if (_sameMonth(match.kickoffAt, month)) _ModernMonthEntry.match(match),
      for (final archived in historical)
        if (archived.seasonName == seasonName &&
            _sameMonth(archived.date, month))
          _ModernMonthEntry.historical(archived),
      for (final event in events)
        if (_sameMonth(event.startsAt, month)) _ModernMonthEntry.event(event),
    ]..sort((a, b) => a.date.compareTo(b.date));

    if (entries.isEmpty) {
      // Un mois vide ne doit pas être une impasse : on propose le rendez-vous
      // le plus proche de la saison (le prochain d'abord, sinon le dernier).
      final target = _nearestMonthWithEntries(historical);
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: 360,
              child: _MonthEmptyState(
                title: 'Aucun rendez-vous en ${_monthLabel(month)}',
                action: target == null || onJumpToMonth == null
                    ? null
                    : OutlinedButton.icon(
                        onPressed: () => onJumpToMonth!(target.$1),
                        icon: Icon(
                          target.$2
                              ? Icons.arrow_forward_outlined
                              : Icons.arrow_back_outlined,
                        ),
                        label: Text(
                          target.$2
                              ? 'Prochain rendez-vous : ${_monthLabel(target.$1)}'
                              : 'Dernier rendez-vous : ${_monthLabel(target.$1)}',
                        ),
                      ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenGutter,
          AppSpacing.contentGap,
          AppSpacing.screenGutter,
          32,
        ),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          final match = entry.match;
          final adminActions = match != null &&
                  isAdmin &&
                  AdminMatchOptionsButton.hasOptions(match)
              ? AdminMatchOptionsButton(match: match, icon: Icons.edit_outlined)
              : null;
          return Padding(
            padding: const EdgeInsets.only(
              bottom: CalendarCardSpacing.betweenCards,
            ),
            child: match != null
                ? match.isFinished
                    ? MatchHistoryCard(
                        match: match,
                        adminActions: adminActions,
                      )
                    : MonthlyMatchCard(
                        match: match,
                        adminActions: adminActions,
                      )
                : entry.historical != null
                    ? HistoricalMatchCard(match: entry.historical!)
                    : ClubEventCard(event: entry.event!, isAdmin: isAdmin),
          );
        },
      ),
    );
  }

  /// (mois, estDansLeFutur) du rendez-vous de la saison le plus proche du mois
  /// affiché : le premier après lui, sinon le dernier avant lui.
  (DateTime, bool)? _nearestMonthWithEntries(
    List<HistoricalMatchResult> historical,
  ) {
    final dates = <DateTime>[
      for (final match in matches) match.kickoffAt,
      for (final archived in historical)
        if (archived.seasonName == seasonName) archived.date,
      for (final event in events) event.startsAt,
    ];
    DateTime? next;
    DateTime? previous;
    for (final date in dates) {
      final monthStart = DateTime(date.year, date.month);
      if (monthStart.isAfter(month)) {
        if (next == null || monthStart.isBefore(next)) next = monthStart;
      } else if (monthStart.isBefore(month)) {
        if (previous == null || monthStart.isAfter(previous)) {
          previous = monthStart;
        }
      }
    }
    if (next != null) return (next, true);
    if (previous != null) return (previous, false);
    return null;
  }
}

class _ModernMonthEntry {
  const _ModernMonthEntry._({
    this.match,
    this.historical,
    this.event,
    required this.date,
  });

  final MatchModel? match;
  final HistoricalMatchResult? historical;
  final ClubEvent? event;
  final DateTime date;

  factory _ModernMonthEntry.match(MatchModel match) =>
      _ModernMonthEntry._(match: match, date: match.kickoffAt);

  factory _ModernMonthEntry.historical(HistoricalMatchResult match) =>
      _ModernMonthEntry._(historical: match, date: match.date);

  factory _ModernMonthEntry.event(ClubEvent event) =>
      _ModernMonthEntry._(event: event, date: event.startsAt);
}

class _HistoricalMonthView extends StatelessWidget {
  const _HistoricalMonthView({
    required this.month,
    required this.seasonName,
    required this.future,
    required this.events,
    required this.onRefresh,
  });

  final DateTime month;
  final String seasonName;
  final Future<List<HistoricalMatchResult>> future;
  final List<ClubEvent> events;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<HistoricalMatchResult>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: PfProgressIndicator());
        }
        if (snapshot.hasError) {
          return RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.screenGutter),
              children: [
                PfEmptyState(
                  icon: Icons.history_toggle_off_outlined,
                  title: 'Historique indisponible',
                  message: humanizeError(snapshot.error!),
                  tone: PfEmptyTone.alert,
                ),
              ],
            ),
          );
        }

        final entries = <_HistoricalMonthEntry>[
          for (final match in snapshot.data ?? const <HistoricalMatchResult>[])
            if (_sameMonth(match.date, month))
              _HistoricalMonthEntry.match(match),
          for (final event in events)
            if (_sameMonth(event.startsAt, month))
              _HistoricalMonthEntry.event(event),
        ]..sort((a, b) => a.date.compareTo(b.date));

        if (entries.isEmpty) {
          return RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: 360,
                  child: _MonthEmptyState(
                    title: 'Aucun rendez-vous en ${_monthLabel(month)}',
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenGutter,
              AppSpacing.contentGap,
              AppSpacing.screenGutter,
              32,
            ),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              return Padding(
                padding: const EdgeInsets.only(
                  bottom: CalendarCardSpacing.betweenCards,
                ),
                child: entry.match != null
                    ? HistoricalMatchCard(match: entry.match!)
                    : ClubEventCard(event: entry.event!),
              );
            },
          ),
        );
      },
    );
  }
}

class _HistoricalMonthEntry {
  const _HistoricalMonthEntry._({this.match, this.event, required this.date});

  final HistoricalMatchResult? match;
  final ClubEvent? event;
  final DateTime date;

  factory _HistoricalMonthEntry.match(HistoricalMatchResult match) =>
      _HistoricalMonthEntry._(match: match, date: match.date);

  factory _HistoricalMonthEntry.event(ClubEvent event) =>
      _HistoricalMonthEntry._(event: event, date: event.startsAt);
}

class ClubEventCard extends ConsumerWidget {
  const ClubEventCard({super.key, required this.event, this.isAdmin = false});

  final ClubEvent event;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> edit() async {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => CalendarEntryFormPage(event: event)),
      );
      if (changed == true) ref.invalidate(clubEventsProvider);
    }

    final editButton = isAdmin
        ? IconButton(
            tooltip: 'Modifier l’événement',
            onPressed: edit,
            color: CalendarCardPalette.eventBorder,
            icon: const Icon(Icons.edit_outlined),
          )
        : null;

    return Card(
      color: CalendarCardPalette.eventSurface,
      shape: PfCardBorder(
          radius: AppTheme.radiusMd,
          borderColor: CalendarCardPalette.eventBorder,
          borderWidth: 1.2,
          flat: true),
      clipBehavior: Clip.antiAlias,
      child: CalendarCardSections(
        header: CalendarDateLine(
          kickoffAt: event.startsAt,
          label: 'Événement',
        ),
        body: CalendarCenteredTitle(event.title),
        // Le crayon est en bas avec le lieu : la ligne du haut garde toute
        // sa largeur, comme sur les cartes de match.
        footerVerticalPadding:
            editButton == null ? null : CalendarCardFooter.actionsBandPadding,
        footer: editButton == null && event.location.trim().isEmpty
            ? null
            : CalendarCardFooter(
                address: event.location.trim().isEmpty
                    ? null
                    : CalendarAddressLine(event.location),
                actions: editButton,
              ),
      ),
    );
  }
}

/// Carte d'un match à venir dans la vue « Par mois » du calendrier.
class MonthlyMatchCard extends ConsumerWidget {
  const MonthlyMatchCard({
    super.key,
    required this.match,
    required this.adminActions,
  });

  final MatchModel match;
  final Widget? adminActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = match.phase();
    final address = match.address?.trim();
    final opponent = match.opponentName ?? 'Adversaire';
    final homeName = match.isHome ? ClubIdentity.name : opponent;
    final awayName = match.isHome ? opponent : ClubIdentity.name;
    final surface = match.isCancelled
        ? CalendarCardPalette.cancelledSurface
        : CalendarCardPalette.matchSurface(match.matchType);
    final border = match.isCancelled
        ? CalendarCardPalette.cancelledBorder
        : CalendarCardPalette.matchBorder(match.matchType);
    final statusColor = switch (phase) {
      MatchDisplayPhase.live => AppTheme.error,
      MatchDisplayPhase.awaitingValidation => AppTheme.reward,
      MatchDisplayPhase.cancelled => AppTheme.error,
      MatchDisplayPhase.next => border,
      _ => border,
    };

    final canHaveGoalAlerts = ClubRules.liveGoalAlertsAvailable &&
        !match.isInternal &&
        !match.isCancelled &&
        !match.isFinished &&
        !match.isLiveSessionFinished;
    final goalAlertStatus = canHaveGoalAlerts
        ? ref.watch(matchLiveNotificationStatusProvider(match.id)).valueOrNull
        : null;
    final showGoalBell = goalAlertStatus?.eligible == true;
    final actionWidgets = <Widget>[
      if (showGoalBell)
        SizedBox.square(
          dimension: CalendarCardActionsOverlay.actionExtent,
          child: MatchLiveNotificationBell(
            matchId: match.id,
            subscribed: goalAlertStatus!.subscribed,
          ),
        ),
      if (adminActions != null)
        SizedBox.square(
          dimension: CalendarCardActionsOverlay.actionExtent,
          child: adminActions,
        ),
    ];
    final cardActions = actionWidgets.isEmpty
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: actionWidgets);

    return Card(
      color: surface,
      shape: PfCardBorder(
          radius: AppTheme.radiusMd,
          borderColor: border,
          borderWidth: 1.2,
          flat: true),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _onTap(context, phase),
        child: CalendarCardSections(
          header: CalendarDateLine(
            kickoffAt: match.kickoffAt,
            label: match.isInternal ? null : match.calendarTypeLabel,
          ),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (match.isInternal)
                const CalendarCenteredTitle('Match entre nous')
              else
                CalendarScoreline(
                  homeName: homeName,
                  awayName: awayName,
                  ownIsHome: match.isHome,
                  foreground: match.isCancelled
                      ? AppTheme.textFaint
                      : AppTheme.textPrimary,
                ),
              const SizedBox(height: CalendarCardSpacing.line),
              Text(
                match.statusLabel,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w400,
                    ),
              ),
            ],
          ),
          footerVerticalPadding: cardActions == null
              ? null
              : CalendarCardFooter.actionsBandPadding,
          footer: cardActions != null || (address != null && address.isNotEmpty)
              ? CalendarCardFooter(
                  address: address != null && address.isNotEmpty
                      ? CalendarAddressLine(
                          address,
                          onTap: () => showMatchAddressSheet(context, address),
                        )
                      : null,
                  actions: cardActions,
                )
              : null,
        ),
      ),
    );
  }

  VoidCallback? _onTap(BuildContext context, MatchDisplayPhase phase) {
    switch (phase) {
      case MatchDisplayPhase.past:
        return () => context.push('/matches/${match.id}');
      case MatchDisplayPhase.upcoming:
        return () => context.push(
              '/matches/${match.id}/lineup?section=info&infoOnly=true',
            );
      case MatchDisplayPhase.next:
        return () => context.push('/matches/${match.id}/lineup?section=info');
      case MatchDisplayPhase.live:
        return () => context.push(
              '/matches/${match.id}/lineup?section=${match.isInternal ? 'composition' : 'live'}',
            );
      case MatchDisplayPhase.awaitingValidation:
        final section = match.liveState == null
            ? 'info'
            : match.isInternal
                ? 'composition'
                : 'live';
        return () =>
            context.push('/matches/${match.id}/lineup?section=$section');
      case MatchDisplayPhase.cancelled:
        return null;
    }
  }
}

class _MonthEmptyState extends StatelessWidget {
  const _MonthEmptyState({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenGutter),
        child: PfEmptyState(
          icon: Icons.event_busy_outlined,
          title: title,
          action: action,
          compact: true,
        ),
      ),
    );
  }
}

Map<String, dynamic>? _seasonForMonth(
  List<Map<String, dynamic>> seasons,
  DateTime month,
) {
  for (final season in seasons) {
    final range = _seasonRange(season['name']?.toString());
    if (range == null) continue;
    final start = DateTime(range.$1, DateTime.july);
    final end = DateTime(range.$2, DateTime.june);
    if (!month.isBefore(start) && !month.isAfter(end)) return season;
  }
  return null;
}

(DateTime, DateTime)? _monthBounds(List<Map<String, dynamic>> seasons) {
  DateTime? earliest;
  DateTime? latest;
  for (final season in seasons) {
    final range = _seasonRange(season['name']?.toString());
    if (range == null) continue;
    final start = DateTime(range.$1, DateTime.july);
    final end = DateTime(range.$2, DateTime.june);
    if (earliest == null || start.isBefore(earliest)) earliest = start;
    if (latest == null || end.isAfter(latest)) latest = end;
  }
  if (earliest == null || latest == null) return null;
  return (earliest, latest);
}

DateTime _initialMonthForSeason(Map<String, dynamic> season) {
  final range = _seasonRange(season['name']?.toString());
  if (range == null) {
    return DateTime(ClubTime.now().year, ClubTime.now().month);
  }
  final start = DateTime(range.$1, DateTime.july);
  final end = DateTime(range.$2, DateTime.june);
  final now = DateTime(ClubTime.now().year, ClubTime.now().month);
  if (!now.isBefore(start) && !now.isAfter(end)) return now;
  return now.isBefore(start) ? start : end;
}

(int, int)? _seasonRange(String? seasonName) {
  if (seasonName == null) return null;
  final match = RegExp(r'^(\d{4})-(\d{4})$').firstMatch(seasonName);
  if (match == null) return null;
  final start = int.tryParse(match.group(1)!);
  final end = int.tryParse(match.group(2)!);
  if (start == null || end == null || end != start + 1) return null;
  return (start, end);
}

bool _sameMonth(DateTime value, DateTime month) =>
    value.year == month.year && value.month == month.month;

String _monthLabel(DateTime month) {
  const names = [
    'Janvier',
    'Février',
    'Mars',
    'Avril',
    'Mai',
    'Juin',
    'Juillet',
    'Août',
    'Septembre',
    'Octobre',
    'Novembre',
    'Décembre',
  ];
  return '${names[month.month - 1]} ${month.year}';
}
