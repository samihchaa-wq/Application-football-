import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';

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
}
