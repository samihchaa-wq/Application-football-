import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/utils/image_redraw.dart';
import 'package:petit_filet/core/widgets/kit_portrait.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Fichier à part : les images du maillot sont gardées pour toute l'application,
// ce test doit être le premier à les demander.
void main() {
  testWidgets(
      'réseau coupé au premier portrait : le suivant retrouve le vrai maillot',
      (tester) async {
    redrawAfterNewImages();
    var online = false;
    var requests = 0;
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (message) async {
        requests++;
        if (!online) return null;
        final name = utf8.decode(Uint8List.sublistView(message!));
        return ByteData.sublistView(File(name).readAsBytesSync());
      },
    );

    Future<PortraitJerseyPainter> openPortrait() async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: KitPortrait(
            kit: ClubKits.of(JerseyOption.france),
            child: const SizedBox(),
          ),
        ));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      return tester
          .widget<CustomPaint>(find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint &&
                widget.painter is PortraitJerseyPainter,
          ))
          .painter! as PortraitJerseyPainter;
    }

    expect((await openPortrait()).luma, isNull, reason: 'hors ligne : aplat');
    online = true;
    final jersey = await openPortrait();
    expect(jersey.luma, isNotNull, reason: 'réseau revenu : plis');
    expect(jersey.collar, isNotNull, reason: 'réseau revenu : col');

    // Le premier dessin du maillot n'est pas lissé sur le web : il en faut un
    // second, même si plus rien ne bouge à l'écran.
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.binding.delayed(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);

    // Une fois chargées, elles servent à tous les portraits.
    final loaded = requests;
    expect((await openPortrait()).luma, same(jersey.luma));
    expect(requests, loaded);
  });
}
