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
import 'package:petit_filet/features/club/data/club_repository.dart';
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

/// Le club refuse le code.
class _Clubs implements ClubRepository {
  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #joinClub
      ? Future<ClubRegistration>.error(
          StateError('Code d’invitation invalide. Demande-le à ton club.'),
        )
      : super.noSuchMethod(i);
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
  photographie('parcours', (t) async {
    for (final cree in [false, true]) {
      telephone(t, 1300);
      await t.pumpWidget(appli(
        AuthRegisterPage(
          key: ValueKey(cree),
          initialInviteCode: cree ? null : 'ABCDEFGH',
          startInCreateMode: cree,
        ),
        reglages: [
          ..._r(),
          clubRepositoryProvider.overrideWithValue(_Clubs()),
        ],
      ));
      await attends(t);
      Future<void> suite(String nom) async {
        await t.tap(find.text('Continuer'));
        await attends(t);
        if (!cree) await photo(t, nom);
      }

      if (cree) {
        await t.enterText(find.byKey(const Key('register-club-name')),
            'Étoile Sportive de Valbrume-Tilleuls');
      } else {
        // Le lien du club a rempli le code : plus besoin de dire où le trouver.
        expect(find.textContaining('te le donne'), findsNothing);
        await photo(t, 'inscription-lien');
      }
      await suite('inscription-toi');
      final c = find.byType(TextFormField);
      await t.enterText(c.at(0), 'Karim');
      await t.enterText(c.at(1), 'Benali');
      await t.enterText(c.at(2), 'karim@example.com');
      FocusManager.instance.primaryFocus?.unfocus();
      await suite('inscription-secret');
      await t.enterText(c.at(0), 'MotDePasse2026');
      await t.enterText(c.at(1), 'MotDePasse2026');
      FocusManager.instance.primaryFocus?.unfocus();
      await suite('inscription-fin');
      if (cree) {
        await photo(t, 'inscription-fin-club');
        continue;
      }
      await t.tap(find.byKey(const Key('register-age-15-or-more')));
      await t.tap(find.byKey(const Key('register-accept-terms')));
      await t.tap(find.text('Créer mon compte').last);
      await attends(t);
      // Code refusé : on revient là où il se corrige, le reste est gardé.
      expect(find.text('Étape 1 sur 4'), findsOneWidget);
      expect(find.textContaining('Code d’invitation invalide'), findsOneWidget);
      await photo(t, 'code-refuse');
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
