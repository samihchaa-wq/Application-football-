import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/players/data/member_contacts_repository.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/players/presentation/club_roster_page.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

RosterPlayer _player(
  String id,
  String firstName, {
  String? profileId,
  bool active = true,
}) =>
    RosterPlayer(
      id: id,
      firstName: firstName,
      lastName: '',
      isGoalkeeper: false,
      isCoach: false,
      isActive: active,
      linkedProfileId: profileId,
      linkedProfileName: null,
      linkedProfileUsername: null,
    );

/// Effectif en lecture seule : seuls les administrateurs voient les téléphones.
void main() {
  Future<void> pump(WidgetTester tester, {required bool admin}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isAdminViewProvider.overrideWithValue(admin),
          openSeasonIdProvider.overrideWith((ref) async => 'season-1'),
          rosterProvider('season-1').overrideWith(
            (ref) async => [
              _player('1', 'Yanis', profileId: 'p-yanis'),
              _player('2', 'Adam'),
              _player('3', 'Parti', profileId: 'p-parti', active: false),
            ],
          ),
          clubMemberContactsProvider.overrideWith(
            (ref) async => {
              'p-yanis': PrivateDetails(phone: '06 12 34 56 78'),
            },
          ),
        ],
        child: const MaterialApp(home: ClubRosterPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('un joueur ne voit pas « Pas de coordonnées » (faux)', (
    tester,
  ) async {
    await pump(tester, admin: false);
    expect(find.text('Adam'), findsOneWidget);
    expect(find.text('Pas de coordonnées'), findsNothing);
    expect(find.text('Aucun numéro renseigné'), findsNothing);
  });

  testWidgets('un admin voit les téléphones des joueurs', (tester) async {
    await pump(tester, admin: true);

    expect(find.text('Yanis'), findsOneWidget);
    expect(find.text('06 12 34 56 78'), findsOneWidget);
    expect(find.textContaining('Né(e)'), findsNothing);
    expect(find.byTooltip('Appeler Yanis'), findsOneWidget);
    // Joueur sans compte : pas de numéro.
    expect(find.text('Adam'), findsOneWidget);
    expect(find.text('Aucun numéro renseigné'), findsOneWidget);
    // Retiré de l'effectif : absent.
    expect(find.text('Parti'), findsNothing);
  });
}
