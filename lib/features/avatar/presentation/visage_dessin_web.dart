import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:petit_filet/core/pelouse/pelouse_js.dart';

/// Le visage d'un joueur, dessiné par `web/avatars/equipe.js` : une image de
/// [cote] pixels de côté, sans fond. Nul si l'appareil refuse la 3D.
Future<Uint8List?> dessineVisage(
  Map<String, Object?> avatar, {
  required List<Object> kit,
  required bool gardien,
  required int cote,
}) async {
  await PelouseJs.charge(PelouseJs.equipe);
  final image = await PelouseJs.objet('PFEquipe')!
      .callMethodVarArgs<JSPromise<JSUint8Array?>>('visage'.toJS, [
    avatar.jsify(),
    {'kit': kit, 'gardien': gardien, 'cote': cote}.jsify(),
  ]).toDart;
  return image?.toDart;
}
