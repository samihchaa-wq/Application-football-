// Le nouveau design : les quatre étapes de l'inscription, et ce qui manque.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_loading_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_register_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_sign_in_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/registration_success_dialog.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'photo_outils.dart';

class _Compte implements AuthRepository {
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  bool get hasSession => false;
  @override
  bool get currentUserHasNoClub => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Etat extends AuthController {
  _Etat(AuthState s) : super(_Compte()) {
    state = s;
  }
}

List<Override> _r([AuthState s = const AuthState(isLoading: false)]) =>
    [authControllerProvider.overrideWith((ref) => _Etat(s))];

void main() {
  photographie('connexion', (t) async {
    telephone(t);
    await t.pumpWidget(appli(const AuthSignInPage(), reglages: _r()));
    await attends(t);
    await photo(t, 'e-connexion');
    await t.tap(find.text('Se connecter'));
    await attends(t);
    await photo(t, 'e-connexion-vide');
    await t.tap(find.textContaining('Mot de passe oublié'));
    await attends(t);
    await photo(t, 'e-oublie');
    await t.pumpWidget(appli(const AuthLoadingPage(), reglages: _r()));
    await t.pump(const Duration(milliseconds: 300));
    await photo(t, 'e-prepare');
  });
  photographie('etapes', (t) async {
    for (final cree in [false, true]) {
      telephone(t);
      final n = cree ? 'club' : 'joueur';
      await t.pumpWidget(appli(AuthRegisterPage(
          key: ValueKey(cree),
          initialInviteCode: cree ? null : 'ABCDEFGH',
          startInCreateMode: cree)));
      await attends(t);
      if (cree) {
        await t.tap(find.text('Continuer'));
        await attends(t);
        await photo(t, 'e-$n-1');
        await t.enterText(
            find.byKey(const Key('register-club-name')), 'Étoile Sportive');
      }
      Future<void> suite() async {
        await t.tap(find.text('Continuer'));
        await attends(t);
      }

      await suite();
      if (!cree) {
        await suite();
        await photo(t, 'e-$n-2');
      }
      final c = find.byType(TextFormField);
      await t.enterText(c.at(0), 'Karim');
      await t.enterText(c.at(1), 'Benali');
      await t.enterText(c.at(2), 'karim@example.com');
      await suite();
      if (!cree) {
        await t.enterText(find.byType(TextFormField).first, 'motdepasse2026');
        await suite();
        await photo(t, 'e-$n-3');
      }
      await t.enterText(find.byType(TextFormField).first, 'MotDePasse2026');
      await t.enterText(find.byType(TextFormField).last, 'MotDePasse2026');
      await suite();
      telephone(t, 1300);
      await attends(t);
      await t.tap(find.text(cree ? 'Créer mon club' : 'Créer mon compte').last);
      await attends(t);
      await photo(t, 'e-$n-4');
    }
  });
  photographie('cree', (t) async {
    telephone(t);
    await t.pumpWidget(appli(const RegistrationSuccessDialog(
        username: 'karim.benali',
        teamName: 'Étoile Sportive de Valbrume-Tilleuls',
        isActive: false,
        emailConfirmationSent: true)));
    await attends(t);
    await photo(t, 'e-compte-cree');
  });
}
