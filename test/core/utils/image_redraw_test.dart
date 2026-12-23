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
}
