import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Quand l'onglet se ferme, un appel normal n'a pas le temps de partir : la
/// place de pilote restait bloquée jusqu'à une minute. Cet envoi « keepalive »
/// survit à la fermeture de la page. Renvoie la fonction qui retire l'écoute.
void Function() registerPilotReleaseOnPageClose({
  required String supabaseUrl,
  required String anonKey,
  required String? Function() accessToken,
  required String matchId,
}) {
  void listener(web.Event _) {
    final token = accessToken();
    if (token == null || supabaseUrl.isEmpty) return;
    final headers = web.Headers()
      ..append('apikey', anonKey)
      ..append('Authorization', 'Bearer $token')
      ..append('Content-Type', 'application/json');
    web.window.fetch(
      '$supabaseUrl/rest/v1/rpc/release_match_live_pilot'.toJS,
      web.RequestInit(
        method: 'POST',
        headers: headers,
        body: '{"p_match_id":"$matchId"}'.toJS,
        keepalive: true,
      ),
    );
  }

  final jsListener = listener.toJS;
  web.window.addEventListener('pagehide', jsListener);
  // Tant que le pilote est à l'écran, une mise à jour ne recharge plus la page
  // (voir web/app_shell.js).
  globalContext.setProperty('asGrintaKeepOpen'.toJS, true.toJS);
  return () {
    globalContext.setProperty('asGrintaKeepOpen'.toJS, false.toJS);
    web.window.removeEventListener('pagehide', jsListener);
  };
}
