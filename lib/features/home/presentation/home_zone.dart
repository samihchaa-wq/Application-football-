import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/count_up.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Les modules que le joueur fait défiler dans la bulle du bas de l'Accueil.
enum HomeBlock { form, badges, stats, streak }

/// Module affiché, mémorisé sur le téléphone, séparément pour chaque compte.
class HomeZoneController extends StateNotifier<HomeBlock> {
  HomeZoneController(this._userId) : super(HomeBlock.form) {
    _load();
  }

  final String? _userId;
  bool _touched = false;

  String get _key => 'home_zone_block_${_userId ?? 'anonyme'}';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_key);
      if (_touched || !mounted) return;
      for (final block in HomeBlock.values) {
        if (block.name == name) state = block;
      }
    } catch (_) {
      // Pas de mémoire disponible : on reste sur le premier module.
    }
  }

  Future<void> select(HomeBlock block) async {
    _touched = true;
    state = block;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, block.name);
    } catch (_) {
      // Le choix reste valable jusqu'à la fermeture de l'appli.
    }
  }
}

final homeZoneProvider = StateNotifierProvider<HomeZoneController, HomeBlock>((
  ref,
) {
  final userId = ref.watch(
    authControllerProvider.select((state) => state.profile?.id),
  );
  return HomeZoneController(userId);
});

/// Résultat vu du club : « V », « N » ou « D ».
String _result(MatchModel m) => m.ownScore! > m.opponentScore!
    ? 'V'
    : m.ownScore! == m.opponentScore!
        ? 'N'
        : 'D';

/// Un match d'avant l'appli, comme les autres.
MatchModel matchFromHistory(HistoricalMatchResult match) => MatchModel(
      id: match.id,
      seasonId: '',
      opponentId: '',
      kickoffAt: match.date,
      isHome: match.isHome,
      plannedDurationMinutes: 90,
      status: 'archive',
      ownScore: match.ownScore,
      opponentScore: match.opponentScore,
      opponentName: match.opponentName,
      matchType: match.matchType ?? '',
      address: match.address,
    );

/// Séries en cours de l'équipe, d'après ses matchs joués (hors matchs entre
/// nous), du plus récent au plus ancien.
({int wins, int unbeaten}) teamStreaks(List<MatchModel> matches) {
  final played = [
    for (final m in matches)
      if (!m.isCancelled &&
          !m.isInternal &&
          m.ownScore != null &&
          m.opponentScore != null)
        m,
  ]..sort((a, b) => b.kickoffAt.compareTo(a.kickoffAt));
  var wins = 0;
  var unbeaten = 0;
  for (final m in played) {
    if (_result(m) != 'V') break;
    wins++;
  }
  for (final m in played) {
    if (_result(m) == 'D') break;
    unbeaten++;
  }
  return (wins: wins, unbeaten: unbeaten);
}

class HomeZone extends ConsumerWidget {
  const HomeZone({
    super.key,
    required this.matches,
    required this.badgesEnabled,
    required this.statsEnabled,
  });

  final List<MatchModel> matches;
  final bool badgesEnabled;
  final bool statsEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = [
      for (final b in HomeBlock.values)
        if ((b != HomeBlock.badges || badgesEnabled) &&
            (b != HomeBlock.stats || statsEnabled))
          b,
    ];
    final stored = ref.watch(homeZoneProvider);
    final current = all.contains(stored) ? stored : all.first;
    void go(int d) => ref
        .read(homeZoneProvider.notifier)
        .select(all[(all.indexOf(current) + d + all.length) % all.length]);

    final gold = current == HomeBlock.badges;
    final border = gold
        ? CalendarCardPalette.eventBorder
        : CalendarCardPalette.finishedBorder;
    // Titre et flèches en clair : le gris du liseré est trop foncé sur le
    // bandeau sombre. Seul l'or des badges se lit déjà bien.
    final titleColor = gold ? border : AppTheme.textPrimary;
    final surface = gold
        ? CalendarCardPalette.eventSurface
        : CalendarCardPalette.finishedSurface;
    final title = switch (current) {
      HomeBlock.form => 'FORME ACTUELLE',
      HomeBlock.badges => 'DERNIERS BADGES',
      HomeBlock.stats => 'MES STATS DE SAISON',
      HomeBlock.streak => 'SÉRIE EN COURS',
    };
    final body = switch (current) {
      HomeBlock.form => const _FormBody(),
      HomeBlock.badges => const _BadgesBody(),
      HomeBlock.stats => const _StatsBody(),
      HomeBlock.streak => _StreakBody(streaks: teamStreaks(matches)),
    };

    Widget arrow(IconData icon, String tip, int d) => SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: tip,
            onPressed: () => go(d),
            icon: Icon(icon, size: 26, color: titleColor),
          ),
        );
    final band = Container(
      color: Colors.black.withValues(alpha: .24),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          arrow(Icons.chevron_left, 'Module précédent', -1),
          Expanded(
            child: Semantics(
              label: 'Module ${all.indexOf(current) + 1} sur ${all.length}, '
                  '$title',
              excludeSemantics: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 1.4,
                  height: 1.1,
                  color: titleColor,
                ),
              ),
            ),
          ),
          arrow(Icons.chevron_right, 'Module suivant', 1),
        ],
      ),
    );
    final dots = ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final b in all)
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: b == current ? border : border.withValues(alpha: .3),
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: GestureDetector(
        // Un glissé du doigt change aussi de module.
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200) go(1);
          if (v > 200) go(-1);
        },
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: surface,
          shape: PfCardBorder(
            radius: AppTheme.radiusMd,
            borderColor: border,
            borderWidth: 1.2,
            flat: true,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              band,
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                // Même hauteur pour tous les modules (suit le texte agrandi).
                child: SizedBox(
                  height: 96 *
                      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3),
                  // Petit écran et très gros texte : le contenu rétrécit au lieu
                  // d'être coupé.
                  child: LayoutBuilder(
                    builder: (context, box) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(width: box.maxWidth, child: body),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 6),
                child: dots,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: AppTheme.textSecondary),
      );
}

class _Figure extends StatelessWidget {
  const _Figure(this.value, this.label, {this.color = AppTheme.textPrimary});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CountUpText(
          value,
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontSize: 26,
            fontWeight: FontWeight.w400,
            height: 1.1,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

/// Mes 5 derniers matchs (vus du club), du plus ancien au plus récent.
class _FormBody extends ConsumerWidget {
  const _FormBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(
      authControllerProvider.select((state) => state.profile?.id),
    );
    if (me == null) {
      return const _Empty('Tes prochains résultats s’afficheront ici.');
    }
    final details = ref.watch(
      playerCardDetailsProvider((
        profileId: me,
        fullName: '',
        isGoalkeeper: false,
      )),
    );
    // « Aucun match joué » ne s'affiche qu'une fois la réponse reçue : pendant
    // le chargement ou en cas d'erreur, le dire serait faux.
    if (details.isLoading && !details.hasValue) {
      return const _Empty('Chargement…');
    }
    if (details.hasError && !details.hasValue) {
      return const _Empty('Impossible de charger ta forme.');
    }
    final games = details.valueOrNull?.recentMatches.take(5).toList() ??
        const <PlayerMatchLine>[];
    if (games.isEmpty) {
      return const _Empty('Tes prochains résultats s’afficheront ici.');
    }
    final text = Theme.of(context).textTheme;
    Color color(String r) => switch (r) {
          'V' => AppTheme.resultWin,
          'N' => AppTheme.resultDraw,
          _ => AppTheme.resultLoss,
        };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final g in games.reversed)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color(g.result).withValues(alpha: .18),
                  border: Border.all(color: color(g.result), width: 1.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  g.result,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: color(g.result),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                g.scoreLabel,
                style: text.bodySmall?.copyWith(color: AppTheme.textSecondary),
              ),
            ],
          ),
      ],
    );
  }
}

class _BadgesBody extends ConsumerWidget {
  const _BadgesBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final armoire = ref.watch(myArmoireProvider);
    final recent =
        armoire.valueOrNull?.recent.take(4).toList() ?? const <ArmoireBadge>[];
    if (armoire.isLoading && recent.isEmpty) return const _Empty('Chargement…');
    if (recent.isEmpty) return const _Empty('Aucun badge pour le moment.');
    return InkWell(
      onTap: () => context.push('/armoire'),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final b in recent)
            BadgeEmblem(
              emoji: b.def.emoji,
              imageUrl: b.def.imageUrl,
              color: b.def.color,
              baremeLabel: baremeLabelFor(b.def.metric, b.displayValue),
              descriptor: badgeDescriptorFor(
                code: b.def.code,
                metric: b.def.metric,
                category: b.def.category,
                name: b.def.name,
                year: b.wonYear,
              ),
              showStar: b.def.hasStar,
              size: 64,
            ),
        ],
      ),
    );
  }
}

/// Mes chiffres de la saison en cours.
class _StatsBody extends ConsumerWidget {
  const _StatsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(
      authControllerProvider.select((state) => state.profile?.id),
    );
    final data = ref.watch(statisticsPeriodProvider(StatisticsPeriod.current));
    PlayerStatistics? mine;
    for (final p in data.valueOrNull?.players ?? const <PlayerStatistics>[]) {
      if (me != null && p.profileId == me) mine = p;
    }
    if (data.isLoading && mine == null) return const _Empty('Chargement…');
    if (mine == null) return const _Empty('Pas encore de stats cette saison.');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _Figure('${mine.matchesPlayed ?? 0}', 'Matchs')),
        Expanded(child: _Figure('${mine.goals}', 'Buts')),
        Expanded(
          child: _Figure(
            '${mine.assists}',
            mine.assists > 1 ? 'Passes décisives' : 'Passe décisive',
          ),
        ),
        Expanded(child: _Figure('${mine.hdm}', 'Homme du match')),
      ],
    );
  }
}

class _StreakBody extends StatelessWidget {
  const _StreakBody({required this.streaks});
  final ({int wins, int unbeaten}) streaks;

  @override
  Widget build(BuildContext context) {
    if (streaks.unbeaten == 0 && streaks.wins == 0) {
      return const _Empty('Pas de série en cours.');
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Figure(
            '${streaks.wins}',
            streaks.wins > 1 ? 'victoires d\'affilée' : 'victoire d\'affilée',
            color: AppTheme.success,
          ),
        ),
        Expanded(
          child: _Figure(
            '${streaks.unbeaten}',
            streaks.unbeaten > 1 ? 'matchs sans défaite' : 'match sans défaite',
            color: AppTheme.success,
          ),
        ),
      ],
    );
  }
}
