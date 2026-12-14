import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_motion.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';

void main() {
  testWidgets('le gros chiffre de chaque écran est centré', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final wrapped = demoSeasonWrapped('2026-2027');
    final slides = buildWrappedSlides(
      wrapped: wrapped,
      playerName: 'Samih',
      onShare: () {},
    );
    final dir = Platform.environment['CAPTURE_DIR'];

    for (var i = 0; i < slides.length; i += 1) {
      final key = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: RepaintBoundary(key: key, child: slides[i]),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      final counters = find.byType(WrappedCountUp);
      if (counters.evaluate().length == 1) {
        expect(tester.getCenter(counters).dx, closeTo(195, 1),
            reason: 'écran $i');
      }
      if (dir != null) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/slide_$i.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    }
  });
}
