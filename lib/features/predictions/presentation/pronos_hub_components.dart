part of 'pronos_hub_page.dart';

enum _LbCol { name, pronos, first, second, points }

const _leaderboardValueFlex = 10;
const _leaderboardPointsFlex = 12;

class _LeaderboardCard extends ConsumerStatefulWidget {
  const _LeaderboardCard({
    required this.entries,
    this.onRefresh,
    this.badgeSize,
    this.previousSeason = false,
  });

  final bool previousSeason;
  final List<LeaderboardEntry> entries;
  final Future<void> Function()? onRefresh;
  final double? badgeSize;

  /// Score affiché : les points de pronostic de match, affichés sur une base 100 (8,04 → 804).
  double points(LeaderboardEntry entry) => entry.matchPoints;

  @override
  ConsumerState<_LeaderboardCard> createState() => _LeaderboardCardState();
}

class _LeaderboardCardState extends ConsumerState<_LeaderboardCard> {
  _LbCol _sort = _LbCol.points;
  bool _desc = true;

  double _pronos(LeaderboardEntry e) => (e.matchPronos ?? 0).toDouble();
  double _first(LeaderboardEntry e) => e.matchBons.toDouble();
  double _second(LeaderboardEntry e) => e.matchExacts.toDouble();

  /// Valeur qui fait le classement dans la colonne actuellement triee. Le
  /// depart d'egalite du tri en est exclu, sinon aucune egalite ne serait
  /// jamais visible.
  double _sortedColumnValue(LeaderboardEntry e) => switch (_sort) {
        _LbCol.name => 0,
        _LbCol.pronos => _pronos(e),
        _LbCol.first => _first(e),
        _LbCol.second => _second(e),
        _LbCol.points => widget.points(e),
      };

  void _onSort(_LbCol col) {
    setState(() {
      if (_sort == col) {
        _desc = !_desc;
      } else {
        _sort = col;
        _desc = col != _LbCol.name;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) {
      return _MessageCard(
        title: widget.previousSeason
            ? 'Pas de pronostics la saison précédente'
            : 'Aucun point pour le moment',
        message: widget.previousSeason
            ? 'Aucun match noté sur la saison précédente.'
            : 'Le classement se remplit dès les premiers matchs notés.',
      );
    }

    final currentProfileId = ref.watch(
      authControllerProvider.select((state) => state.profile?.id),
    );
    final sorted = [...widget.entries]..sort((a, b) {
        int cmp;
        switch (_sort) {
          case _LbCol.name:
            cmp = compareNames(a.name, b.name);
          case _LbCol.pronos:
            cmp = _pronos(a).compareTo(_pronos(b));
          case _LbCol.first:
            cmp = _first(a).compareTo(_first(b));
          case _LbCol.second:
            cmp = _second(a).compareTo(_second(b));
          case _LbCol.points:
            cmp = widget.points(a).compareTo(widget.points(b));
        }
        // Départage : plus de points d'abord, puis nom.
        if (cmp == 0) cmp = widget.points(a).compareTo(widget.points(b));
        if (cmp == 0) {
          cmp = compareNames(b.name, a.name);
        }
        return _desc ? -cmp : cmp;
      });

    // Rang sportif sur la colonne triee : deux pronostiqueurs a egalite la
    // partagent. Trie par nom, la colonne n'est plus un classement mais une
    // simple position dans la liste, ou chaque ligne occupe une place propre.
    final ranks = _sort == _LbCol.name
        ? [for (var index = 0; index < sorted.length; index++) index + 1]
        : competitionRanks(sorted, _sortedColumnValue);

    // Titres de colonnes en blanc, comme le tableau des joueurs.
    final style = pfTableHeaderTextStyle(context);
    final inStatistics = BadgeDisplayScope.of(context);
    final requestedBadgeSize = widget.badgeSize ?? nameWithBadgesMinimumSize;
    final effectiveBadgeSize = requestedBadgeSize < nameWithBadgesMinimumSize
        ? nameWithBadgesMinimumSize
        : requestedBadgeSize;
    final pinnedWidth = inStatistics
        ? pfTablePinnedWidthForNames(
            context,
            sorted.map((entry) => capitalizePersonName(entry.name)),
            trailingWidth: effectiveBadgeSize,
            trailingGap: nameWithBadgesGap,
          )
        : pfTablePinnedWidth;

    final table = StickyHeaderTableCard(
      minWidth: 0,
      onRefresh: widget.onRefresh,
      pinnedWidth: pinnedWidth,
      pinnedHeader: Padding(
        padding: pfTablePinnedHeaderPadding,
        child: SortableHeaderCell(
          label: 'Joueur',
          align: TextAlign.center,
          active: _sort == _LbCol.name,
          descending: _desc,
          onTap: () => _onSort(_LbCol.name),
          style: style,
        ),
      ),
      scrollableHeader: Padding(
        padding: pfTableScrollableHeaderPadding,
        child: Row(
          children: [
            SortableHeaderCell(
              label: 'Prono',
              tooltip: 'Pronostics remplis sur des matchs terminés',
              flex: _leaderboardValueFlex,
              active: _sort == _LbCol.pronos,
              descending: _desc,
              onTap: () => _onSort(_LbCol.pronos),
              style: style,
            ),
            SortableHeaderCell(
              label: 'Bons',
              flex: _leaderboardValueFlex,
              active: _sort == _LbCol.first,
              descending: _desc,
              onTap: () => _onSort(_LbCol.first),
              style: style,
            ),
            SortableHeaderCell(
              label: 'Exacts',
              flex: _leaderboardValueFlex,
              active: _sort == _LbCol.second,
              descending: _desc,
              onTap: () => _onSort(_LbCol.second),
              style: style,
            ),
            SortableHeaderCell(
              label: 'Points',
              flex: _leaderboardPointsFlex,
              active: _sort == _LbCol.points,
              descending: _desc,
              onTap: () => _onSort(_LbCol.points),
              style: style,
            ),
          ],
        ),
      ),
      rows: [
        for (var index = 0; index < sorted.length; index++)
          _leaderboardRow(
            context,
            rank: ranks[index],
            profileId: sorted[index].profileId,
            name: sorted[index].name,
            pronosValue: sorted[index].matchPronos?.toString() ?? '–',
            firstValue: '${_first(sorted[index]).round()}',
            secondValue: '${_second(sorted[index]).round()}',
            points: AppFormats.points(widget.points(sorted[index])),
            isCurrentUser: currentProfileId != null &&
                sorted[index].profileId == currentProfileId,
            badgeSize: widget.badgeSize,
          ),
      ],
    );

    // Podium : les trois premiers aux points, quel que soit le tri choisi
    // dans le tableau. Il faut au moins trois pronostiqueurs avec des points.
    final byPoints = [...widget.entries]..sort((a, b) {
        final cmp = widget.points(b).compareTo(widget.points(a));
        return cmp != 0 ? cmp : compareNames(a.name, b.name);
      });
    final podium = byPoints.take(3).toList();
    if (podium.length < 3 || widget.points(podium.first) <= 0) return table;
    return Column(
      children: [
        _LeaderboardPodium(
          entries: podium,
          pointsLabel: (entry) => AppFormats.points(widget.points(entry)),
          currentProfileId: currentProfileId,
        ),
        const SizedBox(height: 8),
        Expanded(child: table),
      ],
    );
  }
}

/// Les trois premiers du classement, 1er au centre.
class _LeaderboardPodium extends StatelessWidget {
  const _LeaderboardPodium({
    required this.entries,
    required this.pointsLabel,
    required this.currentProfileId,
  });

  final List<LeaderboardEntry> entries;
  final String Function(LeaderboardEntry) pointsLabel;
  final String? currentProfileId;

  @override
  Widget build(BuildContext context) {
    Widget step(int index, double height) {
      final entry = entries[index];
      final mine =
          currentProfileId != null && entry.profileId == currentProfileId;
      final label = ['1er', '2e', '3e'][index];
      return Expanded(
        child: Semantics(
          container: true,
          label: '$label : ${entry.name}, ${pointsLabel(entry)} points',
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ['🥇', '🥈', '🥉'][index],
                style: const TextStyle(fontSize: 22),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  capitalizePersonName(entry.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: mine ? AppTheme.primaryBright : null,
                      ),
                ),
              ),
              Container(
                height: height,
                margin: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (mine
                          ? Theme.of(context).colorScheme.secondary
                          : AppTheme.surfaceHigh)
                      .withValues(alpha: mine ? .35 : 1),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(10),
                  ),
                ),
                child: Text(
                  pointsLabel(entry),
                  style: pfTableCellTextStyle(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      key: const ValueKey('leaderboard-podium'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [step(1, 40), step(0, 58), step(2, 30)],
    );
  }
}

StickyTableRow _leaderboardRow(
  BuildContext context, {
  required int rank,
  required String name,
  required String? profileId,
  required String pronosValue,
  required String firstValue,
  required String secondValue,
  required String points,
  required bool isCurrentUser,
  double? badgeSize,
}) {
  final valueStyle = pfTableCellTextStyle(context);

  Widget pinned = Padding(
    padding: pfTablePinnedRowPadding,
    child: Row(
      children: [
        PfTableRankCell(rank: rank, color: AppTheme.textSecondary),
        Expanded(
          child: NameWithBadges(
            profileId: profileId,
            name: name,
            badgeSize: badgeSize,
            alignBadgesEnd: true,
          ),
        ),
      ],
    ),
  );
  // Le classement ne connaît que le compte : la fiche retrouve le joueur
  // d'effectif qui y est rattaché.
  if (profileId != null) {
    pinned = PlayerCardLink(
      playerKey: (profileId: profileId, fullName: '', isGoalkeeper: false),
      child: pinned,
    );
  }

  Widget scrollable = Padding(
    padding: pfTableScrollableRowPadding,
    child: Row(
      children: [
        Expanded(
          flex: _leaderboardValueFlex,
          child: Text(
            pronosValue,
            textAlign: TextAlign.center,
            style: valueStyle,
          ),
        ),
        Expanded(
          flex: _leaderboardValueFlex,
          child: Text(
            firstValue,
            textAlign: TextAlign.center,
            style: valueStyle,
          ),
        ),
        Expanded(
          flex: _leaderboardValueFlex,
          child: Text(
            secondValue,
            textAlign: TextAlign.center,
            style: valueStyle,
          ),
        ),
        Expanded(
          flex: _leaderboardPointsFlex,
          child: Text(points, textAlign: TextAlign.center, style: valueStyle),
        ),
      ],
    ),
  );

  if (isCurrentUser) {
    final accent = Theme.of(context).colorScheme.secondary;
    pinned = DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .14),
        border: Border(left: BorderSide(color: accent, width: 4)),
      ),
      child: pinned,
    );
    scrollable = DecoratedBox(
      decoration: BoxDecoration(color: accent.withValues(alpha: .14)),
      child: scrollable,
    );
  }

  return StickyTableRow(pinned: pinned, scrollable: scrollable);
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.title,
    this.icon = Icons.scoreboard_outlined,
    this.message,
    this.tone = PfEmptyTone.neutral,
  });

  final String title;
  final IconData icon;
  final String? message;
  final PfEmptyTone tone;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: PfEmptyState(
        icon: icon,
        title: title,
        message: message,
        tone: tone,
      ),
    );
  }
}
