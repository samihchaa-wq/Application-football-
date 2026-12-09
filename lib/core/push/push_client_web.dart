// Pont vers window.asGrintaPush défini dans web/app_shell.js.
import 'dart:js_interop';

import 'package:petit_filet/core/push/home_screen_install.dart';
import 'package:web/web.dart' as web;

@JS('asGrintaPush.support')
external JSBoolean _support();

@JS('asGrintaPush.permission')
external JSString _permission();

@JS('asGrintaPush.subscribe')
external JSPromise<JSString> _subscribe(JSString vapidKey);

@JS('asGrintaPush.current')
external JSPromise<JSString> _current();

@JS('asGrintaPush.canPromptInstall')
external JSBoolean _canPromptInstall();

@JS('asGrintaPush.promptInstall')
external JSPromise<JSString> _promptInstall();

@JS('asGrintaPush.keyStatus')
external JSPromise<JSString> _keyStatus(JSString vapidKey);

@JS('asGrintaPush.unsubscribe')
external JSPromise<JSString> _unsubscribe();

@JS('asGrintaPush.receipts')
external JSPromise<JSString> _receipts();

@JS('asGrintaPush.forgetReceipts')
external JSPromise<JSAny?> _forgetReceipts(JSString sentJson);

@JS('asGrintaPush.setBadge')
external JSPromise<JSAny?> _setBadge(JSNumber count);

@JS('asGrintaUpdate.isReady')
external JSBoolean _updateReady();

@JS('asGrintaUpdate.applyNow')
external JSPromise<JSString> _updateApplyNow();

@JS('asGrintaPush.onReceived')
external void _onReceived(JSFunction callback);

Future<bool> pushSupported() async {
  try {
    return _support().toDart;
  } catch (_) {
    return false;
  }
}

Future<String> pushPermission() async {
  try {
    return _permission().toDart;
  } catch (_) {
    return 'unsupported';
  }
}

Future<String?> pushSubscribe(String vapidPublicKey) async {
  try {
    final result = (await _subscribe(vapidPublicKey.toJS).toDart).toDart;
    return result.isEmpty ? null : result;
  } catch (_) {
    return null;
  }
}

Future<String?> pushCurrentSubscription() async {
  try {
    final result = (await _current().toDart).toDart;
    return result.isEmpty ? null : result;
  } catch (_) {
    return null;
  }
}

Future<String?> pushUnsubscribe() async {
  try {
    final result = (await _unsubscribe().toDart).toDart;
    return result.isEmpty ? null : result;
  } catch (_) {
    return null;
  }
}

/// Accusés d'affichage notés par le service worker, en JSON (`[]` si aucun).
Future<String> pushDisplayReceipts() async {
  try {
    return (await _receipts().toDart).toDart;
  } catch (_) {
    return '[]';
  }
}

/// Oublie les accusés déjà transmis au serveur.
Future<void> pushForgetDisplayReceipts(String sentJson) async {
  try {
    await _forgetReceipts(sentJson.toJS).toDart;
  } catch (_) {}
}

/// Pose le nombre de notifications non lues sur l'icône de l'application
/// (zéro l'efface). Sans effet là où l'icône ne porte pas de chiffre.
Future<void> pushSetAppBadge(int count) async {
  try {
    await _setBadge(count.toJS).toDart;
  } catch (_) {}
}

/// Appelé quand une notification arrive pendant que l'application est
/// ouverte sur cet appareil. Un seul abonné : un nouvel appel remplace le
/// précédent.
void pushListenReceived(void Function() callback) {
  try {
    _onReceived(callback.toJS);
  } catch (_) {}
}

@JS('navigator.standalone')
external JSBoolean? get _iosStandalone;

/// Vrai sur iPhone ou iPad quand l'application est ouverte dans Safari et non
/// depuis l'écran d'accueil : les notifications n'y arrivent pas.
bool pushNeedsHomeScreenInstall() {
  try {
    final navigator = web.window.navigator;
    final standalone = (_iosStandalone?.toDart ?? false) ||
        web.window.matchMedia('(display-mode: standalone)').matches;
    return needsHomeScreenInstall(
      userAgent: navigator.userAgent,
      maxTouchPoints: navigator.maxTouchPoints,
      standalone: standalone,
    );
  } catch (_) {
    return false;
  }
}

/// 'none' sans abonnement, 'match' si l'abonnement de cet appareil a été créé
/// avec [vapidPublicKey], 'mismatch' sinon (il ne reçoit alors plus rien).
Future<String> pushSubscriptionKeyStatus(String vapidPublicKey) async {
  try {
    return (await _keyStatus(vapidPublicKey.toJS).toDart).toDart;
  } catch (_) {
    return 'none';
  }
}

bool _standalone() {
  try {
    return (_iosStandalone?.toDart ?? false) ||
        web.window.matchMedia('(display-mode: standalone)').matches;
  } catch (_) {
    return false;
  }
}

/// iPhone, Android ou autre, d'après le navigateur.
InstallPlatform pushInstallPlatform() {
  try {
    final navigator = web.window.navigator;
    return installPlatformFor(
      userAgent: navigator.userAgent,
      maxTouchPoints: navigator.maxTouchPoints,
    );
  } catch (_) {
    return InstallPlatform.other;
  }
}

/// Vrai quand l'application tourne déjà depuis l'écran d'accueil.
bool pushAppInstalled() => _standalone();

/// Vrai quand le navigateur (Chrome sur Android) propose l'installation en
/// un geste.
bool pushCanPromptInstall() {
  try {
    return _canPromptInstall().toDart;
  } catch (_) {
    return false;
  }
}

/// Ouvre la fenêtre d'installation du navigateur : 'accepted', 'dismissed'
/// ou 'unavailable'.
Future<String> pushPromptInstall() async {
  try {
    return (await _promptInstall().toDart).toDart;
  } catch (_) {
    return 'unavailable';
  }
}

/// Une nouvelle version de l'appli attend d'être appliquée.
bool appUpdateReady() {
  try {
    return _updateReady().toDart;
  } catch (_) {
    return false;
  }
}

/// Applique la mise à jour maintenant : 'applying', 'current' ou 'offline'.
Future<String> appUpdateApplyNow() async {
  try {
    return (await _updateApplyNow().toDart).toDart;
  } catch (_) {
    return 'offline';
  }
}
