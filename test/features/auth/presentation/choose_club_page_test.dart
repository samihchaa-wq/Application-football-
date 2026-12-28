import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/choose_club_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/nuit/gestes_nuit.dart';

class _FakeClubRepository implements ClubRepository {
  Map<String, Object?>? claimed;
  StateError? failure;

  @override
  Future<ClubRegistration> claimClub({
    required bool create,
    String? inviteCode,
    String? clubName,
    String? clubShortName,
    required String firstName,
    required String lastName,
    required String acceptedTermsVersion,
    String? acceptedClubContractVersion,
    required AgeConfirmation ageConfirmation,
  }) async {
    if (failure != null) throw failure!;
    claimed = {
      'create': create,
      'code': inviteCode,
      'club': clubName,
      'first': firstName,
      'last': lastName,
      'terms': acceptedTermsVersion,
      'contract': acceptedClubContractVersion,
      'age': ageConfirmation,
    };
    return const ClubRegistration(
      username: 'fabr',
      clubName: 'FC Tests',
      isActive: true,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthController extends AuthController {
  _FakeAuthController() : super(_NoRepository());

  int refreshes = 0;

  @override
  ({String firstName, String lastName}) get suggestedNames =>
      (firstName: 'Fab', lastName: 'Roy');

  @override
  Future<void> refreshProfile() async => refreshes++;
}

class _NoRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();

  @override
  bool get hasSession => false;

  @override
  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) async =>
      null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late _FakeClubRepository clubs;
  late _FakeAuthController auth;

  setUp(() {
    clubs = _FakeClubRepository();
    auth = _FakeAuthController();
  });

  Future<void> pumpPage(WidgetTester tester, {String? code}) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubRepositoryProvider.overrideWithValue(clubs),
          authControllerProvider.overrideWith((ref) => auth),
        ],
        child: MaterialApp(home: ChooseClubPage(initialInviteCode: code)),
      ),
    );
  }

  Future<void> suite(WidgetTester tester, [String texte = 'Continuer']) async {
    await tester.tap(bouton(texte));
    await tester.pumpAndSettle();
  }

  /// Du club, déjà rempli, à la dernière étape. Le nom est déjà connu.
  Future<void> versAccord(WidgetTester tester) async {
    await suite(tester);
    await suite(tester);
  }

  Future<void> acceptConsent(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('register-age-15-or-more')));
    await tester.tap(find.byKey(const Key('register-accept-terms')));
    final contract = find.byKey(const Key('register-accept-club-contract'));
    if (contract.evaluate().isNotEmpty) await tester.tap(contract);
    await tester.pump();
  }

  testWidgets('le lien préremplit le code sans rattachement automatique', (
    tester,
  ) async {
    await pumpPage(tester, code: 'abcd-efgh');
    expect(ecrit(tester, 'Code d’invitation du club'), 'ABCDEFGH');
    expect(clubs.claimed, isNull);
    await versAccord(tester);
    await acceptConsent(tester);
    await tester.tap(find.text('Rejoindre le club'));
    await tester.pumpAndSettle();
    expect(clubs.claimed?['code'], 'ABCDEFGH');
    expect(auth.refreshes, 1);
  });

  testWidgets('une nouvelle invitation remplace le code de la page ouverte', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await pumpPage(tester, code: 'bcde-fghj');
    expect(ecrit(tester, 'Code d’invitation du club'), 'BCDEFGHJ');
    expect(clubs.claimed, isNull);
  });

  testWidgets('le nom connu du compte est prérempli', (tester) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await suite(tester);

    expect(ecrit(tester, 'Prénom'), 'Fab');
    expect(ecrit(tester, 'Nom'), 'Roy');
  });

  testWidgets('rejoindre exige un code valide', (tester) async {
    await pumpPage(tester);
    await suite(tester);

    expect(find.textContaining('Saisis le code d’invitation'), findsOneWidget);
    expect(clubs.claimed, isNull);
  });

  testWidgets('rejoindre envoie le code puis recharge le profil', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.enterText(
      find.byKey(const Key('choose-club-code')),
      'abcd-efgh',
    );
    await versAccord(tester);
    await acceptConsent(tester);
    await tester.tap(find.text('Rejoindre le club'));
    await tester.pumpAndSettle();

    expect(clubs.claimed?['create'], false);
    expect(clubs.claimed?['code'], 'ABCDEFGH');
    expect(clubs.claimed?['terms'], legalVersion);
    expect(clubs.claimed?['contract'], isNull);
    expect(clubs.claimed?['age'], AgeConfirmation.fifteenOrMore);
    expect(auth.refreshes, 1);
  });

  testWidgets('créer un club envoie son nom', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('Créer un club'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('choose-club-name')),
      'FC Villeneuve',
    );
    await versAccord(tester);
    await acceptConsent(tester);
    await tester.tap(find.widgetWithText(NuitBouton, 'Créer mon club'));
    await tester.pumpAndSettle();

    expect(clubs.claimed?['create'], true);
    expect(clubs.claimed?['club'], 'FC Villeneuve');
    expect(clubs.claimed?['contract'], clubContractVersion);
    expect(auth.refreshes, 1);
  });

  testWidgets('créer un club exige d’accepter le contrat du club', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.text('Créer un club'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('choose-club-name')),
      'FC Villeneuve',
    );
    await versAccord(tester);
    await tester.tap(find.byKey(const Key('register-age-15-or-more')));
    await tester.tap(find.byKey(const Key('register-accept-terms')));
    await tester.pump();
    await suite(tester, 'Créer mon club');

    expect(
      find.text('Coche cette case pour créer le club.'),
      findsOneWidget,
    );
    expect(clubs.claimed, isNull);
  });

  testWidgets('le refus du serveur est affiché', (tester) async {
    clubs.failure = StateError('Code d’invitation inconnu.');
    await pumpPage(tester);
    await tester.enterText(
      find.byKey(const Key('choose-club-code')),
      'ABCDEFGH',
    );
    await versAccord(tester);
    await acceptConsent(tester);
    await tester.tap(find.text('Rejoindre le club'));
    await tester.pumpAndSettle();

    expect(find.text('Code d’invitation inconnu.'), findsOneWidget);
    expect(auth.refreshes, 0);
  });

  testWidgets('sans consentement, rien n’est envoyé', (tester) async {
    await pumpPage(tester);
    await tester.enterText(
      find.byKey(const Key('choose-club-code')),
      'ABCDEFGH',
    );
    await versAccord(tester);
    await suite(tester, 'Rejoindre le club');

    expect(find.text('Indique si tu as 15 ans ou plus.'), findsOneWidget);
    expect(clubs.claimed, isNull);
  });

  testWidgets(
      'la touche « Suivant » enchaîne les champs, « OK » valide le dernier', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await suite(tester);

    final actions = tester
        .widgetList<TextField>(find.byType(TextField))
        .map((field) => field.textInputAction)
        .toList();

    expect(actions.length, greaterThan(1));
    expect(
      actions.sublist(0, actions.length - 1),
      everyElement(TextInputAction.next),
    );
    expect(actions.last, TextInputAction.done);
  });
}
