import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/desktop_zoom.dart';

void main() {
  for (final window in const [
    Size(390, 844),
    Size(768, 1024),
    Size(1440, 900),
    Size(844, 390),
  ]) {
    testWidgets(
      'fenêtre ${window.width} × ${window.height} : les écrans lisent la '
      'place qu’ils ont vraiment',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = window;
        addTearDown(tester.view.reset);
        late Size read;
        late Size available;
        late double pixels;
        await tester.pumpWidget(
          MaterialApp(
            home: const SizedBox.shrink(),
            builder: (context, _) => DesktopZoom(
              builder: (context) {
                read = MediaQuery.sizeOf(context);
                pixels = MediaQuery.devicePixelRatioOf(context);
                return LayoutBuilder(
                  builder: (context, constraints) {
                    available = constraints.biggest;
                    return const SizedBox.shrink();
                  },
                );
              },
            ),
          ),
        );
        expect(read, available);
        // Un badge de 100 points occupe 100 × [pixels] pixels à l'écran.
        expect(
          pixels,
          closeTo(DesktopZoom.scaleFor(window.width, window.height), .001),
        );
      },
    );
  }
}
