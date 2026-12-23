import 'package:petit_filet/core/security/password_policy.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/auth/presentation/auth_register_page.dart';
import 'package:petit_filet/features/auth/presentation/legal_document_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/legal/data/offer_terms_provider.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:petit_filet/features/legal/domain/offer_terms.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _password = 'MotDePasse2026';

void main() {
  late _FakeClubRepository repository;

  setUp(() => repository = _FakeClubRepository());

  Future<void> pumpPage(
    WidgetTester tester, {
    String? code,
    Size size = const Size(900, 2200),
    String captchaSiteKey = '',
    bool createMode = false,
    ThemeData? theme,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clubRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: AuthRegisterPage(
            initialInviteCode: code,
            captchaSiteKey: captchaSiteKey,
            startInCreateMode: createMode,
          ),
        ),
      ),
    );
  }

  Future<void> giveConsent(WidgetTester tester) async {
    final age = find.byKey(const Key('register-age-15-or-more'));
    await tester.ensureVisible(age);
    await tester.pumpAndSettle();
    await tester.tap(age);
    final terms = find.byKey(const Key('register-accept-terms'));
    await tester.ensureVisible(terms);
    await tester.pumpAndSettle();
    await tester.tap(terms);
    final contract = find.byKey(const Key('register-accept-club-contract'));
    if (contract.evaluate().isNotEmpty) {
      await tester.ensureVisible(contract);
      await tester.pumpAndSettle();
      await tester.tap(contract);
    }
    await tester.pump();
  }

  Future<void> fillIdentity(
    WidgetTester tester, {
    bool consent = true,
    String email = 'karim@example.com',
  }) async {
    await tester.enterText(find.widgetWithText(TextField, 'Prénom'), 'Karim');
    await tester.enterText(find.byKey(const Key('register-email')), email);
    await tester.enterText(find.widgetWithText(TextField, 'Nom'), 'Benali');
    await tester.enterText(
      find.widgetWithText(TextField, 'Mot de passe'),
      _password,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Répète le mot de passe'),
      _password,
    );
    if (consent) await giveConsent(tester);
  }

  testWidgets('le code reçu par le lien est déjà rempli', (tester) async {
    await pumpPage(tester, code: 'abcd-efgh');

    final field = tester.widget<TextField>(
      find.byKey(const Key('register-invite-code')),
    );
    expect(field.controller!.text, 'ABCDEFGH');
  });

  testWidgets(
      'un lien touché pendant l’inscription remplit le code et garde '
      'la saisie', (tester) async {
    await pumpPage(tester, createMode: true);
    await tester.enterText(find.widgetWithText(TextField, 'Prénom'), 'Karim');

    await pumpPage(tester, code: 'abcd-efgh');

    final code = tester.widget<TextField>(
      find.byKey(const Key('register-invite-code')),
    );
    expect(code.controller!.text, 'ABCDEFGH');
    expect(find.text('Karim'), findsOneWidget);
  });

  testWidgets('le retour du téléphone n’efface pas l’inscription', (
    tester,
  ) async {
    await pumpPage(tester, createMode: true);
    await tester.enterText(find.widgetWithText(TextField, 'Prénom'), 'Karim');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quitter l’inscription\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Continuer la saisie'));
    await tester.pumpAndSettle();
    expect(find.text('Karim'), findsOneWidget);
  });

  testWidgets('lire deux textes légaux ne fait pas perdre l’inscription', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/auth/register',
      routes: [
        GoRoute(
          path: '/auth/register',
          builder: (_, __) => const AuthRegisterPage(captchaSiteKey: ''),
        ),
        GoRoute(
          path: '/legal/:slug',
          builder: (_, state) {
            final slug = state.pathParameters['slug']!;
            return LegalDocumentPage(key: ValueKey(slug), slug: slug);
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubRepositoryProvider.overrideWithValue(repository),
          offerTermsProvider.overrideWith((ref) async => const OfferTerms()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.enterText(find.widgetWithText(TextField, 'Prénom'), 'Karim');
    router.push('/legal/cgu');
    await tester.pumpAndSettle();
    final other = find.widgetWithText(
      TextButton,
      legalDocumentBySlug('confidentialite')!.title,
    );
    await tester.scrollUntilVisible(
      other,
      1500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(other);
    await tester.pumpAndSettle();
    expect(
      find.text(legalDocumentBySlug('confidentialite')!.title),
      findsWidgets,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Karim'), findsOneWidget);
  });

  testWidgets('compte créé : l’identifiant est transmis à la connexion', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/auth/register',
      routes: [
        GoRoute(
          path: '/auth/register',
          builder: (_, __) => const AuthRegisterPage(
            initialInviteCode: 'ABCDEFGH',
            captchaSiteKey: '',
          ),
        ),
        GoRoute(
          path: '/auth/sign-in',
          builder: (_, state) => Text('connexion ${state.extra}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clubRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await fillIdentity(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compris'));
    await tester.pumpAndSettle();

    expect(find.text('connexion karimb'), findsOneWidget);
  });

  testWidgets('sans clé anti-robot, l’inscription part sans jeton', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pumpAndSettle();

    expect(repository.joined, 'ABCDEFGH');
    expect(repository.lastCaptchaToken, isNull);
  });

  testWidgets('avec une clé anti-robot, pas d’envoi tant que le jeton manque', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH', captchaSiteKey: 'cle-publique');
    await fillIdentity(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pumpAndSettle();

    expect(repository.joined, isNull);
    expect(find.byKey(const Key('register-form-error')), findsOneWidget);
    expect(find.textContaining('anti-robot'), findsOneWidget);
  });

  testWidgets('rejoindre un club exige un code d’invitation valide', (
    tester,
  ) async {
    await pumpPage(tester);
    await fillIdentity(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pump();

    expect(find.textContaining('code d’invitation'), findsWidgets);
    expect(repository.joined, isNull);
  });

  testWidgets('rejoindre un club envoie le code et annonce l’attente', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pumpAndSettle();

    expect(repository.joined, 'ABCDEFGH');
    expect(find.text('karimb'), findsOneWidget);
    expect(find.textContaining('en attente'), findsOneWidget);
    expect(find.textContaining('FC Tests'), findsOneWidget);
  });

  testWidgets('le lien « Créer mon club » ouvre l’onglet Créer un club', (
    tester,
  ) async {
    await pumpPage(tester, createMode: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('register-invite-code')), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Créer mon club'), findsOneWidget);
  });

  testWidgets('un code d’invitation l’emporte sur le lien de création', (
    tester,
  ) async {
    await pumpPage(tester, code: 'abcd-efgh', createMode: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('register-invite-code')), findsOneWidget);
  });

  testWidgets('créer un club demande son nom et annonce le rôle d’admin', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.text('Créer un club'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('register-invite-code')), findsNothing);
    await fillIdentity(tester, email: '');

    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon club'));
    await tester.pump();
    expect(find.textContaining('Le nom du club'), findsOneWidget);
    expect(repository.created, isNull);
    ScaffoldMessenger.of(tester.element(find.byType(AuthRegisterPage)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('register-club-name')),
      'FC Villeneuve',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon club'));
    await tester.pump();
    expect(find.textContaining('indique ton adresse e-mail'), findsOneWidget);
    expect(repository.created, isNull);
    ScaffoldMessenger.of(tester.element(find.byType(AuthRegisterPage)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('register-email')),
      'karim@example.com',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon club'));
    await tester.pumpAndSettle();

    expect(repository.created, 'FC Villeneuve');
    expect(repository.lastEmail, 'karim@example.com');
    expect(repository.createdContract, clubContractVersion);
    expect(find.text('Équipe créée : FC Villeneuve'), findsOneWidget);
    expect(find.textContaining('Connecte-toi, puis'), findsOneWidget);
  });

  testWidgets('rejoindre un club exige une adresse e-mail', (tester) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester, email: '');
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pump();
    expect(find.textContaining('Indique ton adresse e-mail'), findsOneWidget);
    expect(repository.joined, isNull);
  });

  testWidgets('sans e-mail, le refus s’affiche près du bouton et du champ', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH', size: const Size(320, 2600));
    await fillIdentity(tester, email: '');
    final button = find.widgetWithText(FilledButton, 'Créer mon compte');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    expect(find.byKey(const Key('register-form-error')), findsOneWidget);
    expect(find.text('Adresse e-mail obligatoire.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(repository.joined, isNull);
  });

  testWidgets('l’adresse e-mail est transmise ou refusée', (tester) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester);
    await tester.enterText(
      find.byKey(const Key('register-email')),
      'pas-une-adresse',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pump();
    expect(
      find.textContaining('adresse e-mail n’est pas valide'),
      findsOneWidget,
    );
    expect(repository.joined, isNull);
    ScaffoldMessenger.of(tester.element(find.byType(AuthRegisterPage)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('register-email')),
      'karim@example.com',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pumpAndSettle();
    expect(repository.lastEmail, 'karim@example.com');
  });

  testWidgets('l’inscription exige l’âge et l’acceptation des conditions', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester, consent: false);

    final submit = find.widgetWithText(FilledButton, 'Créer mon compte');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pump();
    expect(find.textContaining('15 ans ou plus'), findsWidgets);
    expect(repository.joined, isNull);
    ScaffoldMessenger.of(tester.element(find.byType(AuthRegisterPage)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await giveConsent(tester);
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.joined, 'ABCDEFGH');
    expect(repository.lastConsent, (
      legalVersion,
      AgeConfirmation.fifteenOrMore,
    ));
  });

  // Recette M03 : viewport logique iPhone ; aucune inscription réelle.
  // Le dépôt factice vérifie les gestes et le contrat client actuels. #160
  // doit remplacer l'ancien ageConfirmation par une naissance validée.
  testWidgets('M03 mobile : invitation et identifiant restent accessibles', (
    tester,
  ) async {
    await pumpPage(tester, code: 'abcd-efgh', size: const Size(390, 844));
    await fillIdentity(tester);
    final email = find.byKey(const Key('register-email'));
    await tester.ensureVisible(email);
    await tester.pumpAndSettle();
    await tester.enterText(email, 'karim@example.com');

    // Le champ e-mail garde le focus et ramènerait la page vers lui :
    // comme une vraie personne, on quitte le champ avant de descendre.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Créer mon compte');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(repository.joined, 'ABCDEFGH');
    expect(repository.lastEmail, 'karim@example.com');
    expect(find.text('karimb'), findsOneWidget);
    expect(find.textContaining('en attente'), findsOneWidget);
  });

  testWidgets('M03 mobile : créer une équipe reste accessible au toucher', (
    tester,
  ) async {
    await pumpPage(tester, size: const Size(390, 844));
    await tester.tap(find.text('Créer un club'));
    await tester.pumpAndSettle();
    final name = find.byKey(const Key('register-club-name'));
    await tester.ensureVisible(name);
    await tester.pumpAndSettle();
    await tester.enterText(name, 'Equipe Fictive');
    final email = find.byKey(const Key('register-email'));
    await tester.ensureVisible(email);
    await tester.pumpAndSettle();
    await tester.enterText(email, 'karim@example.com');
    await fillIdentity(tester);

    final submit = find.widgetWithText(FilledButton, 'Créer mon club');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(repository.created, 'Equipe Fictive');
    expect(repository.createdContract, clubContractVersion);
    expect(find.text('Équipe créée : Equipe Fictive'), findsOneWidget);
  });

  testWidgets('petit téléphone et grand texte : les consignes sont entières', (
    tester,
  ) async {
    await pumpPage(
      tester,
      size: const Size(320, 568),
      theme: AppTheme.light,
      textScale: 1.6,
    );
    final helper = find.text(PasswordPolicy.helperText);
    await tester.ensureVisible(helper);
    await tester.pumpAndSettle();
    expect(
      tester.renderObject<RenderParagraph>(helper).didExceedMaxLines,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('le refus du serveur est affiché tel quel', (tester) async {
    repository.failure = StateError('Code d’invitation inconnu.');
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await tester.pumpAndSettle();

    expect(find.text('Code d’invitation inconnu.'), findsOneWidget);
  });
}

class _FakeClubRepository implements ClubRepository {
  String? joined;
  String? created;
  String? lastEmail;
  String? lastCaptchaToken;
  (String, AgeConfirmation)? lastConsent;
  String? createdContract;
  StateError? failure;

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
    if (failure != null) throw failure!;
    joined = inviteCode;
    lastCaptchaToken = captchaToken;
    lastConsent = (acceptedTermsVersion, ageConfirmation);
    lastEmail = email;
    return const ClubRegistration(
      username: 'karimb',
      clubName: 'FC Tests',
      isActive: false,
    );
  }

  @override
  Future<ClubRegistration> createClub({
    required String clubName,
    String? clubShortName,
    required String firstName,
    required String lastName,
    required String password,
    required String acceptedTermsVersion,
    required String acceptedClubContractVersion,
    required AgeConfirmation ageConfirmation,
    String? email,
    String? captchaToken,
  }) async {
    if (failure != null) throw failure!;
    created = clubName;
    lastCaptchaToken = captchaToken;
    createdContract = acceptedClubContractVersion;
    lastEmail = email;
    return ClubRegistration(
      username: 'karimb',
      clubName: clubName,
      isActive: true,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
