import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/logging/error_category.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';

/// Relance seule les lectures que le réseau a fait échouer.
///
/// Un écran ouvert pendant une coupure gardait « Impossible de charger… »
/// après le retour du réseau : certains n'ont pas de bouton « Réessayer », et
/// d'autres gardaient l'erreur même en les rouvrant.
///
/// Volontairement borné, jamais en boucle : une seule relance après [delay],
/// puis plus rien jusqu'au retour du réseau. Une lecture qui n'est plus à
/// l'écran n'est pas relancée, elle repartira à la prochaine ouverture.
class FailedReadsObserver extends ProviderObserver {
  FailedReadsObserver({this.delay = const Duration(seconds: 15)});

  final Duration delay;

  /// Lectures en échec ; `true` quand la relance isolée a déjà eu lieu.
  final _failed = <ProviderBase<Object?>, bool>{};
  Timer? _timer;

  void _retry(ProviderContainer container, {required bool networkBack}) {
    for (final MapEntry(key: provider, value: retried)
        in _failed.entries.toList()) {
      if (retried && !networkBack) continue;
      _failed[provider] = !networkBack;
      container.invalidate(provider);
    }
  }

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    // Un refus du serveur se répéterait à l'identique.
    if (!isNetworkFailure(error) && error is! TimeoutException) return;
    // Le Live et les options du club relisent déjà par eux-mêmes.
    final isRead = provider is FutureProvider ||
        provider is AutoDisposeFutureProvider ||
        provider is StreamProvider ||
        provider is AutoDisposeStreamProvider;
    if (!isRead || _failed.putIfAbsent(provider, () => false)) return;
    _timer ??= Timer(delay, () {
      _timer = null;
      _retry(container, networkBack: false);
    });
  }

  /// Écran rouvert : sa lecture a de nouveau droit à une relance. (Ne pas
  /// passer par `didDisposeProvider`, appelé aussi à chaque relance : le
  /// compte repartirait de zéro et la relance tournerait en boucle.)
  @override
  void didAddProvider(
    ProviderBase<Object?> provider,
    Object? value,
    ProviderContainer container,
  ) =>
      _failed.remove(provider);

  @override
  void didUpdateProvider(
    ProviderBase<Object?> provider,
    Object? previousValue,
    Object? newValue,
    ProviderContainer container,
  ) {
    if (newValue is! AsyncError) _failed.remove(provider);
    if (provider == onlineStatusProvider &&
        previousValue == const AsyncData(false) &&
        newValue == const AsyncData(true)) {
      Timer.run(() => _retry(container, networkBack: true));
    }
  }
}
