import 'dart:io';

import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('aucun logo ni aucune photo n’est réduit sans lissage', () {
    // « high » ne vaut que pour agrandir, et ResizeImage réduit l'image sans
    // la lisser sur le web : dans les deux cas, un logo affiché en petit sort
    // en escalier. Le réglage par défaut (« medium ») convient.
    final wrong = RegExp(r'FilterQuality\.high|ResizeImage[.(]|cacheHeight:');
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => wrong.hasMatch(file.readAsStringSync()))
        .map((file) => file.path);
    expect(files, isEmpty);
  });

  test('une image à enregistrer passe toujours par drawReduced', () {
    // Dessinée une seule fois, elle n'est pas lissée sur le web. Le maillot
    // des portraits, lui, reste à l'écran : il est redessiné.
    const allowed = [
      'lib/core/utils/image_redraw.dart',
      'lib/core/widgets/kit_portrait.dart',
    ];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => file.readAsStringSync().contains('drawImage'))
        .map((file) => file.path);
    expect(files, unorderedEquals(allowed));
  });

  testWidgets('un petit badge n’est pas réduit plus de deux fois au décodage',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: BadgeEmblem(
            emoji: '⚽',
            size: 24,
            imageUrl: 'https://exemple.test/badge.jpg',
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image)).image;
    expect((image as ResizeImage).width, greaterThanOrEqualTo(200));
  });
}
