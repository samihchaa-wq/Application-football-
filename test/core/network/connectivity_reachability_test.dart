import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';

class _FakeConnectivity implements Connectivity {
  _FakeConnectivity(this.current);
  List<ConnectivityResult> current;
  final changes = StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => current;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => changes.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('wifi sans internet : hors ligne après deux essais ratés', () async {
    var reachable = false;
    final service = ConnectivityService(
      _FakeConnectivity([ConnectivityResult.wifi]),
      probe: () async => reachable,
    );
    final values = <bool>[];
    final sub = service
        .watchReachability(interval: const Duration(milliseconds: 20))
        .listen(values.add);
    addTearDown(sub.cancel);

    await Future<void>.delayed(const Duration(milliseconds: 100));
    // Un essai raté ne coupe pas ; deux d'affilée oui.
    expect(values.first, isTrue);
    expect(values.last, isFalse);

    reachable = true;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(values.last, isTrue);
  });

  test('« Réessayer » : hors ligne tant qu’internet ne répond pas', () async {
    var reachable = false;
    final service = ConnectivityService(
      _FakeConnectivity([ConnectivityResult.wifi]),
      probe: () async => reachable,
    );
    final values = <bool>[];
    // Deux essais automatiques, puis plus rien : seul l'appui compte ensuite.
    final sub = service
        .watchReachability(interval: const Duration(milliseconds: 60))
        .listen(values.add);
    addTearDown(sub.cancel);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(values, [true, false]);

    expect(await service.recheck(), isFalse);
    expect(values, [true, false]);

    reachable = true;
    expect(await service.recheck(), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(values, [true, false, true]);
  });

  test('aucun réseau : hors ligne sans sonde', () async {
    var probed = 0;
    final service = ConnectivityService(
      _FakeConnectivity([ConnectivityResult.none]),
      probe: () async {
        probed++;
        return true;
      },
    );
    final values = await service
        .watchReachability(interval: const Duration(milliseconds: 20))
        .take(1)
        .toList();
    expect(values, [false]);
    expect(probed, 0);
  });
}
