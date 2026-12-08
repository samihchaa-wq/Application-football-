import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/utils/ranking.dart';
import 'package:petit_filet/core/widgets/pf_motion.dart';
import 'package:petit_filet/features/badges/presentation/name_with_badges.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart'
    show PlayerAvatar;
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';

/// Le critère qui classe les joueurs.
enum PlayerMetric {
  goals('Buts', 'buts'),
  assists('Passes décisives', 'passes'),
  hdm('Homme du match', 'HDM'),
  played('Matchs', 'matchs'),
  wins('Victoires', 'victoires'),
  cleanSheets('Sans but encaissé', 'sans but');

  const PlayerMetric(this.label, this.unit);

  /// Nom complet, lu par les lecteurs d'écran et affiché sur la pastille.
  final String label;

  /// Mot court écrit sous le chiffre du podium.
  final String unit;

  int valueOf(PlayerStatistics p) => switch (this) {
        goals => p.goals,
        assists => p.assists,
        hdm => p.hdm ?? 0,
        played => p.matchesPlayed ?? 0,
        wins => p.wins ?? 0,
        cleanSheets => p.teamCleanSheets,
      };
}

const _marine = CalendarCardPalette.championshipSurface;
const _marineBorder = CalendarCardPalette.championshipBorder;
const _gold = AppTheme.reward;
const _goldSurface = CalendarCardPalette.eventSurface;

TextStyle _display(
  double size, {
  Color color = AppTheme.textPrimary,
  FontWeight weight = FontWeight.w400,
  double spacing = .4,
}) =>
    TextStyle(
      fontFamily: AppTheme.displayFont,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: spacing,
      height: 1.1,
    );

/// Classement des joueurs : un podium pour les trois premiers, puis une
/// carte par joueur avec son visage, son chiffre clé et le détail en petit.
/// Remplace l'ancien tableau de huit colonnes.
class PlayerLeaderboard extends StatelessWidget {
  const PlayerLeaderboard({
    super.key,
    required this.players,
    required this.currentProfileId,
    required this.metric,
    required this.onMetric,
    required this.showsAssists,
    required this.header,
    required this.onRefresh,
    this.photos = const {},
  });

  final List<PlayerStatistics> players;
  final String? currentProfileId;
  final PlayerMetric metric;
  final ValueChanged<PlayerMetric> onMetric;
  final bool showsAssists;

  /// Sélecteur de période, posé en tête de liste.
  final Widget header;
  final Future<void> Function() onRefresh;

  /// Photos par identifiant de compte (facultatif : sinon, les initiales).
  final Map<String, String> photos;

  static String keyOf(PlayerStatistics p) =>
      p.profileId ?? (p.fullName.isEmpty ? p.playerName : p.fullName);

  @override
  Widget build(BuildContext context) {
    final sorted = [...players]..sort((a, b) {
        final c = metric.valueOf(b).compareTo(metric.valueOf(a));
        return c != 0 ? c : compareNames(a.playerName, b.playerName);
      });
    final ranks = competitionRanks(sorted, metric.valueOf);
    final max = sorted.isEmpty ? 0 : metric.valueOf(sorted.first);
    // Un podium n'a de sens que s'il y a trois joueurs et un vrai classement.
    final showPodium = sorted.length >= 3 && max > 0;
    final listStart = showPodium ? 3 : 0;

    PlayerStatistics? me;
    for (final p in sorted) {
      if (currentProfileId != null && p.profileId == currentProfileId) me = p;
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        key: const ValueKey('stats-leaderboard'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 32),
        children: [
          header,
          _MetricChips(
            metric: metric,
            onMetric: onMetric,
            showsAssists: showsAssists,
          ),
          const SizedBox(height: 12),
          if (showPodium)
            _Podium(
              first: sorted[0],
              second: sorted[1],
              third: sorted[2],
              ranks: ranks,
              metric: metric,
              photos: photos,
              currentProfileId: currentProfileId,
            ),
          if (showPodium) const SizedBox(height: 12),
          for (var i = listStart; i < sorted.length; i++)
            PfReveal(
              key: ValueKey('row-${keyOf(sorted[i])}'),
              index: i - listStart,
              child: _PlayerRow(
                player: sorted[i],
                rank: ranks[i],
                metric: metric,
                max: max,
                showsAssists: showsAssists,
                photoUrl: photos[sorted[i].profileId],
                isMe: identical(sorted[i], me),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            statsFootnote(metric),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.textFaint, fontSize: 12),
          ),
        ],
      ),
    );
  }

  /// Une phrase qui dit comment lire le classement.
  static String statsFootnote(PlayerMetric metric) =>
      'Classé par ${metric.label.toLowerCase()}. Touche un joueur pour sa fiche.';
}

class _MetricChips extends StatelessWidget {
  const _MetricChips({
    required this.metric,
    required this.onMetric,
    required this.showsAssists,
  });

  final PlayerMetric metric;
  final ValueChanged<PlayerMetric> onMetric;
  final bool showsAssists;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final m in PlayerMetric.values)
        if (showsAssists || m != PlayerMetric.assists) m,
    ];
    return SizedBox(
      height: 48,
      child: SingleChildScrollView(
        key: const ValueKey('stats-metric-chips'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          children: [
            for (final m in items)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _chip(m),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(PlayerMetric m) {
    final on = m == metric;
    return Semantics(
      button: true,
      selected: on,
      label: 'Classer par ${m.label.toLowerCase()}',
      onTap: () => onMetric(m),
      excludeSemantics: true,
      child: PfPressable(
        child: Material(
          color: on ? _marineBorder.withValues(alpha: .22) : Colors.transparent,
          shape: StadiumBorder(
            side: BorderSide(
              color:
                  on ? _marineBorder : AppTheme.outline.withValues(alpha: .55),
            ),
          ),
          child: InkWell(
            key: ValueKey('stats-metric-${m.name}'),
            customBorder: const StadiumBorder(),
            onTap: () {
              if (!on) pfTapFeedback();
              onMetric(m);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: Text(
                    m.label,
                    style: _display(
                      14,
                      color: on ? Colors.white : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({
    required this.first,
    required this.second,
    required this.third,
    required this.ranks,
    required this.metric,
    required this.photos,
    required this.currentProfileId,
  });

  final PlayerStatistics first;
  final PlayerStatistics second;
  final PlayerStatistics third;
  final List<int> ranks;
  final PlayerMetric metric;
  final Map<String, String> photos;
  final String? currentProfileId;

  @override
  Widget build(BuildContext context) {
    Widget card(PlayerStatistics p, int rank, int slot) => Expanded(
          child: PfReveal(
            key: ValueKey('podium-${PlayerLeaderboard.keyOf(p)}'),
            // Le premier arrive en dernier : l'effet d'annonce.
            index: slot == 1 ? 3 : (slot == 0 ? 1 : 2),
            child: _PodiumCard(
              player: p,
              rank: rank,
              metric: metric,
              photoUrl: photos[p.profileId],
              big: slot == 1,
              isMe: currentProfileId != null && p.profileId == currentProfileId,
            ),
          ),
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        card(second, ranks[1], 0),
        const SizedBox(width: 8),
        card(first, ranks[0], 1),
        const SizedBox(width: 8),
        card(third, ranks[2], 2),
      ],
    );
  }
}

Widget _ring(Widget avatar, Color color, double size, {bool glow = false}) {
  return Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: color, width: 2),
      boxShadow: glow
          ? [
              BoxShadow(
                color: color.withValues(alpha: .4),
                blurRadius: 18,
                spreadRadius: 1,
              ),
            ]
          : null,
    ),
    child: ClipOval(
      child: SizedBox(width: size, height: size, child: avatar),
    ),
  );
}

Widget _avatar(PlayerStatistics p, String? photoUrl, double size) {
  return ExcludeSemantics(
    child: PlayerAvatar(
      photoUrl: photoUrl,
      name: capitalizePersonName(p.playerName),
      isGoalkeeper: p.isGoalkeeper,
      size: size,
      fallbackScale: 1,
    ),
  );
}

PlayerCardKey _cardKey(PlayerStatistics p) => (
      profileId: p.profileId,
      fullName: p.fullName,
      isGoalkeeper: p.isGoalkeeper,
    );

class _PodiumCard extends StatelessWidget {
  const _PodiumCard({
    required this.player,
    required this.rank,
    required this.metric,
    required this.photoUrl,
    required this.big,
    required this.isMe,
  });

  final PlayerStatistics player;
  final int rank;
  final PlayerMetric metric;
  final String? photoUrl;
  final bool big;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final color = big ? _gold : _marineBorder;
    final surface = big ? _goldSurface : _marine;
    final name = capitalizePersonName(player.playerName);
    final value = metric.valueOf(player);
    final avatarSize = big ? 62.0 : 50.0;
    return Padding(
      padding: EdgeInsets.only(top: big ? 0 : 22),
      child: PfPressable(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: big
                ? [
                    BoxShadow(
                      color: _gold.withValues(alpha: .22),
                      blurRadius: 22,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: isMe
                    ? AppTheme.accent
                    : color.withValues(alpha: big ? .95 : .5),
                width: isMe ? 2 : 1.2,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: PlayerCardLink(
              playerKey: _cardKey(player),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$rank', style: _display(big ? 20 : 16, color: color)),
                    const SizedBox(height: 6),
                    _ring(
                      _avatar(player, photoUrl, avatarSize),
                      color,
                      avatarSize,
                      glow: big,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: NameWithBadges(
                            profileId: player.profileId,
                            name: player.playerName,
                            style: _display(big ? 18 : 15),
                          ),
                        ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: PfCountUp(
                        value: value,
                        semantics: '$name, ${metric.label} : $value',
                        style: _display(
                          big ? 42 : 32,
                          color: color,
                          weight: FontWeight.w400,
                        ),
                      ),
                    ),
                    Text(
                      metric.unit,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.player,
    required this.rank,
    required this.metric,
    required this.max,
    required this.showsAssists,
    required this.photoUrl,
    required this.isMe,
  });

  final PlayerStatistics player;
  final int rank;
  final PlayerMetric metric;
  final int max;
  final bool showsAssists;
  final String? photoUrl;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final name = capitalizePersonName(player.playerName);
    final value = metric.valueOf(player);

    Widget fact(String text, String column, int n, {Color? color}) => Semantics(
          container: true,
          label: '$name, $column : $n',
          excludeSemantics: true,
          child: Text(
            text,
            style: TextStyle(
              color: color ?? AppTheme.textSecondary,
              fontSize: 12.5,
            ),
          ),
        );

    // D'un coup d'œil : une seule ligne visible (matchs et forme V N D).
    // Les autres chiffres se lisent en changeant de critère, et restent
    // annoncés tels quels aux lecteurs d'écran.
    Widget quiet(String column, int n) => Semantics(
          container: true,
          label: '$name, $column : $n',
          excludeSemantics: true,
          child: const SizedBox(width: 1, height: 1),
        );

    final played = player.matchesPlayed ?? 0;
    final facts = <Widget>[
      if (metric != PlayerMetric.played)
        fact('$played ${played > 1 ? 'matchs' : 'match'}', 'Matchs joués',
            played),
      if (metric != PlayerMetric.wins)
        fact(
          '${player.wins ?? 0} V',
          'Gagnés',
          player.wins ?? 0,
          color: AppTheme.resultWin,
        ),
      fact(
        '${player.draws ?? 0} N',
        'Nuls',
        player.draws ?? 0,
        color: AppTheme.resultDraw,
      ),
      fact(
        '${player.losses ?? 0} D',
        'Perdus',
        player.losses ?? 0,
        color: AppTheme.resultLoss,
      ),
    ];
    final spoken = <Widget>[
      if (metric != PlayerMetric.goals) quiet('Buts', player.goals),
      if (showsAssists && metric != PlayerMetric.assists)
        quiet('Passes décisives', player.assists),
      if (metric != PlayerMetric.hdm) quiet('Homme du match', player.hdm ?? 0),
      if (metric != PlayerMetric.cleanSheets)
        quiet('Matchs sans but encaissé', player.teamCleanSheets),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PfPressable(
        child: Material(
          color: isMe ? AppTheme.surfaceHero : AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: isMe
                  ? AppTheme.accent.withValues(alpha: .9)
                  : _marineBorder.withValues(alpha: .25),
              width: isMe ? 1.6 : 1.2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: PlayerCardLink(
            playerKey: _cardKey(player),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '$rank',
                      style: _display(15, color: AppTheme.textFaint),
                    ),
                  ),
                  _ring(
                    _avatar(player, photoUrl, 38),
                    _marineBorder.withValues(alpha: .6),
                    38,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: NameWithBadges(
                                profileId: player.profileId,
                                name: player.playerName,
                                style: _display(16, spacing: .3),
                              ),
                            ),
                            if (isMe)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text(
                                  'TOI',
                                  style: _display(
                                    11,
                                    color: AppTheme.accent,
                                    spacing: 1.2,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        PfFillBar(
                          fraction: max == 0 ? 0 : value / max,
                          color: _marineBorder,
                        ),
                        const SizedBox(height: 5),
                        Wrap(spacing: 10, runSpacing: 2, children: facts),
                        ...spoken,
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  PfCountUp(
                    value: value,
                    semantics: '$name, ${metric.label} : $value',
                    style: _display(28, weight: FontWeight.w400),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
