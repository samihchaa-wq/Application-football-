import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Les dessins en 3D (`web/pelouse`, `web/avatars`), téléchargés seulement
/// quand un écran en a besoin, une seule fois, dans l'ordre demandé.
abstract final class PelouseJs {
  static final _charges = <String, Future<void>>{};

  static const _trois = 'pelouse/trois.js';

  /// Les joueurs vus en petit : sur l'accueil, et leur visage sur le profil.
  static const equipe = [_trois, 'avatars/equipe.js'];

  /// La pelouse de l'accueil et ses joueurs.
  static const scene = [
    ...equipe,
    'pelouse/socle.js',
    'pelouse/terrain.js',
    'pelouse/horloge.js',
    'pelouse/scene3d.js',
    'pelouse/pont.js',
  ];

  /// Le personnage de « Mon avatar », en grand.
  static const avatar = [_trois, 'avatars/moteur.js'];

  static Future<void> charge(List<String> fichiers) async {
    // Tous viennent en même temps ; chacun attend le précédent pour démarrer.
    for (final f in fichiers) {
      if (!_charges.containsKey(f)) _annonce(f);
    }
    for (final f in fichiers) {
      await (_charges[f] ??= _un(f));
    }
  }

  static String _adresse(String fichier) {
    final version =
        globalContext.getProperty<JSString?>('AS_GRINTA_WEB_VERSION'.toJS);
    return '$fichier'
        '${version == null ? '' : '?v=${Uri.encodeComponent(version.toDart)}'}';
  }

  static void _annonce(String fichier) => web.document.head!.append(
        web.HTMLLinkElement()
          ..rel = 'preload'
          ..as = 'script'
          ..href = _adresse(fichier),
      );

  static Future<void> _un(String fichier) async {
    final script = web.HTMLScriptElement()..src = _adresse(fichier);
    final fini = script.onLoad.first;
    final rate = script.onError.first.then<void>((_) {
      throw StateError('Fichier non chargé : $fichier');
    });
    web.document.head!.append(script);
    try {
      await Future.any<void>([fini, rate]);
    } catch (_) {
      // Une coupure de réseau : on réessaiera à la prochaine ouverture.
      _charges.remove(fichier);
      script.remove();
      rethrow;
    }
  }

  static JSObject? objet(String nom) =>
      globalContext.getProperty<JSObject?>(nom.toJS);
}
