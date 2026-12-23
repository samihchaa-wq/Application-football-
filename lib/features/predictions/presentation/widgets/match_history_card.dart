import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/widgets/calendar_compact_row.dart';
import 'package:petit_filet/core/widgets/calendar_scoreline.dart'
    show CalendarCardActionsOverlay;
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
  Widget build(BuildContext context, WidgetRef ref) => row(context);

  /// La ligne elle-même : le calendrier en lit la hauteur sans l'afficher.
  CalendarCompactRow row(BuildContext context) {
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
    final opponentName = match.opponentName ?? 'Adversaire';
    // Dans l'ordre du match : le domicile à gauche. Le score suit les noms ;
    // sa couleur dit le résultat de notre club.
    final leftScore = match.isHome ? own : opponent;
    final rightScore = match.isHome ? opponent : own;
    final scoreText = hasScore ? '$leftScore – $rightScore' : '—';
    final scoreColor = hasScore
        ? MatchFixture.resultColor(own, opponent)
        : AppTheme.textSecondary;
    final internalScore = match.isInternal &&
            !match.isCancelled &&
            match.isFinished &&
            own != null &&
            opponent != null
        ? '$own – $opponent'
        : null;

    final hasAddress = match.address?.trim().isNotEmpty == true;

    return CalendarCompactRow(
      surface: surface,
      border: border,
      when: match.kickoffAt,
      title: title,
      homeName: match.isInternal
          ? null
          : (match.isHome ? ClubIdentity.name : opponentName),
      awayName: match.isInternal
          ? null
          : (match.isHome ? opponentName : ClubIdentity.name),
      center: CalendarCompactRow.fixtureCenter(scoreText, color: scoreColor),
      strikeTitle: match.isCancelled,
      note: match.isInternal
          ? (match.isCancelled ? 'Annulé' : null)
          : (match.isCancelled
              ? '${match.calendarTypeLabel} · Annulé'
              : match.calendarTypeLabel),
      noteColor: match.isCancelled ? CalendarCardPalette.cancelledBorder : null,
      address: match.address,
      score: internalScore,
      scoreColor: AppTheme.textPrimary,
      // Sous la date quand la carte est assez haute (adresse présente) ; sans
      // adresse la bulle de la date n'a plus de place : le crayon reste alors
      // dans la bande du type, pour ne pas agrandir la carte.
      dayActions: adminActions == null || !hasAddress
          ? null
          : [
              SizedBox.square(
                dimension: CalendarCardActionsOverlay.actionExtent,
                child: IconTheme(
                  data: IconThemeData(color: border),
                  child: adminActions!,
                ),
              ),
            ],
      trailing: adminActions == null || hasAddress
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
