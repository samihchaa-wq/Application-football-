import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_register_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';

class _Clubs implements ClubRepository {
  int appels = 0;

  @override
  Future<ClubRegistration> joinClub({
    required String inviteCode,
    required String firstName,
    required String lastName,
    required String password,
    required String acceptedTermsVersion,
    required AgeConfirmation ageConfirmation,
    String? email,
    String? captchaToken,
  }) async {
    appels++;
    throw StateError(
      'Code d’invitation invalide. Demande-le à ton club.',
    );
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  setUp(() => NouveauDesign.regle(actif: true));
  tearDown(() => NouveauDesign.regle(actif: false));

  Future<void> suite(WidgetTester t, String bouton) async {
    await t.tap(find.widgetWithText(NuitBouton, bouton));
    await t.pumpAndSettle();
  }

  testWidgets(
    'chaque étape dit ce qui manque, et un code refusé ramène au code '
    'sans rien effacer',
    (t) async {
      t.view.physicalSize = const Size(400, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final clubs = _Clubs();
      await t.pumpWidget(
        ProviderScope(
          overrides: [clubRepositoryProvider.overrideWithValue(clubs)],
          child: const MaterialApp(
            home: AuthRegisterPage(captchaSiteKey: ''),
          ),
        ),
      );
      await t.pumpAndSettle();
      await suite(t, 'Continuer');
      expect(find.textContaining('8 à 12 lettres'), findsOneWidget);
      expect(find.text('Étape 1 sur 4'), findsOneWidget);

      await t.enterText(
        find.byKey(const Key('register-invite-code')),
        'abcd-efgh',
      );
      await suite(t, 'Continuer');
      await suite(t, 'Continuer');
      expect(find.text('Écris ton prénom.'), findsOneWidget);
      final champs = find.byType(TextFormField);
      await t.enterText(champs.at(0), 'Karim');
      await t.enterText(champs.at(1), 'Benali');
      await t.enterText(champs.at(2), 'karim@example.com');
      await suite(t, 'Continuer');

      await t.enterText(champs.at(0), 'motdepasse2026');
      await suite(t, 'Continuer');
      expect(find.textContaining('une majuscule de A à Z'), findsOneWidget);
      await t.enterText(champs.at(0), 'MotDePasse2026');
      await t.enterText(champs.at(1), 'MotDePasse2026');
      await suite(t, 'Continuer');

      await suite(t, 'Créer mon compte');
      expect(find.text('Indique si tu as 15 ans ou plus.'), findsOneWidget);
      expect(clubs.appels, 0);
      await t.tap(find.byKey(const Key('register-age-15-or-more')));
      await t.tap(find.byKey(const Key('register-accept-terms')));
      await suite(t, 'Créer mon compte');

      expect(clubs.appels, 1);
      expect(find.text('Étape 1 sur 4'), findsOneWidget);
      expect(
        find.text('Code d’invitation invalide. Demande-le à ton club.'),
        findsOneWidget,
      );
      await suite(t, 'Continuer');
      expect(find.text('Karim'), findsOneWidget);
    },
  );
}
