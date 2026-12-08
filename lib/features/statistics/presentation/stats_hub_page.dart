import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_secondary_tabs.dart';
import 'package:petit_filet/core/widgets/pf_skeleton.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/presentation/badge_display_scope.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/statistics/presentation/widgets/player_leaderboard.dart';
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
    final predictionsEnabled = ref.watch(
      clubModuleEnabledProvider(ClubModule.predictions),
    );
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
  PlayerMetric _metric = PlayerMetric.goals;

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
    // Photos des joueurs liés à un compte : facultatif, sans elles les
    // initiales s'affichent.
    final seasonId = ref.watch(openSeasonIdProvider).valueOrNull;
    final roster = seasonId == null
        ? null
        : ref.watch(rosterProvider(seasonId)).valueOrNull;
    final photos = <String, String>{
      for (final player in roster ?? const <RosterPlayer>[])
        if (player.linkedProfileId != null &&
            (player.photoUrl?.trim().isNotEmpty ?? false))
          player.linkedProfileId!: player.photoUrl!,
    };

    // Sans tableau, le coin du tableau n'existe pas : la barre des périodes
    // reste disponible au-dessus du message.
    Widget withPeriodTabs(Widget child) => Column(
          children: [
            _PeriodTabs(
                period: widget.period, onChanged: widget.onPeriodChanged),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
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
        // Le critère « passes » disparaît quand la période n'en a aucune.
        final metric = !showsAssists && _metric == PlayerMetric.assists
            ? PlayerMetric.goals
            : _metric;
        return PlayerLeaderboard(
          players: data.players,
          currentProfileId: currentProfileId,
          metric: metric,
          onMetric: (value) => setState(() => _metric = value),
          showsAssists: showsAssists,
          photos: photos,
          onRefresh: _refresh,
          header: _PlayersPinnedHeader(
            period: widget.period,
            onPeriodChanged: widget.onPeriodChanged,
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
