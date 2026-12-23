import 'dart:convert';
import 'dart:io';

import 'package:petit_filet/core/storage/profile_photo_urls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ProfilePhotoUrlCache.instance.clear();
  });

  group('storagePath', () {
    test('un chemin relatif est renvoyé tel quel', () {
      expect(
        ProfilePhotoUrlCache.storagePath('season/abc/avatar_1.png'),
        'season/abc/avatar_1.png',
      );
    });

    test('les barres de tête sont retirées', () {
      expect(
        ProfilePhotoUrlCache.storagePath('/profil/avatar_1.png'),
        'profil/avatar_1.png',
      );
    });

    test('une ancienne URL Supabase complète redonne son chemin', () {
      expect(
        ProfilePhotoUrlCache.storagePath(
          'https://exemple.supabase.co/storage/v1/object/public/'
          'profile-photos/season/abc/avatar%201.png',
        ),
        'season/abc/avatar 1.png',
      );
    });

    test('une URL externe n’a pas de chemin de stockage', () {
      expect(
        ProfilePhotoUrlCache.storagePath('https://exemple.test/photo.png'),
        isNull,
      );
    });

    test('une valeur vide n’a pas de chemin de stockage', () {
      expect(ProfilePhotoUrlCache.storagePath('   '), isNull);
      expect(ProfilePhotoUrlCache.storagePath(null), isNull);
    });
  });

  group('cache', () {
    test('une URL externe est affichable sans signature', () async {
      const external = 'https://exemple.test/photo.png';
      expect(ProfilePhotoUrlCache.instance.cached(external), external);
      expect(await ProfilePhotoUrlCache.instance.resolve(external), external);
    });

    test('une valeur vide ne donne aucune URL', () async {
      expect(ProfilePhotoUrlCache.instance.cached(''), isNull);
      expect(await ProfilePhotoUrlCache.instance.resolve(null), isNull);
    });

    test('une URL encore valide survit au redémarrage', () async {
      final expiresAt = DateTime.now().add(const Duration(hours: 6));
      SharedPreferences.setMockInitialValues(<String, Object>{
        profilePhotoSignedUrlsPrefsKey: jsonEncode(<String, dynamic>{
          'season/abc/avatar_1.png': <String, dynamic>{
            'url': 'https://exemple.supabase.co/signed/abc',
            'expires_at': expiresAt.toIso8601String(),
          },
        }),
      });

      await ProfilePhotoUrlCache.instance.warmUp();

      expect(
        ProfilePhotoUrlCache.instance.cached('season/abc/avatar_1.png'),
        'https://exemple.supabase.co/signed/abc',
      );
      expect(
        await ProfilePhotoUrlCache.instance.resolve('season/abc/avatar_1.png'),
        'https://exemple.supabase.co/signed/abc',
      );
    });

    test('une URL expirée n’est pas réutilisée', () async {
      final expiredAt = DateTime.now().subtract(const Duration(minutes: 1));
      SharedPreferences.setMockInitialValues(<String, Object>{
        profilePhotoSignedUrlsPrefsKey: jsonEncode(<String, dynamic>{
          'season/abc/avatar_1.png': <String, dynamic>{
            'url': 'https://exemple.supabase.co/signed/perime',
            'expires_at': expiredAt.toIso8601String(),
          },
        }),
      });

      await ProfilePhotoUrlCache.instance.warmUp();

      expect(
        ProfilePhotoUrlCache.instance.cached('season/abc/avatar_1.png'),
        isNull,
      );
    });

    test('un cache disque illisible ne fait pas échouer la lecture', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        profilePhotoSignedUrlsPrefsKey: 'ceci-nest-pas-du-json',
      });

      await ProfilePhotoUrlCache.instance.warmUp();

      expect(
        ProfilePhotoUrlCache.instance.cached('season/abc/avatar_1.png'),
        isNull,
      );
    });

    test('la déconnexion efface les URLs signées', () async {
      final expiresAt = DateTime.now().add(const Duration(hours: 6));
      SharedPreferences.setMockInitialValues(<String, Object>{
        profilePhotoSignedUrlsPrefsKey: jsonEncode(<String, dynamic>{
          'profil/avatar_1.png': <String, dynamic>{
            'url': 'https://exemple.supabase.co/signed/profil',
            'expires_at': expiresAt.toIso8601String(),
          },
        }),
      });
      await ProfilePhotoUrlCache.instance.warmUp();
      expect(
        ProfilePhotoUrlCache.instance.cached('profil/avatar_1.png'),
        isNotNull,
      );

      await ProfilePhotoUrlCache.instance.clear();

      expect(
        ProfilePhotoUrlCache.instance.cached('profil/avatar_1.png'),
        isNull,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(profilePhotoSignedUrlsPrefsKey), isNull);
    });
  });

  group('signature groupée', () {
    late List<List<String>> demandes;

    setUp(() {
      demandes = <List<String>>[];
    });

    tearDown(() => ProfilePhotoUrlCache.instance.signer = null);

    test('toutes les photos d’un écran partent en une seule demande', () async {
      final cache = ProfilePhotoUrlCache.instance
        ..signer = (paths, expiresIn) async {
          demandes.add(paths);
          expect(expiresIn, profilePhotoSignedUrlTtl.inSeconds);
          return [
            for (final path in paths)
              SignedUrlSuccess(path: path, signedUrl: 'https://p.test/$path'),
          ];
        };

      final urls = await Future.wait([
        cache.resolve('a/1.png'),
        cache.resolve('b/2.png'),
        cache.resolve('/a/1.png'),
      ]);

      expect(demandes, [
        ['a/1.png', 'b/2.png'],
      ]);
      expect(urls, [
        'https://p.test/a/1.png',
        'https://p.test/b/2.png',
        'https://p.test/a/1.png',
      ]);
      // Déjà connue : aucune nouvelle demande.
      expect(await cache.resolve('b/2.png'), 'https://p.test/b/2.png');
      expect(demandes, hasLength(1));
    });

    test('une photo absente n’empêche pas les autres de s’afficher', () async {
      final cache = ProfilePhotoUrlCache.instance
        ..signer = (paths, _) async {
          demandes.add(paths);
          return [
            for (final path in paths)
              if (path == 'a/absente.png')
                SignedUrlFailure(path: path, error: 'introuvable')
              else
                SignedUrlSuccess(path: path, signedUrl: 'https://p.test/$path'),
          ];
        };

      final urls = await Future.wait([
        cache.resolve('a/absente.png'),
        cache.resolve('b/2.png'),
      ]);

      expect(urls, [null, 'https://p.test/b/2.png']);
      expect(cache.isMissing('a/absente.png'), isTrue);
      expect(cache.isMissing('b/2.png'), isFalse);
      // L’absente n’est pas redemandée à chaque écran.
      expect(await cache.resolve('a/absente.png'), isNull);
      expect(demandes, hasLength(1));
    });

    test('une coupure réseau laisse les initiales, puis on réessaie', () async {
      var coupure = true;
      final cache = ProfilePhotoUrlCache.instance
        ..signer = (paths, _) async {
          demandes.add(paths);
          if (coupure) throw Exception('réseau');
          return [
            for (final path in paths)
              SignedUrlSuccess(path: path, signedUrl: 'https://p.test/$path'),
          ];
        };

      expect(await cache.resolve('a/1.png'), isNull);
      expect(cache.isMissing('a/1.png'), isFalse);

      coupure = false;
      expect(await cache.resolve('a/1.png'), 'https://p.test/a/1.png');
      expect(demandes, hasLength(2));
    });

    test('les adresses gardées par l’ancienne version sont oubliées', () async {
      final expiresAt = DateTime.now().add(const Duration(hours: 6));
      SharedPreferences.setMockInitialValues(<String, Object>{
        'profile_photo_signed_urls_v2': jsonEncode(<String, dynamic>{
          'a/1.png': <String, dynamic>{
            'url': 'https://p.test/render/image/sign/a/1.png',
            'expires_at': expiresAt.toIso8601String(),
          },
        }),
      });

      await ProfilePhotoUrlCache.instance.warmUp();

      expect(ProfilePhotoUrlCache.instance.cached('a/1.png'), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('profile_photo_signed_urls_v2'), isNull);
    });
  });

  test('aucune image ne passe par le redimensionnement payant de Supabase', () {
    // L’abonnement comprend 100 images redimensionnées par mois, tous clubs
    // confondus. Au-delà, avec le plafond de dépenses, Supabase peut couper le
    // service : l’appli en utilisait 150 en une journée avec deux clubs.
    final fautifs = [
      for (final file in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart')))
        if (RegExp(r'TransformOptions\(|/render/image/')
            .hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(fautifs, isEmpty);
  });

  group('photo introuvable', () {
    test('un chemin introuvable n’est plus redemandé', () async {
      const path = 'profil/avatar_1.png';
      final cache = ProfilePhotoUrlCache.instance;
      expect(cache.isMissing(path), isFalse);
      cache.markMissing(path);
      expect(cache.isMissing(path), isTrue);
      // Aucun appel au stockage : la réponse est immédiate et vide.
      expect(await cache.resolve(path), isNull);
      expect(cache.cached(path), isNull);
    });

    test('la même photo donnée en URL complète est reconnue', () {
      final cache = ProfilePhotoUrlCache.instance;
      cache.markMissing('profil/avatar_2.png');
      expect(
        cache.isMissing('https://exemple.supabase.co/storage/v1/object/sign/'
            'profile-photos/profil/avatar_2.png?token=x'),
        isTrue,
      );
    });

    test('la déconnexion oublie les photos introuvables', () async {
      final cache = ProfilePhotoUrlCache.instance;
      cache.markMissing('profil/avatar_3.png');
      await cache.clear();
      expect(cache.isMissing('profil/avatar_3.png'), isFalse);
    });
  });
}
