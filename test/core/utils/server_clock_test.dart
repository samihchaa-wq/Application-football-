import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/sports_management/domain/admin_match_selection.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';

/// Audit C1/C2 : l'horloge du téléphone ne décide pas des échéances.
void main() {
  tearDown(ServerClock.reset);

  test('sans mesure, on garde l’heure du téléphone', () {
    expect(ServerClock.offset, Duration.zero);
  });

  test('un téléphone en avance de 10 min est ramené à l’heure du serveur', () {
    final sentAt = DateTime.utc(2026, 12, 2, 12, 10);
    final receivedAt = sentAt.add(const Duration(milliseconds: 200));
    // Le serveur a répondu au milieu de l'aller-retour, à 12 h 00 pile.
    ServerClock.calibrate(
      serverNow: DateTime.utc(2026, 12, 2, 12),
      sentAt: sentAt,
      receivedAt: receivedAt,
    );
    expect(
      ServerClock.offset,
      -const Duration(minutes: 10, milliseconds: 100),
    );
  });

  test('un téléphone en retard avance l’heure du club', () {
    final sentAt = DateTime.now();
    ServerClock.calibrate(
      serverNow: sentAt.add(const Duration(minutes: 5)),
      sentAt: sentAt,
      receivedAt: sentAt,
    );
    final corrected = ClubTime.now().difference(DateTime.now());
    expect(corrected.inMinutes, anyOf(4, 5));
  });

  // Téléphone en avance d'une heure : l'effectif se verrouillait une heure trop
  // tôt et le mauvais match s'ouvrait par défaut.
  test('les fenêtres d’un match suivent l’heure du serveur', () {
    final phone = DateTime.now();
    ServerClock.calibrate(
      serverNow: phone.subtract(const Duration(hours: 1)),
      sentAt: phone,
      receivedAt: phone,
    );

    // Dans 5 minutes d'après le téléphone, dans 1 h 05 en vrai.
    final kickoff = phone.add(const Duration(minutes: 5));
    expect(isMatchAdminEditLocked(kickoff), isFalse);
    expect(isMatchPredictionClosed(kickoff), isFalse);
    expect(isMatchLiveTooEarly(kickoff), isTrue);
    expect(
      matchDisplayPhase(
        kickoffAt: kickoff,
        status: 'prochain',
        plannedDurationMinutes: 90,
      ),
      MatchDisplayPhase.next,
    );

    // Déjà commencé d'après le téléphone, dans 50 minutes en vrai.
    final soon = phone.subtract(const Duration(minutes: 10));
    expect(pastKickoffError(soon), isNull);
    expect(newMatchKickoffError(soon), isNull);
    expect(
      defaultAdminMatchId([
        AdminSportMatch.fromJson({
          'id': 'suivant',
          'kickoff_at':
              soon.add(const Duration(days: 7)).toUtc().toIso8601String(),
        }),
        AdminSportMatch.fromJson({
          'id': 'du-jour',
          'kickoff_at': soon.toUtc().toIso8601String(),
        }),
      ]),
      'du-jour',
    );
  });
}
