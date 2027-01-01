import 'dart:math' as math;

import 'package:petit_filet/core/widgets/couronne.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/badges/presentation/badge_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/visage_avatar.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/badge_detail_sheet.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:petit_filet/features/players/data/player_stat_ranking.dart';
import 'package:petit_filet/features/players/presentation/player_card_link.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'player_card_stats.dart';
part 'player_card_nuit.dart';

/// Fiche joueur, ouverte en touchant un nom dans le module Statistiques.
///
/// Les chiffres par période viennent des mêmes classements que l'onglet
/// Joueurs (déjà en cache) ; seuls l'identité et les derniers matchs sont
/// chargés en plus.
class PlayerCardPage extends ConsumerStatefulWidget {
  const PlayerCardPage(
      {super.key, required this.playerKey, this.avatarPelouse});

  final Avatar? avatarPelouse;

  final PlayerCardKey? playerKey;

  @override
  ConsumerState<PlayerCardPage> createState() => _PlayerCardPageState();
}

class _PlayerCardPageState extends ConsumerState<PlayerCardPage> {
  StatisticsPeriod _period = StatisticsPeriod.current;

  /// Une fois l'onglet Carrière ouvert, l'évolution reste chargée tant que la
  /// fiche est ouverte : y revenir ne la recharge pas et ne fait pas sauter
  /// la page.
  bool _careerOpened = false;

  /// Statistique choisie sur le graphique d'évolution ; `null` tant que
  /// l'utilisateur n'en a pas choisi.
  PlayerStat? _evolutionStat;

  Future<void> _refresh(PlayerCardKey key) async {
    for (final period in StatisticsPeriod.values) {
      ref.invalidate(statisticsPeriodProvider(period));
    }
    ref.invalidate(playerCardDetailsProvider(key));
    ref.invalidate(playerSeasonStatsProvider(key));
    ref.invalidate(playerCardBadgesProvider);
    ref.invalidate(avatarDuJoueurProvider);
    await ref.read(playerCardDetailsProvider(key).future);
  }

  void _choosePeriod(StatisticsPeriod period) => setState(() {
        _period = period;
        if (period == StatisticsPeriod.allTime) _careerOpened = true;
      });

  @override
  Widget build(BuildContext context) {
    final key = widget.playerKey;
    final body = key == null
        ? const _Message(
            title: 'Joueur introuvable',
            message: 'Ce lien ne désigne aucun joueur.',
          )
        : _body(context, key);
    return body;
  }

  Widget _evolutionCard(
    PlayerCardKey key,
    AsyncValue<List<PlayerSeasonStats>> seasons,
    bool isGoalkeeper,
  ) =>
      _EvolutionCard(
        seasons: seasons,
        // Un gardien marque peu : ses matchs parlent mieux de lui.
        stat: _evolutionStat ??
            (isGoalkeeper ? PlayerStat.matches : PlayerStat.goals),
        onStatChanged: (stat) => setState(() => _evolutionStat = stat),
        onRetry: () => ref.invalidate(playerSeasonStatsProvider(key)),
      );

  Widget _body(BuildContext context, PlayerCardKey key) {
    final details = ref.watch(playerCardDetailsProvider(key));
    final periodData = ref.watch(statisticsPeriodProvider(_period));
    final allTime = ref.watch(
      statisticsPeriodProvider(StatisticsPeriod.allTime),
    );
    final seasons =
        _careerOpened ? ref.watch(playerSeasonStatsProvider(key)) : null;
    // Sert au seuil de classement de la saison en cours : il ne s'applique
    // qu'une fois passés les premiers matchs de l'équipe.
    final teamMatches = _period == StatisticsPeriod.current
        ? ref
            .watch(teamStatisticsPeriodProvider(StatisticsPeriod.current))
            .asData
            ?.value
            .matchesPlayed
        : null;

    if (details.isLoading && !details.hasValue) {
      return const NuitPage(
        titre: 'Fiche joueur',
        centre: true,
        enfants: [NuitSeule.attend()],
      );
    }
    if (details.hasError && !details.hasValue) {
      return _Message(
        title: 'Fiche indisponible',
        message: humanizeError(details.error!),
      );
    }

    final info = details.requireValue;
    final careerRow = allTime.asData?.value.players
        .where((p) => isPlayerOfCard(p, key))
        .firstOrNull;
    if (info.firstName == null && careerRow == null && allTime.hasValue) {
      return const _Message(
        title: 'Pas de fiche joueur',
        message: 'Ce membre n’a encore joué aucun match avec l’équipe.',
      );
    }

    final name = info.firstName ??
        careerRow?.playerName ??
        capitalizePersonName(key.fullName);
    final isGoalkeeper = careerRow?.isGoalkeeper ?? key.isGoalkeeper;

    return _nuit(
      cle: key,
      info: info,
      nom: name,
      gardien: isGoalkeeper,
      chiffres: periodData,
      matchsEquipe: teamMatches,
      saisons: seasons,
    );
  }
}

String _ordinal(int rank) => rank == 1 ? '1er' : '${rank}e';

final _nameWordStart = RegExp(r"(^|[ '’-])(\p{L})", unicode: true);

/// « FRANÇOIS » ou « françois » deviennent « François » ; « jean-pierre »,
/// « Jean-Pierre ».
String _properCaseName(String value) =>
    value.trim().toLowerCase().replaceAllMapped(
          _nameWordStart,
          (match) => '${match[1]}${match[2]!.toUpperCase()}',
        );

class _Hero extends ConsumerWidget {
  const _Hero({
    required this.name,
    required this.nickname,
    required this.photoUrl,
    required this.profileId,
    required this.avatarPelouse,
    required this.isGoalkeeper,
  });

  final String name;
  final String? nickname;
  final String? photoUrl;
  final String? profileId;
  final Avatar? avatarPelouse;
  final bool isGoalkeeper;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nickname = this.nickname;
    final badge = profileId == null
        ? null
        : ref
            .watch(statisticsBadgeEmblemsProvider)
            .asData
            ?.value[profileId]
            ?.firstOrNull;

    return _TeteNuit(
      nom: _properCaseName(name),
      surnom: nickname,
      photo: photoUrl,
      gardien: isGoalkeeper,
      avatar: ref.watch(avatarDuJoueurProvider(profileId)).valueOrNull ??
          avatarPelouse ??
          Avatar.base,
      badge: badge,
    );
  }
}

/// Matchs joués exigés pour figurer au classement des moyennes (% de
/// victoires, buts par match) : sans ce seuil, un joueur venu une seule fois
/// et reparti vainqueur serait « 1er du club ».
///
/// Toutes saisons : 20 matchs. Saison précédente : 5. Saison en cours : aucun
/// tant que l'équipe a joué 5 matchs ou moins, 5 ensuite. [teamMatches] est
/// le nombre de matchs de l'équipe sur la saison en cours, quand on le
/// connaît ; à défaut, le joueur le plus présent en donne un minimum.
int averageRankingMinMatches(
  StatisticsPeriod period, {
  required int? teamMatches,
  required Iterable<PlayerStatistics> players,
}) {
  switch (period) {
    case StatisticsPeriod.allTime:
      return 20;
    case StatisticsPeriod.previous:
      return 5;
    case StatisticsPeriod.current:
      var played = teamMatches ?? 0;
      for (final p in players) {
        final matches = p.matchesPlayed ?? 0;
        if (matches > played) played = matches;
      }
      return played > 5 ? 5 : 0;
  }
}

class _BadgeSection extends ConsumerWidget {
  const _BadgeSection({required this.profileId});

  final String profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badges = ref.watch(playerCardBadgesProvider(profileId));
    return badges.when(
      loading: () => const NuitSeule.attend(),
      error: (error, _) => _VideNuit('Badges', humanizeError(error)),
      data: (list) => list.isEmpty
          ? const _VideNuit('Badges', 'Aucun badge gagné pour l’instant.')
          : NuitBulle(
              titre: 'Badges',
              child: GrilleBadgesNuit([
                for (final badge in list)
                  TuileBadgeNuit.gagne(
                    badge,
                    neuf: false,
                    onTap: () => _openBadge(context, badge),
                  ),
              ]),
            ),
    );
  }
}

void _openBadge(BuildContext context, ArmoireBadge badge) =>
    showBadgeDetailSheet(
      context,
      badge.def,
      wonYear: badge.wonYear,
      value: badge.displayValue,
      stars: badge.stars,
      showLadder: false,
      showHolders: true,
    );

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return NuitPage(
      titre: 'Fiche joueur',
      centre: true,
      enfants: [
        NuitSeule(icone: NuitIcones.personne, titre: title, texte: message),
      ],
    );
  }
}
