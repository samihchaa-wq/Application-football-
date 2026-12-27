import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/browser_history.dart' as history;
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';

/// Retour du téléphone (Android) ou du navigateur, et adresses ouvertes de
/// l'extérieur (notification du téléphone, lien).
///
/// Le navigateur ne connaît que les pages. Avec une fenêtre, une feuille ou un
/// formulaire ouvert par-dessus, il changeait la page du dessous : la fenêtre
/// restait à l'écran au-dessus d'une autre page, et une saisie disparaissait
/// sans un mot. Ici, le retour ferme d'abord ce qui est au-dessus ; une adresse
/// ouverte ferme tout, après une question si une saisie est en cours.
///
/// À inscrire avant le routeur : le premier observateur qui répond « vrai »
/// garde l'événement pour lui.
class BrowserBackObserver with WidgetsBindingObserver {
  BrowserBackObserver(
    this._router, {
    this.goForward = history.goForward,
    this.goBack = history.goBack,
  });

  final GoRouter _router;

  /// Rend au navigateur la page qu'il vient de quitter.
  final void Function() goForward;

  /// Rend au navigateur la page d'avant l'adresse refusée.
  final void Function() goBack;

  /// Heure du dernier [goForward] ou [goBack], dont l'écho n'est pas un
  /// nouveau changement de page.
  DateTime? _movedAt;

  DateTime? _browserMovedAt;

  /// Le navigateur vient de changer de page, par son geste ou ses boutons.
  bool get browserJustMoved =>
      _browserMovedAt != null &&
      DateTime.now().difference(_browserMovedAt!) < const Duration(seconds: 1);

  /// Adresse en attente de la réponse à la question.
  RouteInformation? _link;

  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    _browserMovedAt = DateTime.now();
    final movedAt = _movedAt;
    _movedAt = null;
    if (movedAt != null &&
        DateTime.now().difference(movedAt) < const Duration(seconds: 1)) {
      return true;
    }
    // Sans état : une adresse ouverte, pas un retour.
    if (routeInformation.state == null) {
      if (!_isAnyCovered() && !anyUnsavedChanges()) return false;
      unawaited(_open(routeInformation));
      return true;
    }
    if (!_shouldStay()) return false;
    _movedAt = DateTime.now();
    goForward();
    unawaited(_router.routerDelegate.popRoute());
    return true;
  }

  Future<void> _open(RouteInformation link) async {
    final asking = _link != null;
    _link = link;
    if (asking) return;
    final leave = await confirmLeavingEverything();
    final target = _link!;
    _link = null;
    if (!leave) {
      // La même adresse n'ajoute pas de page à l'historique du navigateur.
      if (target.uri != _router.routerDelegate.currentConfiguration.uri) {
        _movedAt = DateTime.now();
        goBack();
      }
      return;
    }
    for (final navigator in _navigators()) {
      navigator.popUntil((route) => route.settings is Page);
    }
    await _router.routeInformationProvider.didPushRouteInformation(target);
  }

  bool _shouldStay() =>
      _isAnyCovered() || hasUnsavedChanges(_navigators().lastOrNull);

  bool _isAnyCovered() => _navigators().any(_isCovered);

  /// Du navigateur principal à celui de la page affichée.
  List<NavigatorState> _navigators() {
    final delegate = _router.routerDelegate;
    final keys = [delegate.navigatorKey];
    if (delegate.currentConfiguration.isNotEmpty) {
      RouteMatchBase match = delegate.currentConfiguration.matches.last;
      while (match is ShellRouteMatch) {
        keys.add(match.navigatorKey);
        match = match.matches.last;
      }
    }
    return keys.map((key) => key.currentState).nonNulls.toList();
  }

  /// Une fenêtre ou un formulaire que le routeur ne connaît pas.
  bool _isCovered(NavigatorState navigator) {
    Route<void>? top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    return top != null && top!.settings is! Page;
  }
}

/// « Annuler » activé deux fois dans le même instant (lecteur d'écran,
/// téléphone lent) fermait la fenêtre, puis la dernière page dessous : écran
/// noir jusqu'au rechargement. La dernière page affichée revient, une image
/// plus tard : remise tout de suite, go_router la croit toujours affichée.
void keepLastPage(GoRouter router) {
  final delegate = router.routerDelegate;
  var last = delegate.currentConfiguration;
  delegate.addListener(() {
    final current = delegate.currentConfiguration;
    if (current.isNotEmpty) {
      last = current;
    } else if (!current.isError && last.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (delegate.currentConfiguration.isEmpty) {
          router.restore(_reopened(last));
        }
      });
    }
  });
}

/// Les mêmes pages, prêtes à être refermées. go_router attend de chacune une
/// seule réponse : l'appui en trop l'avait déjà donnée, et le « Retour » suivant
/// s'arrêtait sur une erreur, écran vide.
RouteMatchList _reopened(RouteMatchList pages) {
  RouteMatchBase reopen(RouteMatchBase page) => switch (page) {
        ImperativeRouteMatch() when page.completer.isCompleted =>
          ImperativeRouteMatch(
            pageKey: page.pageKey,
            matches: page.matches,
            completer: Completer<Object?>(),
          ),
        ShellRouteMatch() => ShellRouteMatch(
            route: page.route,
            matches: page.matches.map(reopen).toList(),
            matchedLocation: page.matchedLocation,
            pageKey: page.pageKey,
            navigatorKey: page.navigatorKey,
          ),
        _ => page,
      };
  return RouteMatchList(
    matches: pages.matches.map(reopen).toList(),
    uri: pages.uri,
    pathParameters: pages.pathParameters,
    extra: pages.extra,
    error: pages.error,
  );
}
