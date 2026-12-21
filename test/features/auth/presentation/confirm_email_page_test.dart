import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/auth/data/account_email_repository.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/confirm_email_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Page du lien « confirme ton adresse » : lien absent, lien refusé, panne
/// réseau puis nouvel essai, et succès (connecté ou non).
void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    required String? token,
    required _FakeEmailRepository emails,
    bool authenticated = false,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => ConfirmEmailPage(token: token),
        ),
        GoRoute(path: '/matches', builder: (_, __) => const Text('calendrier')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountEmailRepositoryProvider.overrideWithValue(emails),
          authControllerProvider.overrideWith(
            (ref) => _FixedAuthController(authenticated),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sans jeton : lien invalide, aucun appel au serveur',
      (tester) async {
    final emails = _FakeEmailRepository();
    await pumpPage(tester, token: null, emails: emails);
    expect(find.text('Lien invalide'), findsOneWidget);
    expect(emails.calls, isEmpty);

    await pumpPage(tester, token: '', emails: emails);
    expect(find.text('Lien invalide'), findsOneWidget);
    expect(emails.calls, isEmpty);
  });

  testWidgets('lien refusé par le serveur : lien invalide', (tester) async {
    final emails = _FakeEmailRepository(result: false);
    await pumpPage(tester, token: 'perime', emails: emails);
    expect(find.text('Lien invalide'), findsOneWidget);
    expect(find.text('Adresse confirmée'), findsNothing);
    expect(emails.calls, ['perime']);
  });

  testWidgets('lien valide, visiteur non connecté : propose de se connecter',
      (tester) async {
    final emails = _FakeEmailRepository(result: true);
    await pumpPage(tester, token: 'bon', emails: emails);
    expect(find.text('Adresse confirmée'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('lien valide, connecté : retour à l’application', (tester) async {
    final emails = _FakeEmailRepository(result: true);
    await pumpPage(tester, token: 'bon', emails: emails, authenticated: true);
    expect(find.text('Adresse confirmée'), findsOneWidget);
    await tester.tap(find.text('Retour à l’application'));
    await tester.pumpAndSettle();
    expect(find.text('calendrier'), findsOneWidget);
  });

  testWidgets('page relancée avec le même lien : une seule demande au serveur',
      (tester) async {
    final emails = _FakeEmailRepository(result: true);
    final container = ProviderContainer(
      overrides: [
        accountEmailRepositoryProvider.overrideWithValue(emails),
        authControllerProvider
            .overrideWith((ref) => _FixedAuthController(true)),
      ],
    );
    for (var i = 0; i < 2; i++) {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: ConfirmEmailPage(key: ValueKey(i), token: 'bon'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Adresse confirmée'), findsOneWidget);
    }
    expect(emails.calls, ['bon']);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    container.dispose();
  });

  testWidgets('panne réseau : message, puis nouvel essai qui réussit',
      (tester) async {
    final emails = _FakeEmailRepository(failFirst: true, result: true);
    await pumpPage(tester, token: 'bon', emails: emails);
    expect(find.text('Confirmation impossible'), findsOneWidget);
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Adresse confirmée'), findsOneWidget);
    expect(emails.calls, ['bon', 'bon']);
  });
}

class _FakeEmailRepository implements AccountEmailRepository {
  _FakeEmailRepository({this.result = false, this.failFirst = false});

  final bool result;
  bool failFirst;
  final calls = <String>[];

  @override
  Future<bool> confirm(String token) async {
    calls.add(token);
    if (failFirst) {
      failFirst = false;
      throw Exception('réseau');
    }
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FixedAuthController extends AuthController {
  _FixedAuthController(bool authenticated) : super(_QuietAuthRepository()) {
    state = AuthState(isLoading: false, isAuthenticated: authenticated);
  }

  @override
  Future<void> refreshProfile() async {}
}

class _QuietAuthRepository implements AuthRepository {
  final _events = StreamController<supabase.AuthState>.broadcast();

  @override
  Stream<supabase.AuthState> get authStateChanges => _events.stream;

  @override
  bool get hasSession => false;

  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
