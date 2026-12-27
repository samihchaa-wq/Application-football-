import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/deferred_route_page.dart';
import 'package:petit_filet/core/nuit/passage_match_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/match_lineup_page.dart'
    deferred as fiche;

/// La fiche d'un match, dont le code n'est téléchargé qu'à son premier besoin.
/// L'accueil le prépare : toucher le prochain match l'ouvre alors sans attendre.
abstract final class FicheMatchDifferee {
  static bool _prete = false;
  static Future<void>? _prepare;

  /// Le code est là.
  static bool get prete => _prete;

  /// Sans réseau, on réessaiera à la prochaine demande.
  static Future<void> prepare() =>
      _prepare ??= _charge().catchError((Object _) {
        _prepare = null;
      });

  static Future<void> _charge() async {
    await fiche.loadLibrary();
    _prete = true;
  }

  static Page<void> page(GoRouterState state, {bool Function()? retourNet}) {
    final matchId = state.pathParameters['matchId'] ?? '';
    return pageFicheMatch(
      state,
      matchId: matchId,
      retourNet: retourNet,
      child: DeferredRoutePage(
        // Un écran neuf par match.
        key: ValueKey<String>(matchId),
        ready: _prete,
        load: _charge,
        builder: (_) => fiche.MatchLineupPage(matchId: matchId),
      ),
    );
  }
}
