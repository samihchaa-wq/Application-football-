import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/widgets/match_address_sheet.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/match_fixture.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_detail_sheet.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/match_live/data/match_live_notification_repository.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_notification_bell.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_availability_board.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';

/// Les trois matchs affichés sur l'Accueil : le dernier joué, celui en cours ou
/// à venir, et le suivant.
class HomeMatchTrio {
  const HomeMatchTrio({this.previous, this.current, this.future});

  final MatchModel? previous;
  final MatchModel? current;
  final MatchModel? future;

  bool get isEmpty => previous == null && current == null && future == null;
}

/// Choisit les trois matchs. Les matchs annulés à venir restent visibles (en
/// rouge) comme dans le Calendrier ; les annulés passés sont ignorés.
HomeMatchTrio pickHomeMatches(List<MatchModel> matches, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final sorted = [...matches]
    ..sort((a, b) => a.kickoffAt.compareTo(b.kickoffAt));

  MatchModel? previous;
  final ahead = <MatchModel>[];
  for (final match in sorted) {
    final phase = match.phase(now: reference);
    if (phase == MatchDisplayPhase.past) {
      previous = match;
    } else if (phase == MatchDisplayPhase.cancelled) {
      if (match.kickoffAt.isAfter(reference)) ahead.add(match);
    } else {
      ahead.add(match);
    }
  }
  return HomeMatchTrio(
    previous: previous,
    current: ahead.isNotEmpty ? ahead[0] : null,
    future: ahead.length > 1 ? ahead[1] : null,
  );
}

/// Les trois derniers badges gagnés, du plus récent au plus ancien.
List<ArmoireBadge> lastEarnedBadges(Armoire armoire, {int count = 3}) {
  final earned = armoire.validated.where((b) => b.awardedAt != null).toList()
    ..sort((a, b) => b.awardedAt!.compareTo(a.awardedAt!));
  return earned.take(count).toList(growable: false);
}

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(matchesControllerProvider);
      if (state.matches.isEmpty && !state.isLoading) {
        ref.read(matchesControllerProvider.notifier).load(allSeasons: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(matchesControllerProvider);
    final trio = pickHomeMatches(state.matches);
    final armoire = ref.watch(myArmoireProvider).valueOrNull;
    final badges =
        armoire == null ? const <ArmoireBadge>[] : lastEarnedBadges(armoire);

    // Même en-tête que le Calendrier : la cloche des notifications y est.
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: PfAppBar(
        title: const SizedBox.shrink(),
        actions: pfHomeActions(context, labeled: true),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenGutter,
          12,
          AppSpacing.screenGutter,
          24,
        ),
        children: [
          if (trio.isEmpty && state.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (trio.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: Text('Aucun match pour le moment.')),
            )
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final match in [
                    trio.previous,
                    trio.current,
                    trio.future
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: match == null
                            ? const SizedBox.shrink()
                            : HomeMatchBubble(match: match),
                      ),
                    ),
                ],
              ),
            ),
          if (badges.isNotEmpty) ...[
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                badges.length == 1
                    ? 'Dernier badge remporté'
                    : 'Derniers badges remportés',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final badge in badges)
                  Expanded(child: _HomeBadgeTile(badge: badge)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Version réduite d'une carte du Calendrier : mêmes couleurs, même ouverture
/// de la fiche du match.
class HomeMatchBubble extends ConsumerWidget {
  const HomeMatchBubble({required this.match, super.key});

  final MatchModel match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = match.phase();
    final cancelled = phase == MatchDisplayPhase.cancelled;
    final live = phase == MatchDisplayPhase.live;
    final past = phase == MatchDisplayPhase.past;
    final surface = cancelled
        ? CalendarCardPalette.cancelledSurface
        : past && match.matchType.isEmpty
            ? CalendarCardPalette.finishedSurface
            : CalendarCardPalette.matchSurface(match.matchType);
    final border = cancelled
        ? CalendarCardPalette.cancelledBorder
        : live
            ? AppTheme.success
            : CalendarCardPalette.matchBorder(match.matchType);
    final theme = Theme.of(context);

    final hasScore =
        past && match.ownScore != null && match.opponentScore != null;
    final ownFirst = match.isHome;
    final homeScore = ownFirst ? match.ownScore : match.opponentScore;
    final awayScore = ownFirst ? match.opponentScore : match.ownScore;

    final own = _HomeTeamLabel(name: ClubIdentity.name, isOwn: true);
    final opponent = _HomeTeamLabel(
      name: match.isInternal
          ? 'Match entre nous'
          : (match.opponentName ?? 'Adversaire'),
      isOwn: false,
    );

    return Card(
      margin: EdgeInsets.zero,
      color: surface,
      shape: PfCardBorder(
        radius: AppTheme.radiusMd,
        borderColor: border,
        borderWidth: 1.2,
        flat: true,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          past
              ? '/matches/${match.id}'
              : '/matches/${match.id}/lineup?section=${live ? 'live' : 'info'}',
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _dateLabel(match.kickoffAt, withTime: !past),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
              if (live || cancelled) ...[
                const SizedBox(height: 4),
                Text(
                  live ? '● DIRECT' : 'Annulé',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: live ? AppTheme.success : AppTheme.error,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              ownFirst ? own : opponent,
              const SizedBox(height: 6),
              if (hasScore)
                Text(
                  '$homeScore – $awayScore',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: MatchFixture.resultColor(
                      match.ownScore!,
                      match.opponentScore!,
                    ),
                    fontWeight: FontWeight.w800,
                  ),
                )
              else
                Text(
                  'VS',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppTheme.textFaint,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              const SizedBox(height: 6),
              ownFirst ? opponent : own,
              if (!past && !cancelled) ...[
                const SizedBox(height: 10),
                _PresenceCount(matchId: match.id),
                const SizedBox(height: 6),
                MatchAvailabilitySelector(
                  matchId: match.id,
                  embeddedOnDark: true,
                  compact: true,
                ),
              ],
              if (past) ...[
                const SizedBox(height: 10),
                _MatchHighlights(matchId: match.id),
              ],
              const Spacer(),
              const SizedBox(height: 8),
              _BubbleActions(match: match),
            ],
          ),
        ),
      ),
    );
  }

  static String _dateLabel(DateTime at, {required bool withTime}) {
    String two(int n) => n.toString().padLeft(2, '0');
    final day = '${two(at.day)}/${two(at.month)}';
    return withTime
        ? '$day · ${two(at.hour)}h${at.minute == 0 ? '' : two(at.minute)}'
        : day;
  }
}

class _HomeTeamLabel extends StatelessWidget {
  const _HomeTeamLabel({required this.name, required this.isOwn});

  final String name;
  final bool isOwn;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      name,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
    );
    if (!isOwn) return label;
    return ValueListenableBuilder<int>(
      valueListenable: ClubRules.revision,
      builder: (context, _, __) {
        // Même réglage que le Calendrier : écusson à la place du nom.
        if (!ClubRules.showCrestInFixtures) return label;
        return Center(
          child: Image(image: ClubIdentity.crestImage, width: 40, height: 40),
        );
      },
    );
  }
}

class _PresenceCount extends ConsumerWidget {
  const _PresenceCount({required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board =
        ref.watch(matchAvailabilityBoardProvider(matchId)).valueOrNull;
    if (board == null) return const SizedBox.shrink();
    final present =
        board.playersWith(MatchAvailabilityBoardStatus.present).length;
    return Text(
      '$present ${present > 1 ? 'présents' : 'présent'} / ${board.squadSizeLimit}',
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppTheme.textSecondary,
          ),
    );
  }
}

class _HomeBadgeTile extends StatelessWidget {
  const _HomeBadgeTile({required this.badge});

  final ArmoireBadge badge;

  @override
  Widget build(BuildContext context) {
    final def = badge.def;
    final at = badge.awardedAt!;
    String two(int n) => n.toString().padLeft(2, '0');
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      onTap: () => showBadgeDetailSheet(context, def),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BadgeEmblem(
              emoji: def.emoji,
              imageUrl: def.imageUrl,
              color: def.color,
              size: 56,
              descriptor: badgeDescriptorFor(
                code: def.code,
                metric: def.metric,
                category: def.category,
                name: def.name,
              ),
              showStar: def.hasStar,
              starCount: badge.stars,
            ),
            const SizedBox(height: 6),
            Text(
              def.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            Text(
              '${two(at.day)}/${two(at.month)}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppTheme.textFaint,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cloche d'alerte de but, comme sur les cartes du Calendrier : seulement pour
/// un match à venir ou en cours pour lequel l'alerte est proposée.
class _GoalBell extends ConsumerWidget {
  const _GoalBell({required this.match});

  final MatchModel match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canHaveAlerts = !match.isInternal &&
        !match.isCancelled &&
        !match.isFinished &&
        !match.isLiveSessionFinished;
    if (!canHaveAlerts) return const SizedBox.shrink();
    final status =
        ref.watch(matchLiveNotificationStatusProvider(match.id)).valueOrNull;
    if (status?.eligible != true) return const SizedBox.shrink();
    return SizedBox.square(
      dimension: 36,
      child: MatchLiveNotificationBell(
        matchId: match.id,
        subscribed: status!.subscribed,
      ),
    );
  }
}

/// Pastille de localisation : ouvre le même menu d'adresse que le Calendrier
/// (itinéraire, copie). Absente si le match n'a pas d'adresse.
class _AddressButton extends StatelessWidget {
  const _AddressButton({required this.match});

  final MatchModel match;

  @override
  Widget build(BuildContext context) {
    final address = match.address?.trim();
    if (address == null || address.isEmpty) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Adresse du match',
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      padding: EdgeInsets.zero,
      icon: const Icon(Icons.location_on_outlined, size: 22),
      color: AppTheme.textPrimary,
      onPressed: () => showMatchAddressSheet(context, address),
    );
  }
}

/// Raccourci « Prono » : ouvre l'onglet Prono de la fiche du match. Absent si
/// les pronostics sont désactivés, pour un match entre nous, ou une fois les
/// pronostics fermés.
class _PredictionButton extends ConsumerWidget {
  const _PredictionButton({required this.match});

  final MatchModel match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled =
        ref.watch(clubModuleEnabledProvider(ClubModule.predictions));
    if (!enabled ||
        match.isInternal ||
        match.isCancelled ||
        isMatchPredictionClosed(match.kickoffAt)) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: 'Pronostic',
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      padding: EdgeInsets.zero,
      icon: const Icon(Icons.sports_score_outlined, size: 22),
      color: AppTheme.textPrimary,
      onPressed: () =>
          context.push('/matches/${match.id}/lineup?section=prediction'),
    );
  }
}

/// Ligne du bas de la bulle, comme le bandeau du bas des cartes du Calendrier :
/// localisation, prono et cloche d'alerte de but, côte à côte.
class _BubbleActions extends StatelessWidget {
  const _BubbleActions({required this.match});

  final MatchModel match;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _AddressButton(match: match),
        _PredictionButton(match: match),
        _GoalBell(match: match),
      ],
    );
  }
}

/// Buteurs, passeurs et homme du match d'un match terminé. Ne montre que les
/// lignes qui ont un contenu ; rien tant que le compte rendu n'est pas là.
class _MatchHighlights extends ConsumerWidget {
  const _MatchHighlights({required this.matchId});

  final String matchId;

  static String _names(
      List<MatchStatLine> lines, int Function(MatchStatLine) count) {
    final withCount = lines.where((l) => count(l) > 0).toList()
      ..sort((a, b) => count(b).compareTo(count(a)));
    return withCount
        .map((l) => count(l) > 1 ? '${l.name} ×${count(l)}' : l.name)
        .join(', ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(matchDetailsProvider(matchId)).valueOrNull;
    if (details == null) return const SizedBox.shrink();
    final scorers = _names(details.playerStats, (l) => l.goals);
    final assisters = _names(details.playerStats, (l) => l.assists);
    final motm = details.startingLineup
        .where((p) => p.isManOfTheMatch)
        .map((p) => p.name)
        .join(', ');
    final rows = <Widget>[
      if (scorers.isNotEmpty)
        _HighlightRow(icon: Icons.sports_soccer_outlined, text: scorers),
      if (assisters.isNotEmpty)
        _HighlightRow(icon: Icons.handshake_outlined, text: assisters),
      if (motm.isNotEmpty)
        _HighlightRow(
          icon: Icons.star_outline_rounded,
          text: motm,
          color: AppTheme.reward,
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          rows[i],
        ],
      ],
    );
  }
}

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({
    required this.icon,
    required this.text,
    this.color = AppTheme.textSecondary,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppTheme.textPrimary,
                  height: 1.2,
                ),
          ),
        ),
      ],
    );
  }
}
