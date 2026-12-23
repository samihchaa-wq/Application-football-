import 'dart:io';

import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('aucun logo ni aucune photo n’est réduit sans lissage', () {
    // « high » ne vaut que pour agrandir, et ResizeImage laisse le navigateur
    // réduire l'image sans la lisser : dans les deux cas, un logo affiché en
    // petit sort en escalier. Le réglage par défaut (« medium ») convient.
    final wrong = RegExp(r'FilterQuality\.high|ResizeImage[.(]|cacheHeight:');
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => wrong.hasMatch(file.readAsStringSync()))
        .map((file) => file.path);
    expect(files, isEmpty);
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
