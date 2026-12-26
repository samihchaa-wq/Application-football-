// Les photos d'aujourd'hui : Profil.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:petit_filet/features/profile/presentation/profile_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'photo_outils.dart';

class _Compte implements AuthRepository {
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  bool get hasSession => true;
  @override
  bool get currentUserHasNoClub => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Etat extends AuthController {
  _Etat(String? ok, String? attente) : super(_Compte()) {
    state = AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'm',
        username: 'karim.benali',
        firstName: 'Karim',
        lastName: 'Benali',
        role: AuthRole.pronostiqueur,
        isGoalkeeper: false,
        isActive: true,
        mustChangePassword: false,
        contactEmail: ok,
        pendingContactEmail: attente,
      ),
    );
  }
}

class _Donnees implements PersonalDataRepository {
  _Donnees(this.tel);
  final String? tel;
  @override
  Future<PrivateDetails> fetchPrivateDetails() async =>
      PrivateDetails(phone: tel);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  photographie('profil', (t) async {
    Future<void> prend(
        String nom, String? ok, String? attente, String? tel) async {
      telephone(t, nouveau ? 1150 : 900);
      await t.pumpWidget(appli(ProfilePage(key: ValueKey(nom)),
          onglet: 0,
          reglages: <Override>[
            authControllerProvider.overrideWith((ref) => _Etat(ok, attente)),
            personalDataRepositoryProvider.overrideWithValue(_Donnees(tel)),
            monAvatarProvider.overrideWith((ref) async => Avatar.base),
          ]));
      await attends(t);
      await photo(t, nom);
    }

    await prend('profil', 'karim@exemple.fr', null, '06 00 00 00 00');
    await t.pumpWidget(const SizedBox());
    await prend('profil-email', null, 'karim@exemple.fr', '06 00 00 00 00');
    await t.pumpWidget(const SizedBox());
    await prend('profil-neuf', null, null, null);
    if (!nouveau) return;
    for (final (ligne, nom) in [
      ('E-mail', 'profil-mail'),
      ('Changer le mot de passe', 'profil-passe'),
      ('Supprimer mon compte', 'profil-supprime'),
    ]) {
      await t.ensureVisible(find.text(ligne));
      await attends(t);
      await t.tap(find.text(ligne));
      await attends(t);
      await photo(t, nom);
      await t.tap(find.text('Annuler'));
      await attends(t);
    }
  });
}
