import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/ranking.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_secondary_tabs.dart';
import 'package:petit_filet/core/widgets/sticky_header_table.dart';
import 'package:petit_filet/core/widgets/pf_skeleton.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/presentation/badge_display_scope.dart';
import 'package:petit_filet/features/badges/presentation/name_with_badges.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/players/data/player_stat_ranking.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:petit_filet/features/predictions/presentation/pronos_hub_page.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/statistics_offline.dart';
import 'package:petit_filet/features/statistics/presentation/team_statistics_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _StatsSection { rankings, players, team }

class StatsHubPage extends ConsumerStatefulWidget {
  const StatsHubPage({super.key, this.initialSection});

  final String? initialSection;

  @override
  ConsumerState<StatsHubPage> createState() => _StatsHubPageState();
}

class _StatsHubPageState extends ConsumerState<StatsHubPage> {
  late _StatsSection _section = switch (widget.initialSection) {
    'rankings' => _StatsSection.rankings,
    'team' => _StatsSection.team,
    _ => _StatsSection.players,
  };
  StatisticsPeriod _period = StatisticsPeriod.current;

  // Change à chaque appui sur l'onglet Statistiques : le panneau est recréé,
  // ce qui remet son tri à zéro et remonte le tableau en haut.
  int _resetGeneration = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(statsResetRequestProvider, (previous, next) {
      setState(() {
        _section = _StatsSection.players;
        _period = StatisticsPeriod.current;
        _resetGeneration++;
      });
    });
    // Pronostics coupés par le club : l'onglet de leur classement disparaît.
    final predictionsEnabled =
        ref.watch(clubModuleEnabledProvider(ClubModule.predictions));
    final section = !predictionsEnabled && _section == _StatsSection.rankings
        ? _StatsSection.players
        : _section;
    return Scaffold(
      appBar: PfAppBar(
        title: const SizedBox.shrink(),
        actions: pfHomeActions(context, labeled: true),
      ),
      // Seul le module Statistiques arbore les badges à côté des noms : les
      // mêmes panneaux montés ailleurs (Prono, Calendrier) rendent le nom seul.
      body: BadgeDisplayScope(
        showBadges: true,
        // Partout dans le module, toucher un nom ouvre la fiche du joueur.
        child: PlayerCardLinkScope(
          enabled: true,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenGutter,
                  AppSpacing.contentGap,
                  AppSpacing.screenGutter,
                  AppSpacing.contentGap,
                ),
                child: PfSecondaryTabs<_StatsSection>(
                  padding: EdgeInsets.zero,
                  segments: [
                    const ButtonSegment(
                      value: _StatsSection.players,
                      icon: Icon(Icons.person_rounded),
                      label: Text('Joueurs'),
                    ),
                    const ButtonSegment(
                      value: _StatsSection.team,
                      icon: Icon(Icons.groups_rounded),
                      label: Text('Équipe'),
                    ),
                    if (predictionsEnabled)
                      const ButtonSegment(
                        value: _StatsSection.rankings,
                        icon: Icon(Icons.online_prediction_rounded),
                        label: Text('Prono'),
                      ),
                  ],
                  selected: {section},
                  onSelectionChanged: (value) {
                    setState(() => _section = value.first);
                  },
                ),
              ),
              // Joueurs : la période se change depuis le coin du tableau (ou
              // depuis cette barre quand il n'y a pas de tableau à afficher).
              if (section != _StatsSection.players)
                _PeriodTabs(
                  period: _period,
                  onChanged: (value) => setState(() => _period = value),
                ),
              Expanded(
                key: ValueKey<int>(_resetGeneration),
                child: switch (section) {
                  _StatsSection.rankings => RankingsPanel(period: _period),
                  _StatsSection.players => _PlayersPanel(
                      period: _period,
                      onPeriodChanged: (value) =>
                          setState(() => _period = value),
                    ),
                  _StatsSection.team => TeamStatisticsPanel(period: _period),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les trois périodes en bulles : Actuelle, Précédente, Toutes.
class _PeriodTabs extends StatelessWidget {
  const _PeriodTabs({required this.period, required this.onChanged});

  final StatisticsPeriod period;
  final ValueChanged<StatisticsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return PfSecondaryTabs<StatisticsPeriod>(
      segments: const [
        ButtonSegment(
          value: StatisticsPeriod.current,
          icon: Icon(Icons.today_rounded),
          label: Text('Actuelle'),
        ),
        ButtonSegment(
          value: StatisticsPeriod.previous,
          icon: Icon(Icons.history_rounded),
          label: Text('Précédente'),
        ),
        ButtonSegment(
          value: StatisticsPeriod.allTime,
          icon: Icon(Icons.all_inclusive_rounded),
          label: Text('Toutes'),
        ),
      ],
      selected: {period},
      onSelectionChanged: (value) => onChanged(value.first),
    );
  }
}

enum _PlayerStatCol {
  name,
  played,
  goals,
  assists,
  cleanSheets,
  hdm,
  wins,
  draws,
  losses,
}

const _playerValueFlex = 1;
const _playerBadgeSize = statisticsBadgeSize;

/// Les colonnes de statistiques (J, B, [PD], CS, HDM, G, N, P) se partagent la
/// zone défilante. On réserve à chacune la même largeur qu'avant l'arrivée des
/// passes décisives, sinon « HDM » et sa flèche de tri ne tiennent plus.
const _playerColumnWidth = 64.0;
const _playerColumnCountWithoutAssists = 7;

/// Les passes décisives ne sont suivies que depuis leur mise en service : une
/// période antérieure n'en contient aucune, et afficher une colonne vide y
/// ferait croire à un manque de saisie plutôt qu'à une donnée qui n'existait
/// pas encore.
///
/// La saison en cours montre donc toujours la colonne — c'est là qu'on saisit —
/// et une période passée ne la montre que si elle porte réellement des passes.
/// Aucune date n'est écrite en dur : la colonne apparaîtra d'elle-même dans
/// « Saison précédente » et « Toutes saisons » dès que celles-ci couvriront une
/// saison où des passes ont été enregistrées.
bool statisticsShowsAssistsColumn(StatisticsPeriodData data) {
  if (data.period == StatisticsPeriod.current) return true;
  return data.players.any((player) => player.assists > 0);
}

class _PlayersPanel extends ConsumerStatefulWidget {
  const _PlayersPanel({required this.period, required this.onPeriodChanged});

  final StatisticsPeriod period;
  final ValueChanged<StatisticsPeriod> onPeriodChanged;

  @override
  ConsumerState<_PlayersPanel> createState() => _PlayersPanelState();
}

class _PlayersPanelState extends ConsumerState<_PlayersPanel> {
  _PlayerStatCol? _sort;
  bool _descending = true;

  void _onSort(_PlayerStatCol column) {
    setState(() {
      if (_sort == column) {
        _descending = !_descending;
      } else {
        _sort = column;
        _descending = column != _PlayerStatCol.name;
      }
    });
  }

  num _value(_PlayerStatCol column, PlayerStatistics player) {
    return switch (column) {
      _PlayerStatCol.played => player.matchesPlayed ?? 0,
      _PlayerStatCol.goals => player.goals,
      _PlayerStatCol.assists => player.assists,
      _PlayerStatCol.cleanSheets => player.teamCleanSheets,
      _PlayerStatCol.wins => player.wins ?? 0,
      _PlayerStatCol.draws => player.draws ?? 0,
      _PlayerStatCol.losses => player.losses ?? 0,
      _PlayerStatCol.hdm => player.hdm ?? 0,
      _PlayerStatCol.name => 0,
    };
  }

  Future<void> _refresh() async {
    ref.invalidate(statisticsPeriodProvider(widget.period));
    await ref.read(statisticsPeriodProvider(widget.period).future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(statisticsPeriodProvider(widget.period));
    final currentProfileId = ref.watch(
      authControllerProvider.select((state) => state.profile?.id),
    );

    // Sans tableau, le coin du tableau n'existe pas : la barre des périodes
    // reste disponible au-dessus du message.
    Widget withPeriodTabs(Widget child) => Column(
          children: [
            _PeriodTabs(
              period: widget.period,
              onChanged: widget.onPeriodChanged,
            ),
            Expanded(child: child),
          ],
        );

    refreshStatisticsWhenOnline(ref, statisticsPeriodProvider(widget.period));
    final offline = watchStatisticsOffline(ref);
    Widget offlineMessage() => withPeriodTabs(
          _Message(
            title: statisticsOfflineTitle,
            message: statisticsOfflineMessage,
            onRefresh: _refresh,
          ),
        );

    return async.when(
      loading: () => offline
          ? offlineMessage()
          : withPeriodTabs(
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                child: PfSkeleton.rows(itemCount: 7),
              ),
            ),
      error: (error, _) => offline
          ? offlineMessage()
          : withPeriodTabs(
              _Message(
                title: 'Statistiques indisponibles',
                message: humanizeError(error),
                onRefresh: _refresh,
              ),
            ),
      data: (data) {
        if (data.players.isEmpty) {
          return withPeriodTabs(
            _Message(
              title: 'Pas encore de statistiques',
              message: widget.period == StatisticsPeriod.previous
                  ? 'Aucune statistique pour la saison précédente.'
                  : 'Les stats apparaîtront après le premier match validé.',
              onRefresh: _refresh,
            ),
          );
        }

        final showsAssists = statisticsShowsAssistsColumn(data);
        final players = [...data.players];
        // Trier sur une colonne que cette période n'affiche pas donnerait un
        // classement inexplicable : on retombe sur l'ordre par défaut.
        final sort =
            !showsAssists && _sort == _PlayerStatCol.assists ? null : _sort;
        if (sort != null) {
          players.sort((a, b) {
            final comparison = sort == _PlayerStatCol.name
                ? a.playerName.toLowerCase().compareTo(
                      b.playerName.toLowerCase(),
                    )
                : _value(sort, a).compareTo(_value(sort, b));
            if (comparison == 0) {
              return a.playerName.toLowerCase().compareTo(
                    b.playerName.toLowerCase(),
                  );
            }
            return _descending ? -comparison : comparison;
          });
        }

        // Rang sportif sur la colonne triee. Trie par nom, ou sans tri, la
        // colonne redevient une simple position dans la liste.
        final ranks = sort == null || sort == _PlayerStatCol.name
            ? [for (var index = 0; index < players.length; index++) index + 1]
            : competitionRanks(players, (player) => _value(sort, player));

        final pinnedWidth = pfTablePinnedWidthForNames(
          context,
          players.map(
            (player) => capitalizePersonName(player.playerName),
          ),
          trailingWidth: _playerBadgeSize,
          trailingGap: nameWithBadgesGap,
        );

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenGutter,
            AppSpacing.contentGap,
            AppSpacing.screenGutter,
            32,
          ),
          child: Column(
            children: [
              Expanded(
                child: StickyHeaderTableCard(
                  onRefresh: _refresh,
                  pinnedWidth: pinnedWidth,
                  minWidth: pinnedWidth +
                      (_playerColumnCountWithoutAssists +
                              (showsAssists ? 1 : 0)) *
                          _playerColumnWidth,
                  pinnedHeader: _PlayersPinnedHeader(
                    period: widget.period,
                    onPeriodChanged: widget.onPeriodChanged,
                  ),
                  scrollableHeader: _PlayersScrollableHeader(
                    sort: sort,
                    descending: _descending,
                    onSort: _onSort,
                    showsAssists: showsAssists,
                  ),
                  rows: [
                    for (var index = 0; index < players.length; index++)
                      _playersRow(
                        context,
                        rank: ranks[index],
                        player: players[index],
                        isCurrentUser: currentProfileId != null &&
                            players[index].profileId == currentProfileId,
                        showsAssists: showsAssists,
                      ),
                  ],
                ),
              ),
              Padding(
                key: const ValueKey('stats-columns-legend'),
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(
                  _playerColumnsLegend(showsAssists: showsAssists),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlayersPinnedHeader extends StatelessWidget {
  const _PlayersPinnedHeader({
    required this.period,
    required this.onPeriodChanged,
  });

  final StatisticsPeriod period;
  final ValueChanged<StatisticsPeriod> onPeriodChanged;

  static const _order = [
    StatisticsPeriod.current,
    StatisticsPeriod.previous,
    StatisticsPeriod.allTime,
  ];

  static String _label(StatisticsPeriod period) => switch (period) {
        StatisticsPeriod.current => 'Actuelle',
        StatisticsPeriod.previous => 'Précédente',
        StatisticsPeriod.allTime => 'Toutes',
      };

  @override
  Widget build(BuildContext context) {
    final index = _order.indexOf(period);
    final next = _order[(index + 1) % _order.length];
    final previous = _order[(index - 1 + _order.length) % _order.length];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Center(
        child: Material(
          color: AppTheme.selectedSurface,
          shape: StadiumBorder(
            side: BorderSide(color: AppTheme.primary.withValues(alpha: .55)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 36,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PeriodArrow(
                  key: const ValueKey('stats-period-previous'),
                  icon: Icons.chevron_left_rounded,
                  semanticLabel: 'Période précédente : ${_label(previous)}',
                  onTap: () => onPeriodChanged(previous),
                ),
                Flexible(
                  child: Semantics(
                    button: true,
                    label: 'Période : ${_label(period)}. '
                        'Passer à ${_label(next)}',
                    excludeSemantics: true,
                    child: InkWell(
                      key: const ValueKey('stats-period-cycle'),
                      onTap: () => onPeriodChanged(next),
                      child: Center(
                        child: Text(
                          _label(period),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1,
                            fontWeight: FontWeight.w400,
                            color: AppTheme.primaryBright,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _PeriodArrow(
                  key: const ValueKey('stats-period-next'),
                  icon: Icons.chevron_right_rounded,
                  semanticLabel: 'Période suivante : ${_label(next)}',
                  onTap: () => onPeriodChanged(next),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Flèche d'un côté du sélecteur de période.
class _PeriodArrow extends StatelessWidget {
  const _PeriodArrow({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 30,
          height: 36,
          child: Icon(icon, size: 22, color: AppTheme.primaryBright),
        ),
      ),
    );
  }
}

/// Nom complet de chaque colonne abrégée du tableau des joueurs.
const _playerColumnNames = <String, String>{
  'J': 'Matchs joués',
  'B': 'Buts',
  'PD': 'Passes décisives',
  'CS': 'Matchs sans but encaissé',
  'HDM': 'Homme du match',
  'G': 'Gagnés',
  'N': 'Nuls',
  'P': 'Perdus',
};

/// Légende sous le tableau : sans elle, les abréviations restaient à deviner.
String _playerColumnsLegend({required bool showsAssists}) => [
      for (final entry in _playerColumnNames.entries)
        if (showsAssists || entry.key != 'PD') '${entry.key} ${entry.value}',
    ].join(' · ');

class _PlayersScrollableHeader extends StatelessWidget {
  const _PlayersScrollableHeader({
    required this.sort,
    required this.descending,
    required this.onSort,
    required this.showsAssists,
  });

  final _PlayerStatCol? sort;
  final bool descending;
  final ValueChanged<_PlayerStatCol> onSort;
  final bool showsAssists;

  @override
  Widget build(BuildContext context) {
    final style = pfTableHeaderTextStyle(context);

    Widget valueCell(String label, _PlayerStatCol column, String fullName) {
      return SortableHeaderCell(
        label: label,
        tooltip: fullName,
        flex: _playerValueFlex,
        active: sort == column,
        descending: descending,
        onTap: () => onSort(column),
        style: style,
      );
    }

    return Padding(
      padding: pfTableScrollableHeaderPadding,
      child: Row(
        children: [
          valueCell('J', _PlayerStatCol.played, 'Matchs joués'),
          valueCell('B', _PlayerStatCol.goals, 'Buts'),
          if (showsAssists)
            valueCell('PD', _PlayerStatCol.assists, 'Passes décisives'),
          valueCell(
            'CS',
            _PlayerStatCol.cleanSheets,
            'Clean sheets : matchs sans but encaissé',
          ),
          valueCell(
            PlayerStat.manOfTheMatch.columnLabel,
            _PlayerStatCol.hdm,
            'Homme du match',
          ),
          valueCell('G', _PlayerStatCol.wins, 'Matchs gagnés'),
          valueCell('N', _PlayerStatCol.draws, 'Matchs nuls'),
          valueCell('P', _PlayerStatCol.losses, 'Matchs perdus'),
        ],
      ),
    );
  }
}

StickyTableRow _playersRow(
  BuildContext context, {
  required int rank,
  required PlayerStatistics player,
  required bool isCurrentUser,
  required bool showsAssists,
}) {
  final valueStyle = pfTableCellTextStyle(context);

  // Chaque chiffre est annoncé avec le nom de sa colonne et du joueur :
  // un lecteur d'écran lisait « 8, 12, 6, 3… » sans dire de quoi ni de qui.
  Widget value(int number, String column) {
    return Expanded(
      flex: _playerValueFlex,
      child: Semantics(
        container: true,
        label: '${capitalizePersonName(player.playerName)}, $column : $number',
        excludeSemantics: true,
        child: Text('$number', textAlign: TextAlign.center, style: valueStyle),
      ),
    );
  }

  Widget pinned = PlayerCardLink(
    playerKey: (
      profileId: player.profileId,
      fullName: player.fullName,
      isGoalkeeper: player.isGoalkeeper,
    ),
    child: Padding(
      padding: pfTablePinnedRowPadding,
      child: Row(
        children: [
          PfTableRankCell(rank: rank),
          Expanded(
            child: NameWithBadges(
              profileId: player.profileId,
              name: player.playerName,
              badgeSize: _playerBadgeSize,
              alignBadgesEnd: true,
            ),
          ),
        ],
      ),
    ),
  );

  Widget scrollable = Padding(
    padding: pfTableScrollableRowPadding,
    child: Row(
      children: [
        value(player.matchesPlayed ?? 0, _playerColumnNames['J']!),
        value(player.goals, _playerColumnNames['B']!),
        if (showsAssists) value(player.assists, _playerColumnNames['PD']!),
        value(player.teamCleanSheets, _playerColumnNames['CS']!),
        value(player.hdm ?? 0, _playerColumnNames['HDM']!),
        value(player.wins ?? 0, _playerColumnNames['G']!),
        value(player.draws ?? 0, _playerColumnNames['N']!),
        value(player.losses ?? 0, _playerColumnNames['P']!),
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

  // Nœud d'accessibilité à part pour la cellule du nom : sans lui, le nom
  // était posé sur le nœud de toute la ligne (qui contient aussi les
  // chiffres) et le lecteur d'écran du web ne le lisait pas.
  pinned = Semantics(
    container: true,
    child: MergeSemantics(child: pinned),
  );
  return StickyTableRow(pinned: pinned, scrollable: scrollable);
}

class _Message extends StatelessWidget {
  const _Message({
    required this.title,
    required this.message,
    required this.onRefresh,
  });

  final String title;
  final String message;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenGutter,
          AppSpacing.sectionGap,
          AppSpacing.screenGutter,
          32,
        ),
        children: [
          Card(
            child: PfEmptyState(
              icon: Icons.bar_chart_outlined,
              title: title,
              message: message,
            ),
          ),
        ],
      ),
    );
  }
}
