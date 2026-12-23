import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/security/password_policy.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/data/mfa_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/forced_password_change_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Écran « Nouveau mot de passe » (mot de passe temporaire) : rien n'est envoyé
/// tant que le mot de passe ne respecte pas la règle et que la confirmation
/// ne correspond pas ; un mot de passe valide est enregistré une seule fois.
void main() {
  late _SpyController controller;

  Future<void> pumpPage(
    WidgetTester tester, {
    String initial = '/',
    MfaRepository? mfa,
  }) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    controller = _SpyController(_FakeAuthRepository());
    final router = GoRouter(
      initialLocation: initial,
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const ForcedPasswordChangePage(),
        ),
        GoRoute(path: '/matches', builder: (_, __) => const SizedBox()),
        GoRoute(path: '/accueil', builder: (_, __) => const Text('sortie')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith((ref) => controller),
          if (mfa != null) mfaRepositoryProvider.overrideWithValue(mfa),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String a, String b) async {
    await tester.enterText(
        find.widgetWithText(TextField, 'Nouveau mot de passe'), a);
    await tester.enterText(
      find.widgetWithText(TextField, 'Confirmer le mot de passe'),
      b,
    );
    await tester.tap(find.text('Enregistrer mon mot de passe'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('lien de réinitialisation : une sortie vers la connexion',
      (tester) async {
    await pumpPage(tester, initial: '/?recovery=1&token_hash=x');
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(find.text('sortie'), findsOneWidget);
  });

  testWidgets('mot de passe temporaire : pas de sortie sans le changer',
      (tester) async {
    await pumpPage(tester);
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('un mot de passe trop court est refusé sans rien envoyer',
      (tester) async {
    await pumpPage(tester);
    await submit(tester, 'Court1', 'Court1');
    expect(
      find.text(PasswordPolicy.validate('Court1')!),
      findsOneWidget,
    );
    expect(controller.updates, isEmpty);
  });

  testWidgets('sans majuscule, minuscule ou chiffre : refusé', (tester) async {
    await pumpPage(tester);
    for (final bad in ['motdepasse1234', 'MOTDEPASSE1234', 'MotDePasseSans']) {
      await submit(tester, bad, bad);
      expect(find.text(PasswordPolicy.validate(bad)!), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
    expect(controller.updates, isEmpty);
  });

  testWidgets('une confirmation différente est refusée', (tester) async {
    await pumpPage(tester);
    await submit(tester, 'BonMotDePasse1', 'BonMotDePasse2');
    expect(
      find.text('Les deux mots de passe ne correspondent pas.'),
      findsOneWidget,
    );
    expect(controller.updates, isEmpty);
  });

  testWidgets('un mot de passe valide est enregistré une seule fois',
      (tester) async {
    await pumpPage(tester);
    await submit(tester, 'BonMotDePasse1', 'BonMotDePasse1');
    await tester.pumpAndSettle();
    expect(controller.updates, ['BonMotDePasse1']);
    expect(find.text('Nouveau mot de passe enregistré.'), findsOneWidget);
  });

  testWidgets(
      'lien « récupération » sans jeton : refusé même si une session est ouverte',
      (tester) async {
    await pumpPage(tester, initial: '/?recovery=1');
    await submit(tester, 'BonMotDePasse1', 'BonMotDePasse1');
    await tester.pumpAndSettle();
    expect(controller.updates, isEmpty);
    expect(
      find.textContaining('incomplet ou n’est plus valide'),
      findsOneWidget,
    );
  });

  testWidgets('compte protégé par un code : il est demandé avant d’enregistrer',
      (tester) async {
    final mfa = _FakeMfa();
    await pumpPage(tester, mfa: mfa);
    await submit(tester, 'BonMotDePasse1', 'BonMotDePasse1');
    expect(find.text('Code de sécurité'), findsOneWidget);
    expect(controller.updates, isEmpty);

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(controller.updates, isEmpty);

    await submit(tester, 'BonMotDePasse1', 'BonMotDePasse1');
    await tester.enterText(
      find.widgetWithText(TextField, 'Code à 6 chiffres'),
      '123456',
    );
    await tester.tap(find.text('Valider'));
    await tester.pumpAndSettle();
    expect(mfa.codes, ['123456']);
    expect(controller.updates, ['BonMotDePasse1']);
  });

  testWidgets('une erreur du serveur est affichée à l’écran', (tester) async {
    await pumpPage(tester);
    controller.fail = true;
    await submit(tester, 'BonMotDePasse1', 'BonMotDePasse1');
    await tester.pumpAndSettle();
    expect(find.text('Échec simulé'), findsOneWidget);
    expect(find.text('Nouveau mot de passe enregistré.'), findsNothing);
  });
}

class _FakeMfa implements MfaRepository {
  final codes = <String>[];

  @override
  bool needsCodeForSensitiveAction() => true;

  @override
  Future<void> verifyCode(String code) async => codes.add(code);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyController extends AuthController {
  _SpyController(super.repository) {
    state = const AuthState(isLoading: false, isAuthenticated: true);
  }

  final updates = <String>[];
  bool fail = false;

  @override
  Future<bool> updatePassword(String password) async {
    updates.add(password);
    if (fail) {
      state = state.copyWith(error: 'Échec simulé');
      return false;
    }
    return true;
  }
}

class _FakeAuthRepository implements AuthRepository {
  final _events = StreamController<supabase.AuthState>.broadcast();

  @override
  Stream<supabase.AuthState> get authStateChanges => _events.stream;

  @override
  bool get hasSession => true;

  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
