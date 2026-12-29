import 'dart:typed_data';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/widgets/kit_portrait.dart';
import 'package:petit_filet/core/widgets/photo_crop_preview.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  tearDown(KitPhotos.reset);

  testWidgets('Autre conserve sa photo entière', (tester) async {
    KitPhotos.setFromJson({'mode': 'drawn_kit'});
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PlayerAvatar(
            photoUrl: 'https://example.test/profile/avatar_other_123.png',
          ),
        ),
      ),
    );
    final avatar = find.byType(PlayerAvatar);
    final image = tester.widget<Image>(
        find.descendant(of: avatar, matching: find.byType(Image)));
    const photo = SizedBox(key: ValueKey('unchanged-photo'));
    final rendered =
        image.frameBuilder!(tester.element(avatar), photo, 0, false);
    expect(identical(rendered, photo), isTrue);
    expect(find.byType(KitPortrait), findsNothing);
    expect(find.byType(ClipOval), findsOneWidget);
  });
  Future<CroppedPhoto?> crop(WidgetTester tester, img.Image source) async {
    CroppedPhoto? photo;
    final bytes = Uint8List.fromList(img.encodePng(source));
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async =>
                    photo = await cropProfilePhoto(context, bytes),
                child: const Text('Photo')))));
    await tester.tap(find.text('Photo'));
    await tester.pumpAndSettle();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Utiliser'));
      for (var i = 0; i < 40 && photo == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    return photo;
  }

  img.Image opaque() {
    final source = img.Image(width: 40, height: 40, numChannels: 4);
    return img.fill(source, color: img.ColorRgba8(150, 80, 30, 255));
  }

  testWidgets('une photo avec fond est reconnue toute seule', (tester) async {
    expect((await crop(tester, opaque()))?.mode, PlayerPhotoMode.other);
  });
  testWidgets('une photo sans fond reste sans fond', (tester) async {
    final source = opaque();
    for (final pixel in source) {
      final (dx, dy) = (pixel.x - 20, pixel.y - 20);
      if (dx * dx + dy * dy >= 13 * 13) pixel.a = 0;
    }
    final photo = await crop(tester, source);
    expect(photo?.mode, PlayerPhotoMode.player);
    expect(img.decodeImage(photo!.bytes)!.getPixel(2, 2).a, 0);
  });
  testWidgets('un seul pixel transparent ne suffit pas', (tester) async {
    final source = opaque()..setPixelRgba(0, 0, 0, 0, 0, 0);
    expect((await crop(tester, source))?.mode, PlayerPhotoMode.other);
  });
}
