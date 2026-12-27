import 'dart:math' as math;

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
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
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:petit_filet/features/players/data/player_stat_ranking.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/features/predictions/presentation/pronos_hub_page.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/statistics_offline.dart';
import 'package:petit_filet/features/statistics/presentation/team_statistics_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'stats_hub_nuit.dart';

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
  final _defilement = ScrollController();

  void _choisitPartie(_StatsSection partie) {
    setState(() => _section = partie);
    if (_defilement.hasClients) _defilement.jumpTo(0);
  }

  void _choisitPeriode(StatisticsPeriod periode) =>
      setState(() => _period = periode);

  @override
  void dispose() {
    _defilement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(statsResetRequestProvider, (previous, next) {
      setState(() {
        _section = _StatsSection.players;
        _period = StatisticsPeriod.current;
        _resetGeneration++;
      });
      if (_defilement.hasClients) _defilement.jumpTo(0);
    });
    // Pronostics coupés par le club : l'onglet de leur classement disparaît.
    final predictionsEnabled =
        ref.watch(clubModuleEnabledProvider(ClubModule.predictions));
    final section = !predictionsEnabled && _section == _StatsSection.rankings
        ? _StatsSection.players
        : _section;
    if (NouveauDesign.actif) return _nuit(context, section, predictionsEnabled);
    return Scaffold(
      appBar: PfAppBar(
        title: const Text('Stats'),
        actions: pfHomeActions(context),
      ),
      // Seul le module Statistiques arbore les badges à côté des noms : les
      // mêmes panneaux montés ailleurs (Prono, Calendrier) rendent le nom seul.
      body: BadgeDisplayScope(
        showBadges: true,
        // Partout dans le module, toucher un nom ouvre la fiche du joueur.
        child: PlayerCardLinkScope(
          enabled: true,
          child: LayoutBuilder(
            builder: (context, box) {
              // Téléphone couché, ou bandeau et très gros texte : il ne restait
              // qu'une ligne au tableau.
              final short = box.maxHeight < 400;
              final oneRow = short && box.maxWidth >= 480;
              final sections = PfSecondaryTabs<_StatsSection>(
                padding: EdgeInsets.zero,
                segments: [
                  const ButtonSegment(
                    value: _StatsSection.players,
                    label: Text('Joueurs'),
                  ),
                  const ButtonSegment(
                    value: _StatsSection.team,
                    label: Text('Équipe'),
                  ),
                  if (predictionsEnabled)
                    const ButtonSegment(
                      value: _StatsSection.rankings,
                      label: Text('Prono'),
                    ),
                ],
                selected: {section},
                onSelectionChanged: (value) {
                  setState(() => _section = value.first);
                },
              );
              // Même rangée Actuelle / Précédente / Toutes pour les trois
              // onglets.
              final periods = _PeriodTabs(
                period: _period,
                padding: oneRow ? EdgeInsets.zero : null,
                onChanged: (value) => setState(() => _period = value),
              );
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenGutter,
                      AppSpacing.contentGap,
                      AppSpacing.screenGutter,
                      AppSpacing.contentGap,
                    ),
                    child: oneRow
                        ? Row(
                            children: [
                              Expanded(child: sections),
                              const SizedBox(width: AppSpacing.sectionGap),
                              Expanded(child: periods),
                            ],
                          )
                        : sections,
                  ),
                  if (!oneRow) periods,
                  Expanded(
                    key: ValueKey<int>(_resetGeneration),
                    child: switch (section) {
                      _StatsSection.rankings => RankingsPanel(period: _period),
                      _StatsSection.players =>
                        _PlayersPanel(period: _period, short: short),
                      _StatsSection.team =>
                        TeamStatisticsPanel(period: _period),
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Les trois périodes en bulles : Actuelle, Précédente, Toutes.
class _PeriodTabs extends StatelessWidget {
  const _PeriodTabs({
    required this.period,
    required this.onChanged,
    this.padding,
  });

  final StatisticsPeriod period;
  final EdgeInsetsGeometry? padding;
  final ValueChanged<StatisticsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return PfSecondaryTabs<StatisticsPeriod>(
      subtle: true,
      padding: padding,
      segments: const [
        ButtonSegment(
          value: StatisticsPeriod.current,
          label: Text('Actuelle'),
        ),
        ButtonSegment(
          value: StatisticsPeriod.previous,
          label: Text('Précédente'),
        ),
        ButtonSegment(
          value: StatisticsPeriod.allTime,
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
// La colonne PD est affichée sur toutes les périodes : le tableau garde les
// mêmes colonnes quand on change de période.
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
  const _PlayersPanel({
    required this.period,
    required this.short,
    super.key,
  });

  final StatisticsPeriod period;

  /// Peu de hauteur : la légende laisse sa place au tableau (chaque colonne
  /// garde son nom complet en appuyant longtemps sur son titre).
  final bool short;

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

    refreshStatisticsWhenOnline(ref, statisticsPeriodProvider(widget.period));
    final offline = watchStatisticsOffline(ref);
    if (NouveauDesign.actif && !async.hasValue) {
      return SliverToBoxAdapter(
        child: statistiquesAbsentesNuit(async, offline, _refresh),
      );
    }
    Widget offlineMessage() => _Message(
          title: statisticsOfflineTitle,
          message: statisticsOfflineMessage,
          onRefresh: _refresh,
        );

    return async.when(
      // La barre des périodes est au-dessus (dans la page), elle ne bouge pas
      // pendant le chargement.
      loading: () => offline
          ? offlineMessage()
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: PfSkeleton.rows(itemCount: 7),
            ),
      error: (error, _) => offline
          ? offlineMessage()
          : _Message(
              title: 'Statistiques indisponibles',
              message: humanizeError(error),
              onRefresh: _refresh,
            ),
      data: (data) {
        if (data.players.isEmpty) {
          const title = 'Pas encore de statistiques';
          final message = widget.period == StatisticsPeriod.previous
              ? 'Aucune statistique pour la saison précédente.'
              : 'Les stats apparaîtront après le premier match validé.';
          if (NouveauDesign.actif) {
            return SliverToBoxAdapter(
              child: NuitSeule(
                icone: NuitIcones.barChart,
                titre: title,
                texte: message,
              ),
            );
          }
          return _Message(
            title: title,
            message: message,
            onRefresh: _refresh,
          );
        }

        final players = [...data.players];
        final sort = _sort;
        if (sort != null) {
          players.sort((a, b) {
            final comparison = sort == _PlayerStatCol.name
                ? compareNames(a.playerName, b.playerName)
                : _value(sort, a).compareTo(_value(sort, b));
            if (comparison == 0) {
              return compareNames(a.playerName, b.playerName);
            }
            return _descending ? -comparison : comparison;
          });
        }

        // Rang sportif sur la colonne triee. Trie par nom, ou sans tri, la
        // colonne redevient une simple position dans la liste.
        final ranks = playersTableRanks(
          players,
          sortByName: sort == _PlayerStatCol.name,
          sortValue: sort == null || sort == _PlayerStatCol.name
              ? null
              : (player) => _value(sort, player),
        );
        final assistsTracked = statisticsShowsAssistsColumn(data);
        if (NouveauDesign.actif) {
          return _TableauNuit(
            joueurs: players,
            rangs: ranks,
            moi: currentProfileId,
            passesSuivies: assistsTracked,
            // Sans tri, la liste est rangée par matchs joués.
            tri: sort ?? _PlayerStatCol.played,
            surTri: (column) {
              _sort ??= _PlayerStatCol.played;
              _onSort(column);
            },
            valeur: _value,
          );
        }

        // Petit écran (375 px) : la colonne des noms prenait 216 px et ne
        // laissait voir que 2 colonnes de chiffres sur 8. On la borne (le nom
        // se coupe proprement) et on resserre les colonnes pour en montrer
        // davantage ; le reste se découvre en glissant (flèche au bord).
        final screenWidth = MediaQuery.sizeOf(context).width;
        final narrow = screenWidth < 600;
        // Téléphone : les 8 colonnes (J B PD CS HDM G N P) doivent tenir sans
        // défilement ; le nom se coupe plutôt que de pousser des colonnes hors
        // écran.
        final columnWidth = narrow ? 38.0 : _playerColumnWidth;
        final fullPinnedWidth = pfTablePinnedWidthForNames(
          context,
          players.map(
            (player) => capitalizePersonName(player.playerName),
          ),
          trailingWidth: _playerBadgeSize,
          trailingGap: nameWithBadgesGap,
        );
        final pinnedWidth = fullPinnedWidth;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenGutter,
            AppSpacing.contentGap,
            AppSpacing.screenGutter,
            widget.short ? AppSpacing.contentGap : 32,
          ),
          child: Column(
            children: [
              Expanded(
                child: StickyHeaderTableCard(
                  onRefresh: _refresh,
                  pinnedWidth: pinnedWidth,
                  minWidth: pinnedWidth +
                      (_playerColumnCountWithoutAssists + 1) * columnWidth,
                  pinnedHeader: const _PlayersPinnedHeader(),
                  scrollableHeader: _PlayersScrollableHeader(
                    sort: sort,
                    descending: _descending,
                    onSort: _onSort,
                    showsAssists: true,
                  ),
                  rows: [
                    for (var index = 0; index < players.length; index++)
                      _playersRow(
                        context,
                        rank: ranks[index],
                        player: players[index],
                        isCurrentUser: currentProfileId != null &&
                            players[index].profileId == currentProfileId,
                        showsAssists: true,
                        assistsTracked: assistsTracked,
                        shaded: index.isOdd,
                      ),
                  ],
                ),
              ),
              if (!widget.short)
                Padding(
                  key: const ValueKey('stats-columns-legend'),
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    _playerColumnsLegend(showsAssists: true),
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

/// Coin du tableau : le titre de la colonne des noms (la période se choisit
/// dans la rangée au-dessus, plus dans le tableau).
class _PlayersPinnedHeader extends StatelessWidget {
  const _PlayersPinnedHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Align(
        alignment: Alignment.center,
        child: Text(
          'Joueur',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w400,
              ),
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
    // Téléphone : colonnes serrées, on resserre aussi les lettres pour que
    // « HDM » ne soit pas coupé.
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final style = narrow
        ? pfTableHeaderTextStyle(context).copyWith(letterSpacing: 0)
        : pfTableHeaderTextStyle(context);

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

/// Rang affiché devant chaque joueur du tableau (`null` = pas de rang, « – »).
///
/// - Tri par nom : pas de classement, simple position dans la liste.
/// - Tri sur une colonne ([sortValue]) : rang sportif, mais une valeur à zéro
///   n'est pas classée (sinon tout le monde serait « 1er » quand personne n'a
///   de passe décisive).
/// - Sans tri : l'ordre par défaut est « matchs joués » ; deux joueurs à
///   égalité de matchs partagent le même rang.
List<int?> playersTableRanks(
  List<PlayerStatistics> sorted, {
  bool sortByName = false,
  num Function(PlayerStatistics player)? sortValue,
}) {
  if (sortByName) {
    return [for (var index = 0; index < sorted.length; index++) index + 1];
  }
  if (sortValue == null) {
    return competitionRanks(sorted, (player) => player.matchesPlayed ?? 0);
  }
  final ranks = competitionRanks(sorted, sortValue);
  return [
    for (var index = 0; index < sorted.length; index++)
      sortValue(sorted[index]) > 0 ? ranks[index] : null,
  ];
}

StickyTableRow _playersRow(
  BuildContext context, {
  required int? rank,
  required PlayerStatistics player,
  required bool isCurrentUser,
  required bool showsAssists,
  bool assistsTracked = true,
  bool shaded = false,
}) {
  final valueStyle = pfTableCellTextStyle(context);

  // Chaque chiffre est annoncé avec le nom de sa colonne et du joueur :
  // un lecteur d'écran lisait « 8, 12, 6, 3… » sans dire de quoi ni de qui.
  Widget value(int number, String column, {bool untracked = false}) {
    final text = untracked ? '–' : '$number';
    return Expanded(
      flex: _playerValueFlex,
      child: Semantics(
        container: true,
        label:
            '${capitalizePersonName(player.playerName)}, $column : ${untracked ? 'non suivi' : number}',
        excludeSemantics: true,
        child: Text(text, textAlign: TextAlign.center, style: valueStyle),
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
        if (showsAssists)
          value(
            player.assists,
            _playerColumnNames['PD']!,
            untracked: !assistsTracked,
          ),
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

  // Une ligne sur deux est légèrement plus claire : on suit un joueur d'un
  // bout à l'autre du tableau sans se tromper de ligne.
  if (shaded && !isCurrentUser) {
    const shade = BoxDecoration(color: Color(0x14FFFFFF));
    pinned = DecoratedBox(decoration: shade, child: pinned);
    scrollable = DecoratedBox(decoration: shade, child: scrollable);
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
