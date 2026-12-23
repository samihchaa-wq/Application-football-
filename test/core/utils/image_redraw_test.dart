import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:petit_filet/core/utils/image_redraw.dart';

void main() {
  testWidgets('une image qui arrive est redessinée une fois, pas en boucle',
      (tester) async {
    redrawAfterNewImages();
    bool scheduled() => tester.binding.hasScheduledFrame;

    await tester.pumpWidget(const SizedBox());
    expect(scheduled(), isFalse, reason: 'aucune image : rien de plus');

    for (final side in [4, 8]) {
      final image =
          MemoryImage(img.encodePng(img.Image(width: side, height: side)));
      await tester.pumpWidget(Image(image: image));
      await tester.runAsync(
        () => precacheImage(image, tester.element(find.byType(Image))),
      );
      await tester.pump(); // L'image apparaît.
      expect(scheduled(), isFalse);
      await tester.binding.delayed(const Duration(milliseconds: 100));
      expect(scheduled(), isTrue, reason: 'à redessiner une fois');

      await tester.pump();
      await tester.binding.delayed(const Duration(seconds: 5));
      expect(scheduled(), isFalse, reason: 'l’appli ne tourne pas à vide');
    }
  });

  testWidgets('une image à enregistrer est dessinée deux fois, sans se doubler',
      (tester) async {
    await tester.runAsync(() async {
      // Rouge à moitié transparent.
      final pixels = Uint8List.fromList(
        List.generate(8 * 8, (_) => [128, 0, 0, 128]).expand((p) => p).toList(),
      );
      final done = Completer<ui.Image>();
      ui.decodeImageFromPixels(
          pixels, 8, 8, ui.PixelFormat.rgba8888, done.complete);
      final image = await done.future;
      const source = ui.Rect.fromLTWH(0, 0, 8, 8);
      const target = ui.Rect.fromLTWH(0, 0, 4, 4);

      final canvas = _CountingCanvas();
      drawReduced(canvas, image, source, target);
      expect(canvas.draws, 2, reason: 'le premier dessin n’est pas lissé');

      final recorder = ui.PictureRecorder();
      final real = ui.Canvas(recorder)
        ..drawRect(target, ui.Paint()..color = const ui.Color(0xFF0000FF));
      drawReduced(real, image, source, target);
      final saved = await recorder.endRecording().toImage(4, 4);
      final rgba = (await saved.toByteData())!.buffer.asUint8List();
      // Le fond bleu reste visible au travers, à moitié.
      expect(rgba[0], closeTo(128, 2));
      expect(rgba[2], closeTo(127, 2));
      expect(rgba[3], 255);
    });
  });
}

class _CountingCanvas implements ui.Canvas {
  var draws = 0;

  @override
  void drawImageRect(
          ui.Image image, ui.Rect src, ui.Rect dst, ui.Paint paint) =>
      draws++;

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}
