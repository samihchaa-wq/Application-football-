// Les photos d'aujourd'hui : Profil.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/photo_crop_preview.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/mon_avatar_page.dart';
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
  _Etat(String? ok, String? attente,
      {bool admin = false, bool gardien = false, String? photo})
      : super(_Compte()) {
    state = AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'm',
        username: 'karim.benali',
        firstName: 'Karim',
        lastName: 'Benali',
        role: admin ? AuthRole.admin : AuthRole.pronostiqueur,
        isGoalkeeper: gardien,
        isActive: true,
        mustChangePassword: false,
        contactEmail: ok,
        pendingContactEmail: attente,
        photoUrl: photo,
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
    Future<void> prend(String nom, String? ok, String? attente, String? tel,
        {bool admin = false, bool gardien = false}) async {
      telephone(t, 1150);
      await t.pumpWidget(appli(ProfilePage(key: ValueKey(nom)),
          onglet: 0,
          reglages: <Override>[
            authControllerProvider.overrideWith(
                (ref) => _Etat(ok, attente, admin: admin, gardien: gardien)),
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

    for (final (ligne, nom, haut) in [
      ('E-mail', 'profil-mail', 0.0),
      ('Changer le mot de passe', 'profil-passe', 463.0),
      ('Supprimer mon compte', 'profil-supprime', 325.0),
    ]) {
      await t.ensureVisible(find.text(ligne));
      await attends(t);
      await t.tap(find.text(ligne));
      await attends(t);
      await photo(t, nom);
      if (haut > 0) feuilleBoutons(t, haut);
      if (nom == 'profil-supprime') {
        // Rien n'est supprimé tant que le mot n'est pas écrit.
        await t.ensureVisible(find.text('Supprimer'));
        await t.tap(find.text('Supprimer'));
        await attends(t);
        expect(find.text('Écris SUPPRIMER en majuscules.'), findsOneWidget);
      }
      await t.ensureVisible(find.text('Annuler'));
      await t.tap(find.text('Annuler'));
      await attends(t);
    }

    await t.pumpWidget(const SizedBox());
    await prend('profil-admin', 'karim@exemple.fr', null, '06 00 00 00 00',
        admin: true);
    expect(find.text('Admin'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await prend('profil-gardien', 'karim@exemple.fr', null, '06 00 00 00 00',
        gardien: true);

    // « Enregistrer » arrive quand on change une information, et repart.
    await t.pumpWidget(const SizedBox());
    await prend('profil-ok', 'karim@exemple.fr', null, '06 00 00 00 00');
    await t.ensureVisible(find.text('E-mail'));
    await attends(t);
    await t.tap(find.text('E-mail'));
    await attends(t);
    await photo(t, 'profil-mail-ok');
    feuilleBoutons(t, 362);
    await t.ensureVisible(find.text('Annuler'));
    await t.tap(find.text('Annuler'));
    await attends(t);
    final surnom = find.descendant(
      of: find.ancestor(
        of: find.text('Surnom (optionnel)'),
        matching: find.byType(NuitChamp),
      ),
      matching: find.byType(EditableText),
    );
    const enregistre = 'Enregistrer les modifications';
    expect(find.text(enregistre), findsNothing);
    await t.ensureVisible(surnom);
    await t.enterText(surnom, 'Kiki');
    FocusManager.instance.primaryFocus?.unfocus();
    await attends(t);
    expect(find.text(enregistre), findsOneWidget);
    await photo(t, 'profil-change');
    await t.enterText(surnom, '');
    FocusManager.instance.primaryFocus?.unfocus();
    await attends(t);
    expect(find.text(enregistre), findsNothing);
  });

  photographie('profil, une photo par maillot', (t) async {
    ClubKits.setFromJson([
      ClubKits.all.first.toJson(),
      {
        ...ClubKits.all.first.toJson(),
        'slot': 'kit_ext',
        'label': 'Extérieur',
      },
    ]);
    addTearDown(ClubKits.reset);
    addTearDown(KitPhotos.reset);
    Future<void> ouvre(String? photo) async {
      telephone(t, 1150);
      await t.pumpWidget(appli(const ProfilePage(), onglet: 0, reglages: [
        authControllerProvider.overrideWith(
          (ref) => _Etat('karim@exemple.fr', null, photo: photo),
        ),
        personalDataRepositoryProvider.overrideWithValue(_Donnees(null)),
        monAvatarProvider.overrideWith((ref) async => Avatar.base),
      ]));
      await attends(t);
      // La page a remis les photos du club à zéro en s'ouvrant.
      KitPhotos.setFromJson({
        'mode': 'per_kit',
        'photos': {
          'm': {'kit_ext': 'm/avatar_other_2.jpg'},
        },
      });
      await attends(t);
    }

    NuitLigne ligne(String slot) =>
        t.widget<NuitLigne>(find.byKey(ValueKey('photo-$slot')));

    // Sans photo : le premier maillot d'abord.
    await ouvre(null);
    expect(find.text('Mets d’abord la photo « Maillot 1 ».'), findsOneWidget);
    expect(ligne('france').onTap, isNotNull);
    expect(ligne('kit_ext').onTap, isNull);
    await photo(t, 'profil-photos-vide');

    await t.pumpWidget(const SizedBox());
    await ouvre('m/avatar_other_1.jpg');
    expect(ligne('kit_ext').onTap, isNotNull);
    expect(ligne('kit_ext').etat, 'Changer');
    await photo(t, 'profil-photos');

    // Les deux autres choix du club : une seule photo.
    for (final mode in ['single', 'drawn_kit']) {
      KitPhotos.setFromJson({'mode': mode});
      await attends(t);
      expect(find.byKey(const ValueKey('photo-kit_ext')), findsNothing);
      expect(find.text('Changer ma photo'), findsOneWidget);
    }
  });

  photographie('avatar', (t) async {
    telephone(t);
    await t.pumpWidget(appli(
      const MonAvatarPage(
        depart: Avatar(peau: 2, coupe: 2, cheveux: 0, barbe: 4),
        gardien: false,
      ),
      onglet: 0,
    ));
    await attends(t);
    await photo(t, 'avatar');
    for (final (onglet, nom) in [
      ('Peau', 'avatar-peau'),
      ('Coupe', 'avatar-coupe'),
      ('Couleur', 'avatar-couleur'),
      ('Barbe', 'avatar-barbe'),
    ]) {
      await t.tap(find.text(onglet));
      await attends(t);
      await photo(t, nom);
    }
  });

  photographie('cadrer', (t) async {
    telephone(t);
    // Un joueur devant un mur : l'image a un fond.
    final image = img.Image(width: 40, height: 40, numChannels: 4);
    img.fill(image, color: img.ColorRgba8(150, 80, 30, 255));
    final fond = Uint8List.fromList(img.encodePng(image));
    for (var y = 0; y < 40; y++) {
      for (var x = 0; x < 40; x++) {
        final (dx, dy) = (x - 20, y - 20);
        if (dx * dx + dy * dy >= 169) image.setPixelRgba(x, y, 0, 0, 0, 0);
      }
    }
    final detoure = Uint8List.fromList(img.encodePng(image));
    Future<void> ouvre(Uint8List bytes) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(appli(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => cropProfilePhoto(context, bytes),
            child: const Text('Photo'),
          ),
        ),
        onglet: 0,
      ));
      await attends(t);
      await t.tap(find.text('Photo'));
      await attends(t);
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await attends(t);
    }

    await ouvre(fond);
    expect(
      find.text('Elle sera affichée avec son fond, dans un rond.'),
      findsOneWidget,
    );
    await photo(t, 'profil-cadre');
    feuilleBoutons(t, 477);

    await ouvre(detoure);
    expect(find.text('Elle sera affichée sans fond.'), findsOneWidget);
    await photo(t, 'profil-cadre-sans-fond');

    // Le club a choisi le maillot dessiné.
    KitPhotos.setFromJson({'mode': 'drawn_kit'});
    addTearDown(KitPhotos.reset);
    await ouvre(detoure);
    await photo(t, 'profil-cadre-joueur');
    // Descendre l'image la déplace : la feuille ne se ferme pas.
    await t.drag(
      find.byKey(const ValueKey('portrait-crop-frame')),
      const Offset(0, 120),
      warnIfMissed: false,
    );
    await attends(t);
    expect(find.text('Cadrer ton image'), findsOneWidget);
    await t.tap(find.text('Annuler'));
    await attends(t);
    expect(find.text('Cadrer ton image'), findsNothing);
  });
}
