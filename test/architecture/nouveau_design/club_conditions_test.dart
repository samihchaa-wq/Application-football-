// Les photos d'aujourd'hui : Choix du club, Nouvelles conditions, Textes légaux.
// Avant de les prendre, remplacer dans la copie les coordonnées de l'éditeur : elles n'ont rien à faire sur une image.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/accept_updated_terms_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/legal_document_page.dart';
import 'package:petit_filet/features/legal/data/offer_terms_provider.dart';
import 'package:petit_filet/features/legal/domain/offer_terms.dart';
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
  @override
  ({String firstName, String lastName}) get suggestedNames =>
      (firstName: 'Karim', lastName: 'Benali');
}

List<Override> _r([AuthState s = const AuthState(isLoading: false)]) => [
      authControllerProvider.overrideWith((ref) => _Etat(s)),
      offerTermsProvider.overrideWith((ref) async => const OfferTerms()),
    ];

AuthState _membre(String? version) => AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'm',
        firstName: 'Karim',
        lastName: 'Benali',
        role: AuthRole.pronostiqueur,
        isGoalkeeper: false,
        isActive: true,
        mustChangePassword: false,
        termsVersion: version,
        ageConfirmation: version == null ? null : '15_or_more',
      ),
    );

void main() {
  photographie('conditions', (t) async {
    for (final (nom, v) in [
      ('conditions', '2000-01-01'),
      ('premiere-fois', null)
    ]) {
      telephone(t);
      await t.pumpWidget(
          appli(const AcceptUpdatedTermsPage(), reglages: _r(_membre(v))));
      await attends(t);
      await photo(t, nom);
    }
    await t.ensureVisible(find.text('Supprimer mon compte'));
    await attends(t);
    await t.tap(find.text('Supprimer mon compte'));
    await attends(t);
    await photo(t, 'supprimer');
    question(t, 348);
  });

  photographie('textes', (t) async {
    telephone(t, 1700);
    for (final s in [
      'cgu',
      'confidentialite',
      'cgv',
      'donnees-club',
      'mentions',
      'rien',
    ]) {
      if (s == 'rien') telephone(t);
      await t.pumpWidget(appli(LegalDocumentPage(slug: s), reglages: _r()));
      await attends(t);
      await photo(t, 'texte-$s');
    }
  });
}
