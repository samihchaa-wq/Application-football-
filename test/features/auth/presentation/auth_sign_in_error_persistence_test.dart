import 'dart:async';

import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_sign_in_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Une erreur de connexion reste affichée dans un bandeau d'erreur de l'écran
/// de connexion, et non dans un message éphémère qui disparaît avant d'avoir
/// été lu.
void main() {
  Future<void> pumpSignIn(WidgetTester tester, {String? error}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            (ref) => _StaticAuthController(error),
          ),
        ],
        child: const MaterialApp(home: AuthSignInPage()),
      ),
    );
    await tester.pump();
  }

  testWidgets('l’erreur reste affichée sous les champs', (tester) async {
    const error = 'Connexion au serveur impossible. Vérifie ton réseau.';
    await pumpSignIn(tester, error: error);

    expect(find.text(error), findsOneWidget);
    expect(find.text(error), findsOneWidget);

    // Bien après la durée d'un message éphémère, l'erreur est toujours là.
    await tester.pump(const Duration(seconds: 30));
    expect(find.text(error), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('sans erreur, aucun message', (tester) async {
    await pumpSignIn(tester);

    expect(find.textContaining('impossible'), findsNothing);
  });
}

class _StaticAuthController extends AuthController {
  _StaticAuthController(String? error) : super(_FakeAuthRepository()) {
    state = AuthState(isLoading: false, error: error);
  }
}

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  final _events = StreamController<supabase.AuthState>.broadcast();

  @override
  Stream<supabase.AuthState> get authStateChanges => _events.stream;

  @override
  bool get hasSession => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
