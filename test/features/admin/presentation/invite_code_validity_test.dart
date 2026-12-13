import 'package:petit_filet/features/admin/presentation/club_settings_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 13, 12);

  Future<void> pump(WidgetTester tester, DateTime? expiresAt) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InviteCodeValidity(expiresAt: expiresAt, now: now),
        ),
      ),
    );
  }

  testWidgets('code sans date de fin : on le dit', (tester) async {
    await pump(tester, null);
    expect(find.text('Ce code n’a pas de date de fin.'), findsOneWidget);
  });

  testWidgets('code valable : la date de fin est donnée en français', (
    tester,
  ) async {
    await pump(tester, DateTime.utc(2026, 12, 30, 10));
    expect(find.text('Valable jusqu’au 30 décembre 2026.'), findsOneWidget);
  });

  testWidgets('le premier du mois s’écrit « 1er »', (tester) async {
    await pump(tester, DateTime.utc(2027, 1, 1, 10));
    expect(find.text('Valable jusqu’au 1er janvier 2027.'), findsOneWidget);
  });

  testWidgets('code expiré : l’administrateur est prévenu', (tester) async {
    await pump(tester, DateTime.utc(2026, 12, 1, 10));
    expect(find.textContaining('Ce code a expiré le 1er décembre 2026'),
        findsOneWidget);
    expect(find.textContaining('Change le code'), findsOneWidget);
  });

  test('le club lit la date de fin du code envoyée par la base', () {
    final club = Club.fromJson({
      'id': 'c1',
      'name': 'FC Tests',
      'short_name': 'FCT',
      'invite_code': 'ABCDEFGH',
      'invite_code_expires_at': '2026-12-30T10:00:00+00:00',
    });
    expect(club.inviteCodeExpiresAt, DateTime.utc(2026, 12, 30, 10));

    final neuf = Club.fromJson({
      'id': 'c2',
      'name': 'FC Neuf',
      'short_name': 'FCN',
      'invite_code': 'ABCDEFGH',
      'invite_code_expires_at': null,
    });
    expect(neuf.inviteCodeExpiresAt, isNull);
  });
}
