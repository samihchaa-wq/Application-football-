import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// Délai d'attente d'une vérification d'accès réel à internet.
const Duration reachabilityProbeTimeout = Duration(seconds: 4);

/// Pause entre deux vérifications tant que l'appli est ouverte.
const Duration reachabilityProbeInterval = Duration(seconds: 20);

/// Pause plus courte après un essai raté ou pendant une coupure : l'alerte
/// « Connexion perdue » ne traîne pas une fois le réseau revenu.
const Duration reachabilityRecheckInterval = Duration(seconds: 4);

/// Vérifie qu'internet répond vraiment : n'importe quelle réponse du serveur
/// (même un refus) prouve que le réseau passe.
Future<bool> probeServerReachable() async {
  final baseUrl = AppConfig.supabaseUrl;
  if (baseUrl.isEmpty) return true;
  try {
    await http
        .get(Uri.parse('$baseUrl/auth/v1/health'))
        .timeout(reachabilityProbeTimeout);
    return true;
  } catch (_) {
    return false;
  }
}

class ConnectivityService {
  ConnectivityService(this._connectivity, {Future<bool> Function()? probe})
      : _probe = probe ?? probeServerReachable,
        // Sans adresse de serveur (tests), rien à vérifier : pas de minuteur.
        _canProbe = probe != null || AppConfig.supabaseUrl.isNotEmpty;

  final Connectivity _connectivity;
  final Future<bool> Function() _probe;
  final bool _canProbe;
  Future<bool> Function()? _recheck;

  /// Vérification immédiate demandée par la personne (« Réessayer »). Vrai si
  /// internet répond ; sinon l'état hors ligne reste affiché.
  Future<bool> recheck() async => await _recheck?.call() ?? true;

  Stream<bool> watchOnlineStatus() {
    return _connectivity.onConnectivityChanged.map(
      (results) => results.any((result) => result != ConnectivityResult.none),
    );
  }

  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }

  /// « En ligne » seulement si l'appareil a un réseau ET qu'internet répond.
  /// Le wifi sans internet, un tunnel ou une barre de réseau comptaient
  /// jusqu'ici comme « en ligne ». Deux essais ratés d'affilée sont
  /// nécessaires pour passer hors ligne, afin d'éviter les faux positifs.
  Stream<bool> watchReachability({
    Duration interval = reachabilityProbeInterval,
  }) {
    late final StreamController<bool> controller;
    StreamSubscription<bool>? changes;
    // Une seule vérification en attente à la fois : deux minuteries en
    // parallèle multiplieraient les demandes au serveur.
    Timer? next;
    bool? last;
    var failures = 0;
    var checking = false;

    Future<void> check({bool withProbe = true}) async {
      if (checking || !controller.hasListener) return;
      checking = true;
      next?.cancel();
      try {
        var online = await isOnline();
        if (online) {
          if (!withProbe || await _probe()) {
            failures = 0;
          } else if (++failures < 2) {
            // Un seul échec : on garde l'état connu et on revérifie vite.
            online = last ?? true;
          } else {
            online = false;
          }
        } else {
          failures = 0;
        }
        if (!controller.hasListener) return;
        if (online != last) {
          last = online;
          controller.add(online);
        }
      } finally {
        checking = false;
        if (_canProbe && controller.hasListener) {
          final soon = failures > 0 || last == false;
          next = Timer(
            soon && interval > reachabilityRecheckInterval
                ? reachabilityRecheckInterval
                : interval,
            () => unawaited(check()),
          );
        }
      }
    }

    Future<bool> recheckNow() async {
      final online = await isOnline() && await _probe();
      if (online) {
        failures = 0;
        if (controller.hasListener && last != true) {
          last = true;
          controller.add(true);
        }
      }
      return online;
    }

    controller = StreamController<bool>(
      onListen: () {
        _recheck = recheckNow;
        // Premier état sans appel réseau : le démarrage reste silencieux, la
        // première vérification part à la fin du premier intervalle.
        unawaited(check(withProbe: false));
        changes = watchOnlineStatus().listen((_) => unawaited(check()));
      },
      onCancel: () async {
        if (_recheck == recheckNow) _recheck = null;
        next?.cancel();
        await changes?.cancel();
      },
    );
    return controller.stream;
  }
}

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  return ConnectivityService(Connectivity());
});

final onlineStatusProvider = StreamProvider<bool>((ref) {
  return ref.watch(connectivityServiceProvider).watchReachability();
});
