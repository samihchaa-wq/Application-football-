import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/kit_jersey.dart';

void main() {
  const noir = Color(0xFF000000);
  const blanc = Color(0xFFFFFFFF);

  Future<void> dessine(WidgetTester t, Color corps, TourMaillot tour) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
            child: SizedBox(
          width: 104,
          child: KitJersey(
            tour: tour,
            semanticLabel: 'Maillot',
            kit: ClubKit(
              slot: JerseyOption.france,
              label: 'Domicile',
              body: corps,
              trim: blanc,
              enabled: true,
            ),
          ),
        )),
      ),
    );
  }

  /// Les couleurs des traits du dessin, dans l'ordre.
  List<int> tours(WidgetTester t) {
    final toile = TestRecordingCanvas();
    final dessin = find.descendant(
      of: find.byType(KitJersey),
      matching: find.byType(CustomPaint),
    );
    t.widget<CustomPaint>(dessin).painter!.paint(toile, t.getSize(dessin));
    return [
      for (final appel in toile.invocations)
        if (appel.invocation.memberName == #drawPath)
          if (appel.invocation.positionalArguments[1] case final Paint p)
            if (p.style == PaintingStyle.stroke) p.color.toARGB32(),
    ];
  }

  setUp(() => NouveauDesign.regle(actif: true));
  tearDown(() => NouveauDesign.regle(actif: false));

  testWidgets('dans les réglages, un maillot sombre a un tour clair', (
    t,
  ) async {
    await dessine(t, noir, TourMaillot.fin);
    expect(tours(t), [0xFF98A3B0]);
    await dessine(t, blanc, TourMaillot.fin);
    expect(tours(t), [0x59000000]);
  });

  testWidgets('dans un match, le tour est sombre, avec un halo au besoin', (
    t,
  ) async {
    await dessine(t, noir, TourMaillot.epais);
    expect(tours(t), [0xFF0B1210]);
    await dessine(t, noir, TourMaillot.halo);
    expect(tours(t), [0xCCFFFFFF, 0xFF0B1210]);
  });

  testWidgets('ancien design : le dessin d’avant', (t) async {
    NouveauDesign.regle(actif: false);
    await dessine(t, noir, TourMaillot.halo);
    expect(tours(t), hasLength(1));
    expect(tours(t).single, isNot(0xFF0B1210));
  });
}
