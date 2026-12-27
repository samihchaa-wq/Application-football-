// Le nouveau design n'affiche nulle part le nom court du club : il ne le
// demande plus (décision du 27/12/2026). La valeur du club reste en base, et le
// serveur en fait une pour un nouveau club.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/features/admin/presentation/club_kits_page.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/presentation/auth_register_page.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/choose_club_page.dart';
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

class _SansClub extends AuthController {
  _SansClub() : super(_Compte()) {
    state = const AuthState(isLoading: false);
  }
  @override
  ({String firstName, String lastName}) get suggestedNames =>
      (firstName: 'Karim', lastName: 'Benali');
}

class _Depot implements ClubRepository {
  final enregistres = <(String, String)>[];
  Club _club = Club(
    id: 'c',
    name: 'Étoile Sportive',
    shortName: 'ESV',
    inviteCode: 'ABCDEFGH',
    inviteCodeExpiresAt: DateTime(2099),
  );

  @override
  Future<Club> fetchMyClub() async => _club;
  @override
  String? logoUrl(Club club) => null;
  @override
  Future<Club> updateIdentity({
    required String name,
    required String shortName,
  }) async {
    enregistres.add((name, shortName));
    return _club = Club(
      id: 'c',
      name: name,
      shortName: shortName,
      inviteCode: 'ABCDEFGH',
      inviteCodeExpiresAt: DateTime(2099),
    );
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  setUp(() => NouveauDesign.regle(actif: true));
  tearDown(() {
    NouveauDesign.regle(actif: false);
    ClubKits.reset();
  });

  testWidgets('identité : le nom change, le nom court du club est gardé',
      (t) async {
    final depot = _Depot();
    telephone(t, 1500);
    await t.pumpWidget(appli(
      const ClubKitsPage(),
      onglet: 0,
      reglages: <Override>[clubRepositoryProvider.overrideWithValue(depot)],
    ));
    await attends(t);
    expect(find.text('Nom du club'), findsOneWidget);
    expect(find.textContaining('Nom court'), findsNothing);

    await t.enterText(
      find.byKey(const Key('club-settings-name')),
      'Étoile Sportive de Valbrume',
    );
    await attends(t);
    await t.tap(find.text('Enregistrer'));
    await attends(t);
    expect(depot.enregistres, [('Étoile Sportive de Valbrume', 'ESV')]);
  });

  testWidgets('inscription : créer un club ne demande que son nom', (t) async {
    telephone(t, 1300);
    await t.pumpWidget(appli(const AuthRegisterPage(startInCreateMode: true)));
    await attends(t);
    expect(find.text('Nom du club'), findsOneWidget);
    expect(find.textContaining('Nom court'), findsNothing);
  });

  testWidgets('choix du club : créer un club ne demande que son nom',
      (t) async {
    telephone(t, 1300);
    await t.pumpWidget(appli(
      const ChooseClubPage(),
      reglages: <Override>[
        authControllerProvider.overrideWith((ref) => _SansClub()),
        clubRepositoryProvider.overrideWithValue(_Depot()),
      ],
    ));
    await attends(t);
    await t.tap(find.text('Créer un club'));
    await attends(t);
    expect(find.text('Nom du club'), findsOneWidget);
    expect(find.textContaining('Nom court'), findsNothing);
  });
}
