import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/calendar_compact_row.dart';
import 'package:petit_filet/core/widgets/match_address_sheet.dart';
import 'package:petit_filet/core/widgets/match_fixture.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Ligne serrée d'un match de l'historique importé, en lecture seule.
/// Un tap ouvre la fiche archivée (composition, buteurs, HDM) quand elle
/// existe ; ces rencontres n'ont ni pronostics ni vote HDM en base.
class HistoricalMatchCard extends StatelessWidget {
  const HistoricalMatchCard({required this.match, super.key});

  final HistoricalMatchResult match;

  @override
  Widget build(BuildContext context) {
    final cleanAddress = match.address?.trim();
    final hasAddress = cleanAddress != null && cleanAddress.isNotEmpty;

    return CalendarCompactRow(
      surface: CalendarCardPalette.matchSurface(
        match.matchType,
        unknownAsFinished: true,
      ),
      border: CalendarCardPalette.matchBorder(
        match.matchType,
        unknownAsFinished: true,
      ),
      date: AppFormats.calendarDateTimeCompact(
        match.date,
        includeTime: match.hasTime,
      ),
      title: match.opponentName,
      address: hasAddress ? cleanAddress : null,
      onAddressTap: hasAddress
          ? () => showMatchAddressSheet(context, cleanAddress)
          : null,
      score: '${match.ownScore} – ${match.opponentScore}',
      scoreColor: MatchFixture.resultColor(match.ownScore, match.opponentScore),
      semanticLabel: match.calendarTypeLabel,
      onTap: () => context.push('/matches/history/${match.id}', extra: match),
    );
  }
}
