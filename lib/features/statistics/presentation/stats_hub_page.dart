import 'dart:math' as math;

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/ranking.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_skeleton.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/presentation/badge_display_scope.dart';
import 'package:petit_filet/features/badges/presentation/name_with_badges.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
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
    return _nuit(context, section, predictionsEnabled);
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
    super.key,
  });

  final StatisticsPeriod period;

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
    if (!async.hasValue) {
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
          return SliverToBoxAdapter(
            child: NuitSeule(
              icone: NuitIcones.barChart,
              titre: title,
              texte: message,
            ),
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
      },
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
