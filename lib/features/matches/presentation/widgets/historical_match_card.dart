import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/widgets/calendar_compact_row.dart';
import 'package:petit_filet/core/widgets/match_address_sheet.dart';
import 'package:petit_filet/core/widgets/match_fixture.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/calendar_carte_nuit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Ligne serrée d'un match de l'historique importé, en lecture seule.
/// Un tap ouvre la fiche archivée (composition, buteurs, HDM) quand elle
/// existe ; ces rencontres n'ont ni pronostics ni vote HDM en base.
class HistoricalMatchCard extends StatelessWidget {
  const HistoricalMatchCard({required this.match, super.key});

  final HistoricalMatchResult match;

  @override
  Widget build(BuildContext context) =>
      NouveauDesign.actif ? carte(context) : row(context);

  /// La même, dans le nouveau design.
  CalendarCarteNuit carte(BuildContext context) => CalendarCarteNuit(
        ligne: row(context),
        genre: CalendarGenreNuit.duMatch(match.matchType, archive: true),
        type: match.calendarTypeLabel ?? '',
        nousAGauche: match.isHome,
        score: (match.ownScore, match.opponentScore),
      );

  /// La ligne elle-même : le calendrier en lit la hauteur sans l'afficher.
  CalendarCompactRow row(BuildContext context) {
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
      when: match.date,
      showTime: match.hasTime,
      title: match.opponentName,
      homeName: match.isHome ? ClubIdentity.name : match.opponentName,
      awayName: match.isHome ? match.opponentName : ClubIdentity.name,
      address: hasAddress ? cleanAddress : null,
      onAddressTap: hasAddress
          ? () => showMatchAddressSheet(context, cleanAddress)
          : null,
      center: CalendarCompactRow.fixtureCenter(
        match.isHome
            ? '${match.ownScore} – ${match.opponentScore}'
            : '${match.opponentScore} – ${match.ownScore}',
        color: MatchFixture.resultColor(match.ownScore, match.opponentScore),
      ),
      note: match.calendarTypeLabel,
      semanticLabel: match.calendarTypeLabel,
      onTap: () => context.push('/matches/history/${match.id}', extra: match),
    );
  }
}
