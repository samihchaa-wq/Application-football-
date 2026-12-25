// Les photos d'aujourd'hui : l'identité du club (dans Réglages du club) et ses maillots.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/features/admin/presentation/club_kits_page.dart';
import 'package:petit_filet/features/admin/presentation/club_settings_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';

import 'photo_outils.dart';

class _Club implements ClubRepository {
  @override
  Future<Club> fetchMyClub() async => Club(
      id: 'c',
      name: 'Étoile Sportive de Valbrume-Tilleuls',
      shortName: 'ES Valbrume',
      inviteCode: 'ABCDEFGH',
      inviteCodeExpiresAt: DateTime(2099));
  @override
  Future<ClubModules> fetchModules() async => const ClubModules.allEnabled();
  @override
  Future<List<ClubRule>> fetchRules() async => const [];
  @override
  Future<String?> fetchHomeAddress() async =>
      'Stade des Tilleuls, 4 rue du Lavoir';
  @override
  Future<int> fetchUsualSquadSize() async => 14;
  @override
  Future<ClubContact> fetchContact() async =>
      const ClubContact(contactName: 'Franck Morel', email: 'club@exemple.fr');
  @override
  String? logoUrl(Club club) => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _blanc = Color(0xFFFFFFFF), _noir = Color(0xFF000000);
const _rouge = Color(0xFFD62828), _nuit = Color(0xFF0B2545);

void main() {
  photographie('identite', (t) async {
    final r = <Override>[clubRepositoryProvider.overrideWithValue(_Club())];
    telephone(t, 852);
    await t.pumpWidget(appli(const ClubSettingsPage(openSection: 'identity'),
        onglet: 0, reglages: r));
    await attends(t);
    await photo(t, 'identite');
    ClubKits.setFromJson([
      for (final k in [
        ClubKit(
            slot: JerseyOption.france,
            label: 'Domicile',
            body: _rouge,
            trim: _blanc,
            enabled: true),
        ClubKit(
            slot: JerseyOption.orange,
            label: 'Extérieur',
            body: _noir,
            trim: _rouge,
            enabled: true),
        ClubKit(
            slot: JerseyOption.blue,
            label: 'Troisième',
            body: _nuit,
            trim: _blanc,
            enabled: false),
      ])
        k.toJson()
    ]);
    telephone(t, 1500);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(appli(const ClubKitsPage(), onglet: 0, reglages: r));
    await attends(t);
    await photo(t, 'maillots');
    if (nouveau) {
      await t.tap(find.text('Extérieur'));
      await attends(t);
      await photo(t, 'maillots-noir');
    } else {
      await t.drag(find.byType(ListView).first, const Offset(0, -900));
      await attends(t);
      await photo(t, 'maillots-noir');
    }
    ClubKits.reset();
  });
}
