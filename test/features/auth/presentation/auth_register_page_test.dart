import 'package:petit_filet/core/security/captcha_field.dart';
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
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:go_router/go_router.dart';

import '../../../core/nuit/gestes_nuit.dart';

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
        overrides: [
          clubRepositoryProvider.overrideWithValue(repository),
          offerTermsProvider.overrideWith(
            (ref) async =>
                const OfferTerms(basePriceCents: 8250, trialDays: 14),
          ),
        ],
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

  /// Le bouton rouge du bas : l'étape suivante, ou l'envoi à la fin.
  Future<void> suite(WidgetTester tester, [String texte = 'Continuer']) async {
    await tester.tap(bouton(texte));
    await tester.pumpAndSettle();
  }

  /// De la première étape (le club, déjà rempli) à la dernière, sans envoyer.
  Future<void> fillIdentity(WidgetTester tester, {bool consent = true}) async {
    await suite(tester);
    await tester.enterText(champ('Prénom'), 'Karim');
    await tester.enterText(champ('Nom'), 'Benali');
    await tester.enterText(champ('Adresse e-mail'), 'karim@example.com');
    await suite(tester);
    await tester.enterText(champ('Mot de passe'), _password);
    await tester.enterText(champ('Répète le mot de passe'), _password);
    await suite(tester);
    if (consent) await giveConsent(tester);
  }

  testWidgets('le code reçu par le lien est déjà rempli', (tester) async {
    await pumpPage(tester, code: 'abcd-efgh');

    expect(ecrit(tester, 'Code d’invitation du club'), 'ABCDEFGH');
  });

  testWidgets(
      'un lien touché pendant l’inscription remplit le code et garde '
      'la saisie', (tester) async {
    await pumpPage(tester, createMode: true);
    await tester.enterText(champ('Nom du club'), 'FC Villeneuve');
    await suite(tester);
    await tester.enterText(champ('Prénom'), 'Karim');

    await pumpPage(tester, code: 'abcd-efgh');
    await tester.pumpAndSettle();
    expect(ecrit(tester, 'Code d’invitation du club'), 'ABCDEFGH');
    await suite(tester);
    expect(find.text('Karim'), findsOneWidget);
  });

  testWidgets('le retour du téléphone n’efface pas l’inscription', (
    tester,
  ) async {
    await pumpPage(tester, createMode: true);
    await tester.enterText(champ('Nom du club'), 'FC Villeneuve');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quitter l’inscription\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Continuer la saisie'));
    await tester.pumpAndSettle();
    expect(find.text('FC Villeneuve'), findsOneWidget);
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
    await tester.enterText(champ('Code d’invitation du club'), 'ABCDEFGH');
    for (final slug in ['cgu', 'confidentialite']) {
      router.push('/legal/$slug');
      await tester.pumpAndSettle();
      expect(find.text(legalDocumentBySlug(slug)!.title), findsWidgets);
    }
    await tester.tap(find.byTooltip('Retour').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour').last);
    await tester.pumpAndSettle();

    expect(ecrit(tester, 'Code d’invitation du club'), 'ABCDEFGH');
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
    await suite(tester, 'Créer mon compte');
    await tester.tap(bouton('Se connecter'));
    await tester.pumpAndSettle();

    expect(find.text('connexion karimb'), findsOneWidget);
  });

  testWidgets('sans clé anti-robot, l’inscription part sans jeton', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester);
    await suite(tester, 'Créer mon compte');

    expect(repository.joined, 'ABCDEFGH');
    expect(repository.lastCaptchaToken, isNull);
  });

  testWidgets('avec une clé anti-robot, pas d’envoi tant que le jeton manque', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH', captchaSiteKey: 'cle-publique');
    await fillIdentity(tester);
    await suite(tester, 'Créer mon compte');

    expect(repository.joined, isNull);
    expect(find.byKey(const Key('register-form-error')), findsOneWidget);
    expect(find.textContaining('anti-robot'), findsOneWidget);
  });

  testWidgets('rejoindre un club exige un code d’invitation valide', (
    tester,
  ) async {
    await pumpPage(tester);
    await suite(tester);

    expect(find.textContaining('Saisis le code d’invitation'), findsOneWidget);
    expect(champ('Prénom'), findsNothing, reason: 'pas d’étape suivante');
    expect(repository.joined, isNull);
  });

  testWidgets('rejoindre un club envoie le code et annonce l’attente', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester);

    await suite(tester, 'Créer mon compte');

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
    expect(champ('Nom du club'), findsOneWidget);
    expect(
      find.text('14 jours gratuits, puis 82,50 € par an pour tout le club.'),
      findsOneWidget,
    );
  });

  testWidgets('un code d’invitation l’emporte sur le lien de création', (
    tester,
  ) async {
    await pumpPage(tester, code: 'abcd-efgh', createMode: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('register-invite-code')), findsOneWidget);
    expect(find.textContaining('par an pour tout le club'), findsNothing);
  });

  testWidgets('créer un club demande son nom et annonce le rôle d’admin', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.text('Créer un club'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('register-invite-code')), findsNothing);
    await suite(tester);
    expect(find.text('Écris le nom du club.'), findsOneWidget);

    await tester.enterText(champ('Nom du club'), 'FC Villeneuve');
    await fillIdentity(tester);
    await suite(tester, 'Créer mon club');

    expect(repository.created, 'FC Villeneuve');
    expect(repository.lastEmail, 'karim@example.com');
    expect(repository.createdContract, clubContractVersion);
    expect(find.text('Équipe créée'), findsOneWidget);
    expect(find.textContaining('FC Villeneuve'), findsOneWidget);
    expect(find.textContaining('Tu es l’administrateur'), findsOneWidget);
  });

  testWidgets('l’adresse e-mail est obligatoire et vérifiée sur son étape', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH', size: const Size(320, 2600));
    await suite(tester);
    await tester.enterText(champ('Prénom'), 'Karim');
    await tester.enterText(champ('Nom'), 'Benali');
    await suite(tester);
    expect(find.text('Indique ton adresse e-mail.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.enterText(champ('Adresse e-mail'), 'pas-une-adresse');
    await suite(tester);
    expect(find.text('Cette adresse e-mail n’est pas valide.'), findsOneWidget);
    expect(champ('Mot de passe'), findsNothing, reason: 'même étape');

    await tester.enterText(champ('Adresse e-mail'), 'karim@example.com');
    await suite(tester);
    expect(champ('Mot de passe'), findsOneWidget);
    expect(repository.joined, isNull);
  });

  testWidgets('l’inscription exige l’âge et l’acceptation des conditions', (
    tester,
  ) async {
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester, consent: false);

    final submit = find.widgetWithText(NuitBouton, 'Créer mon compte');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pump();
    expect(find.textContaining('15 ans ou plus'), findsWidgets);
    expect(repository.joined, isNull);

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

    final submit = find.widgetWithText(NuitBouton, 'Créer mon compte');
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
    await fillIdentity(tester);

    final submit = find.widgetWithText(NuitBouton, 'Créer mon club');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(repository.created, 'Equipe Fictive');
    expect(repository.createdContract, clubContractVersion);
    expect(find.textContaining('Equipe Fictive'), findsOneWidget);
  });

  testWidgets('petit téléphone et grand texte : les consignes sont entières', (
    tester,
  ) async {
    await pumpPage(
      tester,
      code: 'ABCDEFGH',
      size: const Size(320, 568),
      theme: AppTheme.light,
      textScale: 1.6,
    );
    await suite(tester);
    await tester.enterText(champ('Prénom'), 'Karim');
    await tester.enterText(champ('Nom'), 'Benali');
    await tester.enterText(champ('Adresse e-mail'), 'karim@example.com');
    await suite(tester);
    for (final consigne in ['12 caractères minimum', 'Une majuscule (A à Z)']) {
      final texte = find.text(consigne);
      await tester.ensureVisible(texte);
      await tester.pumpAndSettle();
      expect(
        tester.renderObject<RenderParagraph>(texte).didExceedMaxLines,
        isFalse,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'une nouvelle invitation conserve les champs mais pas les accords',
      (tester) async {
    await pumpPage(tester, createMode: true);
    await tester.enterText(champ('Nom du club'), 'Club Initial');
    await fillIdentity(tester);
    await pumpPage(tester, code: 'ABCDEFGH');
    await tester.pumpAndSettle();
    await suite(tester);
    expect(ecrit(tester, 'Prénom'), 'Karim');
    await suite(tester);
    await suite(tester);
    await suite(tester, 'Créer mon compte');
    expect(repository.joined, isNull);
    expect(repository.created, isNull);
    await giveConsent(tester);
    await suite(tester, 'Créer mon compte');
    expect(repository.joined, 'ABCDEFGH');
  });

  for (final size in [const Size(320, 568), const Size(844, 390)]) {
    for (final create in [false, true]) {
      final action = create ? 'Créer mon club' : 'Créer mon compte';
      testWidgets('$action sur $size avec vérification simulée',
          (tester) async {
        await pumpPage(
          tester,
          code: create ? null : 'ABCDEFGH',
          createMode: create,
          captchaSiteKey: 'cle-publique',
          size: size,
          theme: AppTheme.light,
        );
        await tester.pumpAndSettle();
        if (create) {
          final name = find.byKey(const Key('register-club-name'));
          await tester.ensureVisible(name);
          await tester.pumpAndSettle();
          await tester.enterText(name, 'Club Mobile');
        }
        expect(bouton('Continuer').hitTestable(), findsOneWidget);
        await fillIdentity(tester);
        final captcha = tester.widget<CaptchaField>(find.byType(CaptchaField));
        captcha.onToken('jeton-fictif');
        expect(bouton(action).hitTestable(), findsOneWidget);
        await suite(tester, action);
        expect(tester.takeException(), isNull);
        expect(repository.lastCaptchaToken, 'jeton-fictif');
        expect(repository.joined, create ? isNull : 'ABCDEFGH');
        expect(repository.created, create ? 'Club Mobile' : isNull);
        expect(
            repository.createdContract, create ? clubContractVersion : isNull);
      });
    }
  }

  testWidgets(
      '13 ou 14 ans : la déclaration parentale reste un choix explicite',
      (tester) async {
    await pumpPage(tester, code: 'ABCDEFGH', size: const Size(390, 844));
    await fillIdentity(tester, consent: false);
    final terms = find.byKey(const Key('register-accept-terms'));
    await tester.ensureVisible(terms);
    await tester.pumpAndSettle();
    await tester.tap(terms);
    await suite(tester, 'Créer mon compte');
    expect(repository.joined, isNull);
    final parent = find.byKey(const Key('register-age-parental-consent'));
    await tester.ensureVisible(parent);
    await tester.pumpAndSettle();
    await tester.tap(parent);
    await suite(tester, 'Créer mon compte');
    expect(repository.lastConsent,
        (legalVersion, AgeConfirmation.parentalConsent));
  });

  testWidgets('le refus du serveur est affiché tel quel', (tester) async {
    repository.failure = StateError('Code d’invitation inconnu.');
    await pumpPage(tester, code: 'ABCDEFGH');
    await fillIdentity(tester);

    await suite(tester, 'Créer mon compte');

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
