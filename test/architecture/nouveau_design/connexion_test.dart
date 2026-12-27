// Les photos d'aujourd'hui : Connexion, Inscription, e-mail à confirmer, Mot de passe.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/auth/data/account_email_repository.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/data/mfa_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_register_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_sign_in_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/confirm_email_page.dart';
import 'package:petit_filet/features/auth/presentation/forced_password_change_page.dart';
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

class _Courrier implements AccountEmailRepository {
  _Courrier([this.reponse]);
  final Future<bool> Function()? reponse;
  @override
  Future<void> requestPasswordReset(String email) async {}
  @override
  Future<bool> confirm(String token) => reponse!();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Code implements MfaRepository {
  @override
  bool needsCodeForSensitiveAction() => true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

List<Override> _r([AuthState s = const AuthState(isLoading: false)]) =>
    [authControllerProvider.overrideWith((ref) => _Etat(s))];

void main() {
  photographie('connexion', (t) async {
    telephone(t);
    Future<void> prend(String nom, Widget page, List<Override> r) async {
      await t.pumpWidget(appli(page, reglages: r));
      await attends(t);
      await photo(t, nom);
    }

    await prend('connexion-message', const AuthSignInPage(),
        _r(const AuthState(isLoading: false, notice: accountDeletedNotice)));

    await t.pumpWidget(appli(const AuthSignInPage(), reglages: [
      ..._r(),
      accountEmailRepositoryProvider.overrideWithValue(_Courrier()),
    ]));
    await attends(t);
    await t.tap(find.textContaining('Mot de passe oublié'));
    await attends(t);
    await t.enterText(find.byType(TextField).last, 'karim@example.com');
    await t.tap(find.text('Envoyer le lien'));
    await attends(t);
    await photo(t, 'mot-de-passe-envoye');
    question(t, 225);

    for (final (nom, reponse) in <(String, Future<bool> Function())>[
      ('email-en-cours', () => Completer<bool>().future),
      ('email-confirme', () async => true),
      ('email-invalide', () async => false),
      ('email-panne', () async => throw Exception('réseau')),
    ]) {
      await prend(nom, const ConfirmEmailPage(token: 'x'), [
        // Le lien périmé s'ouvre chez une personne déjà connectée.
        ..._r(AuthState(
          isLoading: false,
          isAuthenticated: nom == 'email-invalide',
        )),
        accountEmailRepositoryProvider.overrideWithValue(_Courrier(reponse)),
      ]);
    }
  });

  photographie('inscription', (t) async {
    telephone(t, 1500);
    for (final cree in [false, true]) {
      final n = cree ? 'inscription-club' : 'inscription';
      await t.pumpWidget(appli(AuthRegisterPage(startInCreateMode: cree)));
      await attends(t);
      await photo(t, n);
    }
  });

  photographie('succes', (t) async {
    telephone(t);
    for (final cree in [false, true]) {
      await t.pumpWidget(appli(Builder(
        builder: (context) => RegistrationSuccessDialog(
          username: 'karim.benali',
          teamName: 'Étoile Sportive de Valbrume-Tilleuls',
          isActive: cree,
          emailConfirmationSent: true,
        ),
      )));
      await attends(t);
      await photo(t, cree ? 'club-cree' : 'compte-cree');
    }
  });

  photographie('nouveau', (t) async {
    telephone(t);
    final r = [
      ..._r(const AuthState(isLoading: false, isAuthenticated: true)),
      mfaRepositoryProvider.overrideWithValue(_Code()),
    ];
    const page = ForcedPasswordChangePage();
    await t.pumpWidget(appli(page, reglages: r));
    await attends(t);
    await photo(t, 'nouveau-mot-de-passe');
    Future<void> enregistre(String a) async {
      await t.enterText(find.byType(TextField).first, a);
      await t.enterText(find.byType(TextField).last, a);
      await t.tap(find.text('Enregistrer mon mot de passe'));
      await attends(t);
    }

    await enregistre('motdepasse2026');
    await photo(t, 'nouveau-erreur');
    await enregistre('MotDePasse2026');
    await photo(t, 'nouveau-code');

    await t.pumpWidget(appli(page, reglages: _r()));
    await attends(t);
    GoRouter.of(t.element(find.byType(ForcedPasswordChangePage)))
        .go('/avant/page?recovery=1');
    await attends(t);
    await photo(t, 'nouveau-lien');
    await enregistre('MotDePasse2026');
    await photo(t, 'nouveau-lien-perime');
  });
}
