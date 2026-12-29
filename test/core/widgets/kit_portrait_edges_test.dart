import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/widgets/kit_portrait.dart';

Future<ui.Image> _image(String asset) async {
  final data = await rootBundle.load(asset);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  return (await codec.getNextFrame()).image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Au-dessus des épaules, les bords du portrait doivent rester vides : sinon
  // un trait vertical apparaît de chaque côté quand le portrait tombe entre
  // deux pixels.
  test('aucun trait vertical sur les bords du portrait', () async {
    final painter = PortraitJerseyPainter(
      body: const ui.Color(0xFF40D0F0),
      trim: const ui.Color(0xFF109090),
      pattern: KitPattern.values.first,
      luma: await _image('assets/composition/portrait_jersey_luma.webp'),
      collar: await _image('assets/composition/portrait_jersey_collar.webp'),
    );
    for (final decalage in [0.0, .25, .5, .75]) {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)..translate(10 + decalage, 10);
      painter.paint(canvas, const ui.Size(201.3, 201.3));
      final image = await recorder.endRecording().toImage(230, 230);
      final pixels = (await image.toByteData())!;
      int alpha(int x, int y) => pixels.getUint8((y * 230 + x) * 4 + 3);
      // Entre 66 % et 76 % de la hauteur : sous le col, au-dessus des épaules.
      for (var y = 143; y < 162; y++) {
        for (final x in [9, 10, 11, 210, 211, 212]) {
          expect(alpha(x, y), lessThan(3), reason: 'x=$x y=$y d=$decalage');
        }
      }
    }
  });
}
