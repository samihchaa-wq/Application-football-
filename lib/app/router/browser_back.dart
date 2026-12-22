import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/browser_history.dart' as history;
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';

/// Retour du téléphone (Android) ou du navigateur.
///
/// Le navigateur ne connaît que les pages. Avec une fenêtre, une feuille ou un
/// formulaire ouvert par-dessus, il changeait la page du dessous : la fenêtre
/// restait à l'écran au-dessus d'une autre page, et une saisie disparaissait
/// sans un mot. Ici, le retour ferme d'abord ce qui est au-dessus.
///
/// À inscrire avant le routeur : le premier observateur qui répond « vrai »
/// garde le retour pour lui.
class BrowserBackObserver with WidgetsBindingObserver {
  BrowserBackObserver(this._router, {this.goForward = history.goForward});

  final GoRouter _router;

  /// Rend au navigateur la page qu'il vient de quitter.
  final void Function() goForward;

  /// Heure du dernier [goForward], dont l'écho n'est pas un nouveau retour.
  DateTime? _wentForwardAt;

  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    final wentForwardAt = _wentForwardAt;
    _wentForwardAt = null;
    if (wentForwardAt != null &&
        DateTime.now().difference(wentForwardAt) < const Duration(seconds: 1)) {
      return true;
    }
    // Sans état : une adresse ouverte (lien, notification), pas un retour.
    if (routeInformation.state == null || !_shouldStay()) return false;
    _wentForwardAt = DateTime.now();
    goForward();
    unawaited(_router.routerDelegate.popRoute());
    return true;
  }

  bool _shouldStay() {
    final delegate = _router.routerDelegate;
    var navigator = delegate.navigatorKey.currentState;
    if (_isCovered(navigator)) return true;
    if (delegate.currentConfiguration.isEmpty) return false;
    RouteMatchBase match = delegate.currentConfiguration.matches.last;
    while (match is ShellRouteMatch) {
      navigator = match.navigatorKey.currentState;
      if (_isCovered(navigator)) return true;
      match = match.matches.last;
    }
    return hasUnsavedChanges(navigator);
  }

  /// Une fenêtre ou un formulaire que le routeur ne connaît pas.
  bool _isCovered(NavigatorState? navigator) {
    Route<void>? top;
    navigator?.popUntil((route) {
      top = route;
      return true;
    });
    return top != null && top!.settings is! Page;
  }
}
