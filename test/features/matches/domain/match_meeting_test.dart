import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/matches/domain/match_meeting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('automatic meeting time is exactly 30 minutes before kickoff', () {
    final kickoff = DateTime(2026, 8, 26, 21);

    expect(
      resolvedMatchMeetingAt(kickoffAt: kickoff),
      DateTime(2026, 8, 26, 20, 30),
    );
  });

  test('custom meeting time overrides automatic meeting time', () {
    final kickoff = DateTime(2026, 8, 26, 21);
    final custom = DateTime(2026, 8, 26, 19, 45);

    expect(
      resolvedMatchMeetingAt(kickoffAt: kickoff, customMeetingAt: custom),
      custom,
    );
  });

  test('legacy custom clock time follows a changed match date', () {
    final previousCustom = DateTime(2026, 8, 26, 19, 45);
    final newKickoff = DateTime(2026, 9, 2, 21);

    expect(
      preserveCustomMeetingTime(
        kickoffAt: newKickoff,
        customMeetingAt: previousCustom,
      ),
      ClubTime.wallClock(2026, 9, 2, 19, 45),
    );
  });

  // 28 mars 2027 : la journée ne dure que 23 heures (passage à l'heure d'été).
  test('rendez-vous la veille : le changement d’heure ne change pas de jour',
      () {
    // Match du lundi 29, rendez-vous le dimanche 28, reporté d'une semaine.
    expect(
      preserveCustomMeetingTime(
        previousKickoffAt: ClubTime.wallClock(2027, 3, 29, 20, 30),
        kickoffAt: ClubTime.wallClock(2027, 4, 5, 20, 30),
        customMeetingAt: ClubTime.wallClock(2027, 3, 28, 18, 0),
      ),
      ClubTime.wallClock(2027, 4, 4, 18, 0),
    );
    // L'inverse : avancé du lundi 5 avril au lundi 29 mars.
    expect(
      preserveCustomMeetingTime(
        previousKickoffAt: ClubTime.wallClock(2027, 4, 5, 20, 30),
        kickoffAt: ClubTime.wallClock(2027, 3, 29, 20, 30),
        customMeetingAt: ClubTime.wallClock(2027, 4, 4, 18, 0),
      ),
      ClubTime.wallClock(2027, 3, 28, 18, 0),
    );
  });

  test('explicit day-before rendez-vous keeps its relative day on reschedule',
      () {
    final previousKickoff = DateTime(2026, 8, 26, 10);
    final previousCustom = DateTime(2026, 8, 25, 20, 30);
    final newKickoff = DateTime(2026, 9, 2, 10);

    expect(
      preserveCustomMeetingTime(
        previousKickoffAt: previousKickoff,
        kickoffAt: newKickoff,
        customMeetingAt: previousCustom,
      ),
      ClubTime.wallClock(2026, 9, 1, 20, 30),
    );
  });

  test('invalid custom time falls back to automatic after kickoff change', () {
    final previousCustom = DateTime(2026, 8, 26, 20, 30);
    final earlierKickoff = DateTime(2026, 9, 2, 20);

    expect(
      preserveCustomMeetingTime(
        kickoffAt: earlierKickoff,
        customMeetingAt: previousCustom,
      ),
      isNull,
    );
  });

  test('custom meeting time must be before kickoff', () {
    final kickoff = DateTime(2026, 8, 26, 21);

    expect(
      validateCustomMeetingAt(
        kickoffAt: kickoff,
        customMeetingAt: DateTime(2026, 8, 26, 21),
      ),
      'L’heure de rendez-vous doit être avant le coup d’envoi.',
    );
    expect(
      validateCustomMeetingAt(
        kickoffAt: kickoff,
        customMeetingAt: DateTime(2026, 8, 26, 20, 59),
      ),
      isNull,
    );
  });
}
