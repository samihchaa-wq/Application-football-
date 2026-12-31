import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Les dessins en 3D (`web/pelouse`, `web/avatars`), téléchargés seulement
/// quand un écran en a besoin, une seule fois, dans l'ordre demandé.
abstract final class PelouseJs {
  static final _charges = <String, Future<void>>{};

  static const _trois = 'pelouse/trois.js';
  static const _modele = [
    'pelouse/socle.js',
    _trois,
    'pelouse/terrain.js',
    'pelouse/horloge.js',
    'pelouse/scene3d.js',
  ];
  static const scene = [..._modele, 'pelouse/pont.js'];
  static const visage = [..._modele, 'pelouse/visage.js'];

  /// Le personnage de « Mon avatar ».
  static const avatar = [_trois, 'avatars/moteur.js'];

  static Future<void> charge(List<String> fichiers) async {
    for (final f in fichiers) {
      await (_charges[f] ??= _un(f));
    }
  }

  static Future<void> _un(String fichier) async {
    final version =
        globalContext.getProperty<JSString?>('AS_GRINTA_WEB_VERSION'.toJS);
    final script = web.HTMLScriptElement()
      ..src = '$fichier'
          '${version == null ? '' : '?v=${Uri.encodeComponent(version.toDart)}'}';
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
