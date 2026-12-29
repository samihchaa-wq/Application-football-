// Les photos d'aujourd'hui : l'identité du club (dans Réglages du club) et ses maillots.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/features/admin/presentation/club_kits_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/players/data/kit_photos_repository.dart';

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

class _Photos implements KitPhotosRepository {
  String mode = 'single';
  bool panne = false;
  @override
  Future<Object?> fetch() async => {'mode': mode, 'photos': const {}};
  @override
  Future<void> setMode(ClubPhotoMode choix) async {
    if (panne) throw StateError('panne');
    mode = choix.id;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _blanc = Color(0xFFFFFFFF), _noir = Color(0xFF000000);
const _rouge = Color(0xFFD62828), _nuit = Color(0xFF0B2545);

const _maillots = [
  ClubKit(
    slot: JerseyOption.france,
    label: 'Domicile',
    body: _rouge,
    trim: _blanc,
    goalkeeperBody: Color(0xFF168A52),
    goalkeeperTrim: _blanc,
    enabled: true,
  ),
  ClubKit(
    slot: JerseyOption.orange,
    label: 'Extérieur',
    body: _noir,
    trim: _rouge,
    pattern: KitPattern.stripes,
    goalkeeperBody: Color(0xFFFBE80C),
    goalkeeperTrim: _noir,
    enabled: true,
  ),
  ClubKit(
    slot: JerseyOption.blue,
    label: 'Troisième',
    body: _nuit,
    trim: _blanc,
    pattern: KitPattern.sash,
    goalkeeperBody: Color(0xFF7B2CBF),
    goalkeeperTrim: _blanc,
    enabled: false,
  ),
];

void main() {
  final r = <Override>[clubRepositoryProvider.overrideWithValue(_Club())];

  Future<void> ouvre(
      WidgetTester t, List<ClubKit> maillots, double haut) async {
    ClubKits.setFromJson([for (final k in maillots) k.toJson()]);
    addTearDown(ClubKits.reset);
    telephone(t, haut);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(appli(const ClubKitsPage(), onglet: 0, reglages: r));
    await attends(t);
  }

  photographie('identite', (t) async {
    telephone(t, 852);

    await ouvre(t, _maillots, 1500);
    await photo(t, 'identite');
    await t.tap(find.text('Extérieur'));
    await attends(t);
    await photo(t, 'maillots-noir');
  });

  photographie('photos des joueurs', (t) async {
    final photos = _Photos();
    r.add(kitPhotosRepositoryProvider.overrideWithValue(photos));
    addTearDown(r.removeLast);
    addTearDown(KitPhotos.reset);
    await ouvre(t, _maillots, 1700);
    expect(KitPhotos.mode, ClubPhotoMode.single);
    for (final choix in [ClubPhotoMode.perKit, ClubPhotoMode.drawnKit]) {
      final ligne = find.byKey(ValueKey('photo-mode-${choix.id}'));
      await t.ensureVisible(ligne);
      await t.tap(ligne);
      await attends(t);
      expect(photos.mode, choix.id);
      expect(KitPhotos.mode, choix);
    }
    // Refusé par le serveur : l'ancien choix reste.
    photos.panne = true;
    await t.tap(find.byKey(const ValueKey('photo-mode-single')));
    await attends(t);
    expect(KitPhotos.mode, ClubPhotoMode.drawnKit);
    expect(find.text('Le réglage n’a pas pu être enregistré.'), findsOneWidget);
  });

  photographie('identite, le reste', (t) async {
    await ouvre(t, _maillots.sublist(0, 1), 1500);
    await photo(t, 'identite-un-seul');
    await t.tap(find.text('Domicile'));
    await attends(t);
    // Le dernier maillot proposé ne se supprime pas.
    await t.ensureVisible(find.text('Supprimer ce maillot'));
    await t.tap(find.text('Supprimer ce maillot'));
    await attends(t);
    expect(find.text('Garde au moins un maillot proposé.'), findsOneWidget);

    await ouvre(
      t,
      [
        ..._maillots.sublist(0, 2),
        _maillots.last.copyWith(archived: true),
      ],
      1500,
    );
    await photo(t, 'identite-supprimes');
    await t.tap(find.text('Maillots supprimés'));
    await attends(t);
    await photo(t, 'identite-restaurer');
    expect(find.text('Restaurer'), findsOneWidget);
    await t.tap(find.text('Domicile'));
    await attends(t);
    await photo(t, 'maillots');
    await t.ensureVisible(find.text('Supprimer ce maillot'));
    await t.tap(find.text('Supprimer ce maillot'));
    await attends(t);
    await photo(t, 'maillots-supprime');
    question(t, 190);
    await t.tap(find.text('Annuler'));
    await attends(t);
    await t.ensureVisible(find.text('Gardien'));
    await t.tap(find.text('Gardien'));
    await attends(t);
    await photo(t, 'maillots-gardien');
  });
}
