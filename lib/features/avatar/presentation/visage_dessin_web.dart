import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:petit_filet/core/pelouse/pelouse_js.dart';

/// Le visage, dessiné par `web/pelouse/visage.js`. Nul si l'appareil refuse
/// la 3D.
Future<Uint8List?> dessineVisage(
  double largeur,
  double hauteur,
  double finesse,
  Map<String, Object> traits,
) async {
  await PelouseJs.charge(PelouseJs.visage);
  final url =
      PelouseJs.objet('PFVisage')?.callMethodVarArgs<JSString?>('image'.toJS, [
    largeur.toJS,
    hauteur.toJS,
    finesse.toJS,
    traits.jsify(),
  ])?.toDart;
  final virgule = url?.indexOf(',') ?? -1;
  if (url == null || virgule < 0) return null;
  return base64Decode(url.substring(virgule + 1));
}
