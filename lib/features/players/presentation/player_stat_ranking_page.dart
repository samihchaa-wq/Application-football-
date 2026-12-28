import 'dart:math' as math;

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:petit_filet/features/players/data/player_stat_ranking.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:petit_filet/features/players/presentation/player_card_page.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'player_stat_ranking_nuit.dart';

/// Hauteur approximative d'une ligne, pour amener d'un coup la liste près du
/// joueur mis en évidence avant de le centrer précisément.
const _estimatedRowHeight = 56.0;

/// Classement complet du club sur une statistique de la fiche joueur.
///
/// Reprend le tableau de l'onglet Statistiques › Joueurs : rang, nom (avec
/// son badge), la statistique, puis le nombre de matchs joués. Le joueur dont
/// on vient est mis en évidence.
class PlayerStatRankingPage extends ConsumerStatefulWidget {
  const PlayerStatRankingPage({
    super.key,
    required this.stat,
    required this.initialPeriod,
    this.playerKey,
  });

  final PlayerStat? stat;
  final StatisticsPeriod initialPeriod;
  final PlayerCardKey? playerKey;

  @override
  ConsumerState<PlayerStatRankingPage> createState() =>
      _PlayerStatRankingPageState();
}

class _PlayerStatRankingPageState extends ConsumerState<PlayerStatRankingPage> {
  late StatisticsPeriod _period = widget.initialPeriod;
  final _scroll = ScrollController();
  final _highlightedRow = GlobalKey();

  /// Le défilement vers le joueur ne se fait qu'une fois par période : on ne
  /// reprend pas la main sur quelqu'un qui fait défiler la liste.
  StatisticsPeriod? _scrolledFor;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(statisticsPeriodProvider(_period));
    await ref.read(statisticsPeriodProvider(_period).future);
  }

  void _scrollToHighlighted(int index) {
    if (_scrolledFor == _period) return;
    _scrolledFor = _period;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      // Les lignes lointaines ne sont pas encore construites : on s'en
      // approche d'abord, puis on centre la ligne une fois qu'elle existe.
      final target = math.max(0.0, (index - 2) * _estimatedRowHeight);
      _scroll.jumpTo(math.min(target, _scroll.position.maxScrollExtent));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final rowContext = _highlightedRow.currentContext;
        if (!mounted || rowContext == null) return;
        Scrollable.ensureVisible(
          rowContext,
          alignment: .6,
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final stat = widget.stat;
    if (stat == null) {
      return const NuitPage(
        titre: 'Classement',
        centre: true,
        enfants: [_unknownStat],
      );
    }
    return PlayerCardLinkScope(
      enabled: true,
      child: NuitPage(
        titre: stat.fullLabel,
        surTire: _refresh,
        defilement: _scroll,
        enfants: [
          NuitOnglets(
            nom: 'Période',
            choix: const [
              (StatisticsPeriod.current, 'Saison'),
              (StatisticsPeriod.previous, 'Précédente'),
              (StatisticsPeriod.allTime, 'Carrière'),
            ],
            valeur: _period,
            onChange: (value) => setState(() => _period = value),
          ),
          _table(context, stat),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, PlayerStat stat) {
    final async = ref.watch(statisticsPeriodProvider(_period));
    // Seuil des moyennes de la saison en cours : il dépend du nombre de
    // matchs de l'équipe, comme sur la fiche.
    final teamMatches = _period == StatisticsPeriod.current
        ? ref
            .watch(teamStatisticsPeriodProvider(StatisticsPeriod.current))
            .asData
            ?.value
            .matchesPlayed
        : null;

    return async.when(
      loading: () => const NuitSeule.attend(),
      error: (error, _) => _Message(
        title: 'Classement indisponible',
        message: humanizeError(error),
      ),
      data: (data) {
        if (data.players.isEmpty) {
          return _Message(
            title: 'Pas encore de statistiques',
            message: 'Les stats apparaîtront après le premier match validé.',
          );
        }
        if (stat == PlayerStat.assists && !statisticsShowsAssistsColumn(data)) {
          return _Message(
            title: 'Pas de passes décisives',
            message: 'Les passes décisives n’étaient pas encore suivies '
                'sur cette période.',
          );
        }

        final minMatches = averageRankingMinMatches(
          data.period,
          teamMatches: teamMatches,
          players: data.players,
        );
        final entries =
            rankPlayersOnStat(data.players, stat, minMatches: minMatches);
        final key = widget.playerKey;
        final highlighted = key == null
            ? -1
            : entries.indexWhere((e) => isPlayerOfCard(e.player, key));
        if (highlighted >= 0) _scrollToHighlighted(highlighted);

        return _ClassementNuit(
          lignes: entries,
          stat: stat,
          mini: minMatches,
          moi: highlighted,
          cleMoi: _highlightedRow,
        );
      },
    );
  }
}

const _unknownStat = _Message(
  title: 'Classement introuvable',
  message: 'Ce lien ne désigne aucune statistique.',
);

class _Message extends StatelessWidget {
  const _Message({
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return NuitSeule(
      icone: NuitIcones.barChart,
      titre: title,
      texte: message,
    );
  }
}
