import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

void goForward() => web.window.history.forward();

void goBack() => web.window.history.back();

/// Dit à la page web si une saisie est en cours : une mise à jour ne la
/// recharge pas, et le navigateur demande avant de la fermer
/// (voir web/app_shell.js).
void shareUnsavedChanges(bool Function() hasUnsavedChanges) =>
    globalContext.setProperty(
      'asGrintaUnsavedChanges'.toJS,
      (() => hasUnsavedChanges().toJS).toJS,
    );
