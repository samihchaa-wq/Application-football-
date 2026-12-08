import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/calendar_compact_row.dart';
import 'package:petit_filet/core/widgets/match_fixture.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Ligne serrée d'une rencontre passée dans le Défilé du calendrier.
class MatchHistoryCard extends ConsumerWidget {
  const MatchHistoryCard({required this.match, this.adminActions, super.key});

  final MatchModel match;
  final Widget? adminActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFinishedInternal = match.isInternal && match.isFinished;
    final surface = match.isCancelled
        ? CalendarCardPalette.cancelledSurface
        : CalendarCardPalette.matchSurface(match.matchType);
    final border = match.isCancelled
        ? CalendarCardPalette.cancelledBorder
        : CalendarCardPalette.matchBorder(match.matchType);
    final own = match.ownScore;
    final opponent = match.opponentScore;
    final hasScore = !match.isInternal &&
        !match.isCancelled &&
        match.isFinished &&
        own != null &&
        opponent != null;
    final title = match.isInternal
        ? 'Match entre nous'
        : (match.opponentName ?? 'Adversaire');

    return CalendarCompactRow(
      surface: surface,
      border: border,
      date: AppFormats.calendarDateTimeCompact(match.kickoffAt),
      title: title,
      strikeTitle: match.isCancelled,
      note: match.isCancelled ? 'Match annulé' : null,
      noteColor: CalendarCardPalette.cancelledBorder,
      address: match.address,
      // Toujours « nous – eux » : la ligne ne montre que l'adversaire, la
      // couleur confirme le résultat.
      score: hasScore ? '$own – $opponent' : null,
      scoreColor: hasScore ? MatchFixture.resultColor(own, opponent) : null,
      trailing: adminActions == null
          ? null
          : IconTheme(
              data: IconThemeData(color: border),
              child: SizedBox.square(dimension: 40, child: adminActions),
            ),
      semanticLabel: '${match.calendarTypeLabel}.',
      // Une fois terminé, un « Match entre nous » devient une archive purement
      // informative, et un match annulé n'a plus rien à ouvrir : pas de
      // navigation ni d'indication visuelle cliquable.
      onTap: isFinishedInternal || match.isCancelled
          ? null
          : () => context.push('/matches/${match.id}'),
    );
  }
}
