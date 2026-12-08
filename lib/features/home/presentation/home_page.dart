import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/calendar_scoreline.dart';
import 'package:petit_filet/core/widgets/match_fixture.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/home/presentation/home_week_strip.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/match_availability_provider.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/motm_vote_sheet.dart';

/// Accueil : « maintenant ». Le dernier match, le prochain, les derniers
/// badges, sur une seule page.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(matchesControllerProvider.notifier).load(allSeasons: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(matchesControllerProvider);
    final now = DateTime.now();
    final live = [
      for (final m in state.matches)
        if (!m.isCancelled) m,
    ];
    final past = live.where((m) => m.isFinishedAt()).toList()
      ..sort((a, b) => b.kickoffAt.compareTo(a.kickoffAt));
    final next = live.where((m) => !m.isFinishedAt()).toList()
      ..sort((a, b) => a.kickoffAt.compareTo(b.kickoffAt));
    final badgesOn = ref.watch(clubModuleEnabledProvider(ClubModule.badges));

    return Scaffold(
      appBar: PfAppBar(
        title: const Text('Accueil'),
        actions: pfHomeActions(context),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          HomeWeekStrip(matches: state.matches, events: const []),
          if (state.isLoading && state.matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (past.isEmpty && next.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('Aucun match pour le moment.')),
            ),
          if (past.isNotEmpty)
            _Spaced(child: _LastMatchBubble(match: past.first)),
          if (next.isNotEmpty)
            _Spaced(child: _NextMatchBubble(match: next.first, now: now)),
          if (badgesOn) const _Spaced(child: _BadgesBubble()),
        ],
      ),
    );
  }
}

class _Spaced extends StatelessWidget {
  const _Spaced({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: child,
      );
}

Color _surface(MatchModel m) =>
    CalendarCardPalette.matchSurface(m.matchType, unknownAsFinished: true);
Color _border(MatchModel m) =>
    CalendarCardPalette.matchBorder(m.matchType, unknownAsFinished: true);

class _LastMatchBubble extends ConsumerWidget {
  const _LastMatchBubble({required this.match});
  final MatchModel match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final own = match.ownScore;
    final opp = match.opponentScore;
    final opponentName = match.opponentName ?? 'Adversaire';
    final left = match.isHome ? ClubIdentity.name : opponentName;
    final right = match.isHome ? opponentName : ClubIdentity.name;
    // Le score suit l'ordre des noms (domicile d'abord) ; sa couleur dit le
    // résultat de notre club.
    final leftScore = match.isHome ? own : opp;
    final rightScore = match.isHome ? opp : own;
    final scoreText =
        own == null || opp == null ? '– –' : '$leftScore – $rightScore';
    final scoreColor = own == null || opp == null
        ? AppTheme.textSecondary
        : MatchFixture.resultColor(own, opp);
    final vote = ref.watch(sportMotmVoteProvider(match.id)).valueOrNull;
    final canVote = vote != null &&
        vote.state == SportMotmVoteState.open &&
        vote.canVote &&
        !vote.hasVoted;
    final winners = vote != null && vote.state == SportMotmVoteState.closed
        ? vote.winners
        : const <SportMotmCandidate>[];

    return PfBubble(
      surface: _surface(match),
      border: _border(match),
      title: 'DERNIER MATCH',
      trailing: AppFormats.calendarDateTimeCompact(
        match.kickoffAt,
        includeTime: false,
      ),
      onTap: () => context.push('/matches/${match.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TeamsLine(
            left: left,
            right: right,
            center: Text(
              scoreText,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 26,
                fontWeight: FontWeight.w400,
                height: 1.1,
                color: scoreColor,
              ),
            ),
          ),
          if (canVote) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.center,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 36),
                ),
                onPressed: () => showMotmVoteSheet(context, match.id),
                child: const Text('Voter'),
              ),
            ),
          ],
          if (winners.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              textAlign: TextAlign.center,
              'Homme du match : ${winners.map((w) => w.displayName).join(', ')}',
              style: text.bodyMedium?.copyWith(color: AppTheme.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _NextMatchBubble extends ConsumerStatefulWidget {
  const _NextMatchBubble({required this.match, required this.now});
  final MatchModel match;
  final DateTime now;

  @override
  ConsumerState<_NextMatchBubble> createState() => _NextMatchBubbleState();
}

class _NextMatchBubbleState extends ConsumerState<_NextMatchBubble> {
  Timer? _timer;
  late DateTime _now = widget.now;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _countdown(Duration d) {
    if (d.isNegative) return 'En cours';
    if (d.inDays >= 1) return 'Dans ${d.inDays} j ${d.inHours % 24} h';
    if (d.inHours >= 1) return 'Dans ${d.inHours} h ${d.inMinutes % 60} min';
    return 'Dans ${d.inMinutes} min';
  }

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final text = Theme.of(context).textTheme;
    final board =
        ref.watch(matchAvailabilityBoardProvider(match.id)).valueOrNull;
    final predictionsOn =
        ref.watch(clubModuleEnabledProvider(ClubModule.predictions));
    // Même fiche que dans le Calendrier : infos, présence et composition.
    final serverNow = ServerClock.now();
    final serverAvailability =
        ref.watch(myMatchAvailabilityProvider(match.id)).valueOrNull;
    final availabilityIsOpen = serverNow.isBefore(match.kickoffAt) &&
        (serverAvailability?.canRespond == true ||
            (serverAvailability == null &&
                !serverNow.isBefore(matchFeaturesOpenAt(match.kickoffAt))));
    final detailsRoute = availabilityIsOpen
        ? '/matches/${match.id}/lineup?section=info'
        : '/matches/${match.id}/lineup?section=info&infoOnly=true';
    final closed = match.predictionsClosedAt;
    final predictionOpen = predictionsOn &&
        match.kickoffAt.isAfter(_now) &&
        (closed == null || closed.isAfter(_now));

    return PfBubble(
      surface: _surface(match),
      border: _border(match),
      title: 'PROCHAIN MATCH',
      trailing: match.calendarTypeLabel,
      onTap: () => context.push(detailsRoute),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TeamsLine(
            left: match.isHome
                ? ClubIdentity.name
                : (match.opponentName ?? 'Adversaire'),
            right: match.isHome
                ? (match.opponentName ?? 'Adversaire')
                : ClubIdentity.name,
            center: Text(
              '—',
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 22,
                fontWeight: FontWeight.w400,
                height: 1.1,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            textAlign: TextAlign.center,
            '${AppFormats.calendarDateTimeCompact(match.kickoffAt)} · '
            '${_countdown(match.kickoffAt.difference(_now))}',
            style: text.bodyMedium?.copyWith(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 10),
          MatchAvailabilitySelector(matchId: match.id, embeddedOnDark: true),
          if (board != null || predictionOpen) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (board != null)
                  Text(
                    'Joueurs ${board.presentCount}/${board.squadSizeLimit}',
                    style: text.bodyMedium,
                  ),
                const Spacer(),
                if (predictionOpen)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 36),
                    ),
                    onPressed: () =>
                        context.push('/matches/${match.id}/prediction'),
                    child: const Text('Pronostiquer'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BadgesBubble extends ConsumerWidget {
  const _BadgesBubble();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final armoire = ref.watch(myArmoireProvider).valueOrNull;
    final recent = armoire?.recent.take(4).toList() ?? const [];
    if (recent.isEmpty) return const SizedBox.shrink();
    return PfBubble(
      surface: CalendarCardPalette.eventSurface,
      border: CalendarCardPalette.eventBorder,
      title: 'DERNIERS BADGES',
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
              ),
              showStar: b.def.hasStar,
              size: 64,
            ),
        ],
      ),
    );
  }
}

/// « Équipe — score — équipe » : les deux équipes occupent chacune la moitié de
/// la largeur, donc le score (ou le tiret) tombe pile au centre de la bulle,
/// quelle que soit la longueur des noms. Même principe que le calendrier.
class _TeamsLine extends StatelessWidget {
  const _TeamsLine({
    required this.left,
    required this.right,
    required this.center,
  });

  final String left;
  final String right;
  final Widget center;

  @override
  Widget build(BuildContext context) {
    Widget team(String name) => CalendarTeamName(
          name: name,
          color: AppTheme.textPrimary,
          fontSize: 17,
          limitLines: false,
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: Center(child: team(left))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: center,
        ),
        Expanded(child: Center(child: team(right))),
      ],
    );
  }
}
