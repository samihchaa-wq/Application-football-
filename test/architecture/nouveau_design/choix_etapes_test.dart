// Le nouveau design : les trois étapes du choix du club.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/accept_updated_terms_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/choose_club_page.dart';
import 'package:petit_filet/features/auth/presentation/legal_document_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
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
  _Etat() : super(_Compte()) {
    state = const AuthState(isLoading: false);
  }
  @override
  ({String firstName, String lastName}) get suggestedNames =>
      (firstName: 'Karim', lastName: 'Benali');
}

/// Le club refuse le code.
class _Clubs implements ClubRepository {
  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #claimClub
      ? Future<Never>.error(StateError('Code d’invitation inconnu.'))
      : super.noSuchMethod(i);
}

final _r = <Override>[
  authControllerProvider.overrideWith((ref) => _Etat()),
  offerTermsProvider.overrideWith((ref) async => const OfferTerms()),
];

void main() {
  photographie('parcours', (t) async {
    telephone(t, 1300);
    Future<void> ouvre({String? code}) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appli(
        ChooseClubPage(initialInviteCode: code),
        reglages: [..._r, clubRepositoryProvider.overrideWithValue(_Clubs())],
      ));
      await attends(t);
    }

    Future<void> suite(String nom) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await t.tap(find.text('Continuer'));
      await attends(t);
      await photo(t, nom);
    }

    await ouvre();
    await photo(t, 'choix');
    await t.tap(find.text('Créer un club'));
    await attends(t);
    await photo(t, 'choix-creer');
    await t.enterText(find.byKey(const Key('choose-club-name')),
        'Étoile Sportive de Valbrume-Tilleuls');
    await suite('choix-creer-toi');
    await suite('choix-fin-club');

    await ouvre(code: 'ABCDEFGH');
    // Le lien du club a rempli le code : plus besoin de dire où le trouver.
    expect(find.textContaining('te le donne'), findsNothing);
    await photo(t, 'choix-lien');
    await suite('choix-toi');
    await suite('choix-fin');
    await t.tap(find.byKey(const Key('register-age-15-or-more')));
    await t.tap(find.byKey(const Key('register-accept-terms')));
    await attends(t);
    await photo(t, 'choix-refuse');
    await t.tap(find.text('Rejoindre le club'));
    await attends(t);
    // Code refusé : on revient là où il se corrige, le reste est gardé.
    expect(find.text('Étape 1 sur 3'), findsOneWidget);
    expect(find.text('Code d’invitation inconnu.'), findsOneWidget);
    await photo(t, 'choix-refuse-dit');
  });
  photographie('choix', (t) async {
    telephone(t);
    await t.pumpWidget(appli(const ChooseClubPage(), reglages: _r));
    await attends(t);
    await t.tap(find.text('Continuer'));
    await attends(t);
    await photo(t, 'c-1');
    await t.enterText(find.byType(TextFormField), 'ABCDEFGH');
    await t.tap(find.text('Continuer'));
    await attends(t);
    await photo(t, 'c-2');
    await t.tap(find.text('Continuer'));
    await attends(t);
    await t.tap(find.text('Rejoindre le club'));
    await attends(t);
    await photo(t, 'c-3');
  });
  photographie('conditions', (t) async {
    telephone(t);
    await t.pumpWidget(appli(const AcceptUpdatedTermsPage(), reglages: _r));
    await attends(t);
    await t.tap(find.text('Accepter et continuer'));
    await attends(t);
    await photo(t, 'c-conditions');
    await t.ensureVisible(find.text('Supprimer mon compte'));
    await attends(t);
    await photo(t, 'c-conditions-bas');
  });
  photographie('textes', (t) async {
    telephone(t);
    for (final s in ['confidentialite', 'donnees-club', 'rien']) {
      await t.pumpWidget(appli(LegalDocumentPage(slug: s), reglages: _r));
      await attends(t);
      await photo(t, 'c-$s');
      if (s == 'donnees-club') {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -9000));
        await attends(t);
        await photo(t, 'c-$s-bas');
      }
    }
  });
}
