import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/matches/domain/club_event.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';

/// Sept jours glissants : aujourd'hui toujours au milieu, trois jours avant et
/// trois jours après. Aujourd'hui en rond plein, un jour de match cerclé de
/// la couleur de son type, un point doré sous un événement.
class HomeWeekStrip extends StatelessWidget {
  const HomeWeekStrip({
    super.key,
    required this.matches,
    required this.events,
    this.today,
  });

  final List<MatchModel> matches;
  final List<ClubEvent> events;

  /// Jour affiché comme « aujourd'hui » (tests) ; sinon l'heure du club.
  final DateTime? today;

  static DateTime _day(DateTime d) {
    final local = d.toClub();
    return DateTime(local.year, local.month, local.day);
  }

  @override
  Widget build(BuildContext context) {
    final now = _day(today ?? ClubTime.now());
    final days = [
      for (var i = -3; i <= 3; i++) DateTime(now.year, now.month, now.day + i),
    ];

    MatchModel? matchOn(DateTime day) {
      for (final match in matches) {
        if (match.isCancelled) continue;
        if (_day(match.kickoffAt) == day) return match;
      }
      return null;
    }

    bool eventOn(DateTime day) =>
        events.any((event) => _day(event.startsAt) == day);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          for (final day in days)
            Expanded(
              child: _Day(
                day: day,
                isToday: day == now,
                isPast: day.isBefore(now),
                match: matchOn(day),
                hasEvent: eventOn(day),
              ),
            ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.isToday,
    required this.isPast,
    required this.match,
    required this.hasEvent,
  });

  final DateTime day;
  final bool isToday;
  final bool isPast;
  final MatchModel? match;
  final bool hasEvent;

  static double _circleSize(BuildContext context) {
    final digits = MediaQuery.textScalerOf(context).scale(17) * 1.25;
    return digits < 34 ? 34 : digits;
  }

  @override
  Widget build(BuildContext context) {
    final matchBorder = match == null
        ? null
        : CalendarCardPalette.matchBorder(match!.matchType);
    final matchSurface = match == null
        ? null
        : CalendarCardPalette.matchSurface(match!.matchType);
    final letter = AppFormats.weekdayShort(day).substring(0, 1);
    final textColor = isToday
        ? AppTheme.onPrimaryButton
        : isPast
            ? AppTheme.textFaint
            : AppTheme.textPrimary;
    final description = [
      '${AppFormats.weekdayLong(day)} ${day.day}',
      if (isToday) 'aujourd’hui',
      if (match != null) 'match',
      if (hasEvent) 'événement',
    ].join(', ');

    return Semantics(
      label: description,
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            letter,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: isToday ? AppTheme.textPrimary : AppTheme.textFaint,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
          ),
          const SizedBox(height: 3),
          Container(
            // Le rond grandit avec le texte agrandi : le numéro ne déborde pas.
            width: _circleSize(context),
            height: _circleSize(context),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isToday ? AppTheme.primary : matchSurface,
              border: matchBorder == null
                  ? null
                  : Border.all(color: matchBorder, width: 1.6),
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontFamily: AppTheme.displayFont,
                fontSize: 17,
                fontWeight: FontWeight.w400,
                height: 1.1,
                color: textColor,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hasEvent
                  ? CalendarCardPalette.eventBorder
                  : (matchBorder ?? Colors.transparent),
            ),
          ),
        ],
      ),
    );
  }
}
