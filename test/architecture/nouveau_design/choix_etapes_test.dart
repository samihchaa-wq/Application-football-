// Le nouveau design : les trois étapes du choix du club.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/accept_updated_terms_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/choose_club_page.dart';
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
  _Etat() : super(_Compte()) {
    state = const AuthState(isLoading: false);
  }
  @override
  ({String firstName, String lastName}) get suggestedNames =>
      (firstName: 'Karim', lastName: 'Benali');
}

final _r = <Override>[
  authControllerProvider.overrideWith((ref) => _Etat()),
  offerTermsProvider.overrideWith((ref) async => const OfferTerms()),
];

void main() {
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
