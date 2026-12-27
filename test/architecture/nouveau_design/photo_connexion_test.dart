// Modèle : les photos de l'écran Connexion. Les fausses données viennent de test/features/auth/presentation/auth_sign_in_error_banner_test.dart.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_sign_in_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'photo_outils.dart';

/// Un faux compte : personne n'est connecté. Tout ce qui n'est pas prévu ici s'arrête avec un message clair.
class _Compte implements AuthRepository {
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  bool get hasSession => false;
  @override
  bool get currentUserHasNoClub => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Connexion extends AuthController {
  _Connexion([String erreur = '']) : super(_Compte()) {
    state = AuthState(isLoading: false, error: erreur);
  }
}

Widget _page([String erreur = '']) => appli(
      const AuthSignInPage(),
      reglages: [
        authControllerProvider.overrideWith((ref) => _Connexion(erreur))
      ],
    );

void main() {
  photographie('connexion', (t) async {
    telephone(t);
    await t.pumpWidget(_page());
    await attends(t);
    await photo(t, 'connexion');

    await t.pumpWidget(_page(
      'Connexion impossible. Vérifie ton identifiant et ton mot de passe.',
    ));
    await attends(t);
    await t.enterText(find.byType(TextField).first, 'karim.benali');
    FocusManager.instance.primaryFocus?.unfocus();
    await attends(t);
    await photo(t, 'connexion-erreur');

    await t.pumpWidget(_page());
    await attends(t);
    await t.tap(find.textContaining('Mot de passe oublié'));
    await attends(t);
    await photo(t, 'mot-de-passe-oublie');
    question(t, 325);
  });
}
