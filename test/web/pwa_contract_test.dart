import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  group('contrat PWA', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final index = File('web/index.html').readAsStringSync();
    final shell = File('web/app_shell.js').readAsStringSync();
    final worker = File('web/sw.js').readAsStringSync();
    final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();
    final versionScript = File('web/build_version.js').readAsStringSync();

    test('la version web correspond à la version de l’application', () {
      final appVersion = RegExp(
        r'^version:\s*(\S+)\s*$',
        multiLine: true,
      ).firstMatch(pubspec)?.group(1);
      final webVersion = RegExp(r"AS_GRINTA_WEB_VERSION\s*=\s*'([^']+)'")
          .firstMatch(versionScript)
          ?.group(1);

      expect(appVersion, isNotNull);
      expect(webVersion, appVersion);
    });

    test('page et service worker utilisent la même version de déploiement', () {
      expect(index, contains('<script src="build_version.js"></script>'));
      expect(shell, contains('window.AS_GRINTA_WEB_VERSION'));
      expect(shell, contains("'sw.js?v='"));
      expect(shell, contains("{ updateViaCache: 'none' }"));
      expect(index, isNot(matches(RegExp(r'\?v=\d+'))));
      expect(worker, contains('new URL(self.location.href)'));
      expect(worker, contains("searchParams.get('v')"));
      expect(worker, isNot(contains("importScripts('build_version.js')")));
    });

    test('le bootstrap applicatif est externe et compatible avec la CSP', () {
      expect(index, contains('<script src="app_shell.js" defer></script>'));
      expect(index, contains('Content-Security-Policy'));
      expect(index, contains("object-src 'none'"));
      // `blob:` est indispensable dans connect-src : image_picker_for_web rend
      // un XFile adossé à une URL blob:, et readAsBytes() la lit par une
      // requête réseau. Sans cette autorisation, tout envoi de photo est
      // silencieusement bloqué par le navigateur.
      expect(
        index,
        contains("connect-src 'self' blob: https://a-remplacer.supabase.co"),
      );
      expect(index, isNot(contains('<script>')));
    });

    test('le nom lu par un lecteur d’écran ne déborde pas sur le bouton voisin',
        () {
      expect(index, contains('flt-semantics:not(:has(flt-semantics))'));
      expect(index, contains('overflow: clip !important;'));
    });

    test('un seul service worker est enregistré', () {
      expect(bootstrap, contains('_flutter.loader.load();'));
      expect(bootstrap, isNot(contains('serviceWorkerSettings')));
      expect(shell, contains("'sw.js?v='"));
    });

    test('le socle minimal et la navigation sont prévus hors ligne', () {
      expect(worker, contains('const APP_SHELL'));
      expect(worker, contains("'index.html'"));
      expect(worker, contains("'app_shell.js'"));
      expect(worker, contains("'flutter_bootstrap.js'"));
      expect(worker, contains("request.mode === 'navigate'"));
    });

    test('les fichiers de démarrage versionnés sont gardés pour le hors ligne',
        () {
      // Adresses exactes demandées par la page (`?v=` compris) : sans elles,
      // l'appli rouverte sans réseau restait bloquée sur le logo.
      expect(worker, contains('build_version.js?v=\${WEB_VERSION}'));
      expect(worker, contains('app_shell.js?v=\${WEB_VERSION}'));
      expect(
        worker,
        contains('flutter_bootstrap.js?v=\${encodeURIComponent(WEB_VERSION)}'),
      );
      expect(worker, contains('...VERSIONED_BOOT_FILES'));
      expect(worker, contains("'history_swipe.js'"));
      // Le reste du démarrage (moteur, polices…) est gardé après le premier
      // affichage, seulement pour la version de la page.
      expect(shell, contains("type: 'ASG_KEEP_BOOT_FILES'"));
      expect(worker, contains('event.data.version === WEB_VERSION'));
      // Cache par version : un nouveau déploiement remplace l'ancien.
      expect(worker, contains('const CACHE_NAME = `as-grinta-\${'));
      expect(worker, contains('name !== CACHE_NAME'));
    });

    test('le démarrage repart seul au retour du réseau', () {
      expect(shell, contains("window.addEventListener('online'"));
      expect(shell, contains('if (flutterFirstFrameSeen'));
      expect(shell, contains('Pas de connexion internet.'));
    });

    test('le logo complet garde sa transparence sur le web et dans Flutter',
        () {
      final webBytes = File('web/petit_filet_logo.webp').readAsBytesSync();
      final flutterBytes =
          File('assets/images/petit_filet_logo.webp').readAsBytesSync();
      expect(flutterBytes, orderedEquals(webBytes));
      final logo = img.decodeWebP(webBytes)!;
      expect(logo.numChannels, 4);
      expect(logo.getPixel(0, 0).a, 0);
      expect(logo.getPixel(logo.width - 1, 0).a, 0);
      expect(logo.getPixel(0, logo.height - 1).a, 0);
      expect(logo.getPixel(logo.width - 1, logo.height - 1).a, 0);
      // Les mailles sont des ouvertures ; les parties blanches du ballon et
      // les contours argentés restent opaques.
      expect(logo.getPixel(468, 187).a, 0);
      expect(logo.getPixel(462, 276).a, 0);
      expect(logo.getPixel(290, 200).a, greaterThan(240));
      var transparent = 0;
      var visible = 0;
      for (final pixel in logo) {
        if (pixel.a == 0) transparent++;
        if (pixel.a > 240) visible++;
      }
      // Ni rectangle opaque ni fichier vide : le détourage fait partie du logo.
      expect(transparent, greaterThan(logo.width * logo.height * .3));
      expect(visible, greaterThan(logo.width * logo.height * .15));
    });

    test(
      'le badge des notifications est une silhouette sur fond transparent',
      () {
        // Android n'utilise que la transparence du badge : le logo sur fond
        // plein s'affichait comme un carré blanc ou noir.
        expect(worker, contains("badge: 'icons/notification-badge-96.png'"));
        expect(worker, contains("'icons/notification-badge-96.png',"));

        final badge = img.decodePng(
          File('web/icons/notification-badge-96.png').readAsBytesSync(),
        )!;
        expect(badge.numChannels, 4);
        expect(badge.getPixel(0, 0).a, 0);
        // Le ballon du logo a des coutures transparentes : on vérifie qu'une
        // vraie silhouette opaque existe, pas un pixel précis.
        var opaque = 0;
        for (final pixel in badge) {
          if (pixel.a == 255) opaque++;
        }
        expect(opaque, greaterThan(badge.width * badge.height * 0.15));
      },
    );

    test('le bundle Flutter principal reste frais après un déploiement', () {
      expect(worker, contains("path.endsWith('/main.dart.js')"));
      expect(worker, contains('return networkFirst(request, cache)'));
    });

    test('le programme principal versionné reste sur le téléphone', () {
      // Son adresse porte la version (tool/stamp_web_release.py) : il est
      // servi depuis le téléphone sans risque de mélanger deux versions.
      expect(worker, contains('const VERSIONED_MAIN_JS'));
      expect(
          worker, contains("const fixedAddress = url.searchParams.has('v')"));
      expect(worker, contains('const kept = await caches.match(request);'));
      final versioned = worker.indexOf("url.searchParams.has('v')");
      expect(versioned, lessThan(worker.indexOf('const mustStayFresh')));
    });

    test('une nouvelle version précharge son programme à l’installation', () {
      expect(
        worker,
        contains('await cache.add(VERSIONED_MAIN_JS).catch(() => {});'),
      );
    });

    test(
      'une nouvelle version repérée appli ouverte précharge son programme',
      () {
        final schedule = shell.indexOf('function scheduleDeploymentVersion(');
        expect(schedule, isNonNegative);
        expect(
          shell.indexOf('prefetchDeploymentProgram(freshVersion);', schedule),
          greaterThan(schedule),
        );
        // Même adresse que celle écrite dans flutter_bootstrap.js.
        expect(
          shell,
          contains("'main.dart.js?v=' + encodeURIComponent(freshVersion)"),
        );
      },
    );

    test('les morceaux de programme chargés à la demande restent frais', () {
      expect(worker, contains("path.endsWith('.part.js')"));
    });

    test(
        'une police sans empreinte dans son adresse vient toujours du réseau : '
        'sinon une nouvelle icône manque après une mise à jour', () {
      // Avec son empreinte (`?v=`), elle est gardée au téléphone : une icône
      // en plus change l'adresse (reouverture_test.dart).
      final fresh = worker.indexOf('const mustStayFresh');
      final fallback = worker.indexOf('return staleWhileRevalidate');
      for (final rule in [
        "path.includes('/assets/fonts/')",
        "path.endsWith('/FontManifest.json')",
        "path.endsWith('/AssetManifest.bin')",
      ]) {
        final at = worker.indexOf(rule, fresh);
        expect(at, isNonNegative, reason: rule);
        expect(at, lessThan(fallback), reason: rule);
      }
    });

    test('la première installation ne recharge pas la page', () {
      final flag = shell.indexOf(
        'var hadController = !!navigator.serviceWorker.controller;',
      );
      final listener = shell.indexOf("addEventListener('controllerchange'");
      final reload = shell.indexOf('window.location.reload();', listener);
      expect(flag, isNonNegative);
      expect(listener, greaterThan(flag));
      final guard = shell.indexOf('if (!hadController) {', listener);
      expect(guard, greaterThan(listener));
      expect(reload, greaterThan(guard));
    });

    test(
      'les vidéos et les sons ne passent pas par le cache du service worker',
      () {
        // Téléchargés par morceaux (réponses 206), ils échouaient dans le
        // cache : la vidéo de la composition ne jouait sur aucun téléphone.
        final media = worker.indexOf("request.headers.has('range')");
        expect(media, isNonNegative);
        expect(worker, contains("request.destination === 'video'"));
        expect(worker, contains("request.destination === 'audio'"));
        expect(media, lessThan(worker.indexOf('event.respondWith(')));
      },
    );

    test(
        'les autres ressources statiques ne bloquent plus systématiquement sur le réseau',
        () {
      expect(worker, contains('staleWhileRevalidate'));
      expect(worker, contains('if (cached)'));
      expect(worker, contains('event.waitUntil(refresh)'));
      expect(worker, contains('mustStayFresh'));
    });

    test('la mise à jour est automatique sans bandeau bloquant', () {
      expect(shell, contains("aria-live', 'polite'"));
      expect(shell, contains("role', 'status'"));
      expect(shell, contains('Mise à jour de l’application…'));
      expect(
        shell,
        contains('Mise à jour prête — automatique à la prochaine ouverture'),
      );
      expect(shell, isNot(contains('Nouvelle version disponible')));
      expect(shell, isNot(contains("role', 'button'")));
      expect(shell, isNot(contains('as-grinta-update-bar')));
      expect(
        shell,
        contains("this._worker.postMessage({ type: 'SKIP_WAITING' })"),
      );
      expect(shell, contains('function applyPendingDeploymentWhenSafe()'));
      expect(shell, contains("window.addEventListener('pagehide'"));
      expect(shell, contains('flutterFirstFrameSeen = true'));

      final considerStart = shell.indexOf('function considerWorker(worker)');
      final refreshStart = shell.indexOf('function refreshRegistration()');
      expect(considerStart, greaterThanOrEqualTo(0));
      expect(refreshStart, greaterThan(considerStart));

      final considerWorker = shell.substring(considerStart, refreshStart);
      expect(considerWorker, contains('window.asGrintaUpdate.prepare(worker)'));
    });
  });
}
