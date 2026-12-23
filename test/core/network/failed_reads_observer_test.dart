import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/network/failed_reads_observer.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late StreamController<bool> network;
  late ProviderContainer container;

  setUp(() {
    network = StreamController<bool>();
    container = ProviderContainer(
      observers: [FailedReadsObserver(delay: const Duration(milliseconds: 20))],
      overrides: [onlineStatusProvider.overrideWith((ref) => network.stream)],
    );
    addTearDown(() {
      container.dispose();
      network.close();
    });
    container.listen(onlineStatusProvider, (_, __) {});
  });

  Future<void> later([int milliseconds = 120]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  test('brève coupure : la lecture affichée repart seule', () async {
    var reads = 0;
    final provider = FutureProvider.autoDispose<int>((ref) async {
      if (++reads == 1) throw http.ClientException('Failed to fetch');
      return reads;
    });
    container.listen(provider, (_, __) {});
    await later();
    expect(container.read(provider).valueOrNull, 2);
    expect(reads, 2);
  });

  test('réseau toujours coupé : une seule relance, puis au retour du réseau',
      () async {
    var reads = 0;
    var online = false;
    final provider = FutureProvider.family<int, String>((ref, id) async {
      reads++;
      if (!online) throw TimeoutException('trop long');
      return reads;
    });
    container.listen(provider('a'), (_, __) {});
    await later(300);
    // Jamais en boucle : la lecture de départ et une relance.
    expect(reads, 2);

    network.add(false);
    await later();
    expect(reads, 2);

    online = true;
    network.add(true);
    await later();
    expect(container.read(provider('a')).valueOrNull, 3);
    expect(reads, 3);

    // Une fois lue, plus rien ne repart.
    network
      ..add(false)
      ..add(true);
    await later();
    expect(reads, 3);
  });

  test('refus du serveur : jamais relancé', () async {
    var reads = 0;
    final provider = FutureProvider<int>((ref) async {
      reads++;
      throw const PostgrestException(message: 'Accès refusé', code: '42501');
    });
    container.listen(provider, (_, __) {});
    network
      ..add(false)
      ..add(true);
    await later();
    expect(reads, 1);
  });

  test('écran fermé : rien n’est relu, mais il se rouvre sans l’erreur',
      () async {
    var reads = 0;
    final provider = FutureProvider<int>((ref) async {
      if (++reads == 1) throw http.ClientException('Failed to fetch');
      return reads;
    });
    container.listen(provider, (_, __) {}).close();
    await later();
    expect(reads, 1);

    final reopened = container.listen(provider, (_, __) {});
    await later();
    expect(reopened.read().valueOrNull, 2);
  });
}
