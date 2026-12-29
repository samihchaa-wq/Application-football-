import 'dart:ui' as ui;

import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/widgets/couronne.dart';
import 'package:petit_filet/core/widgets/kit_portrait.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Le club a choisi le maillot dessiné sur les photos sans fond.
  setUp(() => KitPhotos.setFromJson({'mode': 'drawn_kit'}));
  tearDown(KitPhotos.reset);

  setUp(ClubKits.reset);
  tearDown(ClubKits.reset);

  test('tous les modèles laissent le visage et la couronne intacts', () async {
    for (final pattern in KitPattern.values) {
      final recorder = ui.PictureRecorder();
      PortraitJerseyPainter(
              body: Colors.red, trim: Colors.white, pattern: pattern)
          .paint(Canvas(recorder), const Size(180, 180));
      final picture = recorder.endRecording();
      final image = await picture.toImage(180, 180);
      final bytes = (await image.toByteData())!.buffer.asUint8List();
      for (var y = 0; y < 100; y++) {
        for (var x = 0; x < 180; x++) {
          expect(bytes[(y * 180 + x) * 4 + 3], 0);
        }
      }
      // Le bas du buste est opaque : le maillot remplace réellement la tenue.
      expect(bytes[(165 * 180 + 90) * 4 + 3], 255);
      image.dispose();
      picture.dispose();
    }
  });

  test('les épaules descendent naturellement, le col laisse le cou visible',
      () async {
    final recorder = ui.PictureRecorder();
    const PortraitJerseyPainter(
      body: Colors.red,
      trim: Colors.yellow,
      pattern: KitPattern.plain,
    ).paint(Canvas(recorder), const Size(180, 180));
    final picture = recorder.endRecording();
    final image = await picture.toImage(180, 180);
    final pixels = (await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    ))!
        .buffer
        .asUint8List();

    int opacityAt(int x, int y) => pixels[(y * 180 + x) * 4 + 3];

    // La manche commence sur une épaule inclinée et ne forme plus un disque.
    expect(opacityAt(12, 125), 0);
    expect(opacityAt(12, 157), 255);
    // Le centre reste ouvert pour le cou photographié, pas pour un faux col.
    expect(opacityAt(90, 119), 0);
    expect(opacityAt(90, 143), 255);

    image.dispose();
    picture.dispose();
  });

  test('le col est plus large et laisse le vrai cou visible', () async {
    for (final dimension in [90, 180, 360]) {
      final scale = dimension / 180;
      final recorder = ui.PictureRecorder();
      const PortraitJerseyPainter(
        body: Colors.red,
        trim: Colors.yellow,
        pattern: KitPattern.plain,
      ).paint(Canvas(recorder), Size.square(dimension.toDouble()));
      final picture = recorder.endRecording();
      final raster = await picture.toImage(dimension, dimension);
      final bytes = (await raster.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!
          .buffer
          .asUint8List();

      int channel(int x, int y, int component) =>
          bytes[((y * scale).round() * dimension + (x * scale).round()) * 4 +
              component];

      // Au-dessus du col, seule la photo réelle du cou doit être visible,
      // même après le flou de l'ombre et à différentes tailles d'avatar.
      expect(channel(90, 132, 3), 0, reason: 'cou ouvert à $dimension px');
      expect(channel(90, 141, 3), 255);
      // Épaule : de la matière rouge ombrée, pas trois grosses bandes jaunes
      // systématiquement collées sur chaque maillot uni.
      expect(channel(30, 141, 3), 255);
      expect(channel(30, 141, 0), greaterThan(channel(30, 141, 1) + 40));

      raster.dispose();
      picture.dispose();
    }
  });

  test('le maillot validé reprend les couleurs de la tenue', () async {
    Future<ui.Image> load(String asset) async {
      final bytes = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    }

    final luma = await load('assets/composition/portrait_jersey_luma.webp');
    final collar = await load('assets/composition/portrait_jersey_collar.webp');
    // 720 x 288 px = 60 % -> 100 % de la hauteur d'un portrait carré.
    expect(luma.width, 720);
    expect(luma.height, 288);
    expect(collar.width, 720);
    expect(collar.height, 288);

    final recorder = ui.PictureRecorder();
    PortraitJerseyPainter(
      body: const Color(0xFFB01E28),
      trim: const Color(0xFFFFC107),
      pattern: KitPattern.plain,
      luma: luma,
      collar: collar,
    ).paint(Canvas(recorder), const Size(300, 300));
    final picture = recorder.endRecording();
    final image = await picture.toImage(300, 300);
    final data = (await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    ))!
        .buffer
        .asUint8List();
    int channel(int x, int y, int component) =>
        data[(y * 300 + x) * 4 + component];

    // Le cou reste ouvert pour la vraie photo ; la poitrine est couverte.
    expect(channel(150, 200, 3), 0);
    expect(channel(150, 260, 3), 255);
    // Poitrine dans la couleur du corps, col dans la couleur secondaire.
    expect(channel(150, 260, 0), greaterThan(channel(150, 260, 1) + 60));
    expect(channel(150, 231, 3), 255);
    expect(channel(150, 231, 1), greaterThan(110));
    expect(channel(150, 260, 1), lessThan(90));

    image.dispose();
    picture.dispose();
    luma.dispose();
    collar.dispose();
  });

  testWidgets('la photo est découpée en courbe et non au cutter sous la joue',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox.square(
          dimension: 180,
          child: KitPortrait(
            kit: ClubKits.of(JerseyOption.france),
            child: const ColoredBox(color: Colors.blue),
          ),
        ),
      ),
    ));

    final clip = tester.widget<ClipPath>(find.byType(ClipPath));
    final mask = clip.clipper!.getClip(const Size(180, 180));
    // Ancien masque : ligne horizontale dès 61,3 %, un rectangle
    // apparaissait au niveau de la mâchoire lorsque le visage était large.
    expect(mask.contains(const Offset(55, 105)), isTrue);
    expect(mask.contains(const Offset(20, 135)), isFalse);
    expect(mask.contains(const Offset(90, 125)), isTrue);
    expect(mask.contains(const Offset(90, 145)), isFalse);
  });

  testWidgets('le patron découpe la photo exactement au bord intérieur du col',
      (tester) async {
    final kit = ClubKits.of(JerseyOption.france);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox.square(
          dimension: 180,
          child: KitPortrait(
            kit: kit,
            child: const ColoredBox(color: Colors.blue),
          ),
        ),
      ),
    ));
    final clip = tester.widget<ClipPath>(find.byType(ClipPath));
    final path = clip.clipper!.getClip(const Size(180, 180));
    expect(path.contains(const Offset(90, 132)), isTrue);
    expect(path.contains(const Offset(90, 141)), isFalse);
    expect(path.contains(const Offset(12, 138)), isFalse);
    expect(find.byKey(const ValueKey('portrait-jersey-field')), findsOneWidget);
  });

  testWidgets('aucun maillot n’est superposé aux avatars joueur et gardien',
      (tester) async {
    final kit = ClubKits.of(JerseyOption.orange).copyWith(
      dressPlayers: true,
      pattern: KitPattern.sash,
      goalkeeperPattern: KitPattern.hoops,
    );
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CompositionKitScope(
      kit: kit,
      child: const Column(children: [
        PlayerAvatar(photoUrl: null, size: 58),
        PlayerAvatar(photoUrl: null, size: 58, isGoalkeeper: true),
      ]),
    ))));
    expect(find.byType(KitPortrait), findsNothing);
    expect(find.byIcon(Icons.checkroom), findsNothing);
    expect(find.byType(PlayerAvatar), findsNWidgets(2));
  });

  testWidgets(
    'le maillot du match habille les photos de composition et de vidéo',
    (tester) async {
      final kit = ClubKits.of(JerseyOption.orange).copyWith(
        dressPlayers: true,
        body: Colors.red,
        goalkeeperBody: Colors.green,
      );
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CompositionKitScope(
            kit: kit,
            child: const Column(
              children: [
                PlayerAvatar(
                  photoUrl: 'https://example.test/joueur.png',
                  size: 58,
                ),
                PlayerAvatar(
                  photoUrl: 'https://example.test/gardien.png',
                  size: 58,
                  isGoalkeeper: true,
                ),
              ],
            ),
          ),
        ),
      ));
      // Ne pas confondre « URL chargée » et « photo décodée » : le
      // frameBuilder n'habille rien avant le premier frame réussi.
      final avatars = find.byType(PlayerAvatar);
      final images = [
        for (var i = 0; i < 2; i++)
          tester.widget<Image>(
            find.descendant(
              of: avatars.at(i),
              matching: find.byType(Image),
            ),
          ),
      ];
      for (var i = 0; i < images.length; i++) {
        final image = images[i];
        expect(image.frameBuilder, isNotNull);
        final context = tester.element(avatars.at(i));
        final placeholder =
            image.frameBuilder!(context, const SizedBox(), null, false);
        expect(placeholder, isNot(isA<KitPortrait>()));
        final dressed =
            image.frameBuilder!(context, const SizedBox(), 0, false);
        expect(dressed, isA<KitPortrait>());
        final portrait = dressed as KitPortrait;
        expect(portrait.kit, kit);
        expect(portrait.isGoalkeeper, i == 1);
      }
    },
  );

  testWidgets('même les petits portraits affichent le maillot du match',
      (tester) async {
    final kit = ClubKits.of(JerseyOption.france).copyWith(dressPlayers: true);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CompositionKitScope(
          kit: kit,
          child: const PlayerAvatar(
            photoUrl: 'https://example.test/joueur.png',
            size: 24,
          ),
        ),
      ),
    ));
    final image = tester.widget<Image>(find.byType(Image));
    final dressed = image.frameBuilder!(
      tester.element(find.byType(PlayerAvatar)),
      const SizedBox(),
      0,
      false,
    );
    expect(dressed, isA<KitPortrait>());
    expect((dressed as KitPortrait).kit, kit);
  });

  testWidgets('profil, effectif et fiche utilisent la tenue par défaut du club',
      (tester) async {
    final defaultKit = ClubKits.enabled.first;
    // Le réglage historique n'est plus un prérequis : tous les portraits
    // disposant d'une photo utilisent la tenue du club, à toute taille.
    expect(defaultKit.dressPlayers, isFalse);

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            PlayerAvatar(
              photoUrl: 'https://example.test/profil.png',
              size: 82,
            ),
            PlayerAvatar(
              photoUrl: 'https://example.test/effectif.png',
              size: 30,
            ),
            PlayerAvatar(
              photoUrl: 'https://example.test/fiche.png',
              size: 96,
            ),
            PlayerAvatar(
              photoUrl: 'https://example.test/gardien.png',
              size: 36,
              isGoalkeeper: true,
            ),
          ],
        ),
      ),
    ));
    final avatars = find.byType(PlayerAvatar);
    expect(avatars, findsNWidgets(4));
    for (var i = 0; i < 4; i++) {
      final avatar = avatars.at(i);
      final image = tester.widget<Image>(
        find.descendant(of: avatar, matching: find.byType(Image)),
      );
      final context = tester.element(avatar);
      expect(
        image.frameBuilder!(context, const SizedBox(), null, false),
        isNot(isA<KitPortrait>()),
      );
      final ready = image.frameBuilder!(
        context,
        const SizedBox(),
        0,
        false,
      );
      expect(ready, isA<KitPortrait>());
      final portrait = ready as KitPortrait;
      expect(portrait.kit, defaultKit);
      expect(portrait.isGoalkeeper, i == 3);
    }
  });

  testWidgets('le portrait suit les changements de tenue du club',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: PlayerAvatar(
          photoUrl: 'https://example.test/joueur.png',
          size: 56,
        ),
      ),
    ));
    KitPortrait dressedPortrait() {
      final avatar = find.byType(PlayerAvatar);
      final image = tester.widget<Image>(find.byType(Image));
      return image.frameBuilder!(
        tester.element(avatar),
        const SizedBox(),
        0,
        false,
      ) as KitPortrait;
    }

    expect(dressedPortrait().kit.body, ClubKits.enabled.first.body);
    final changed = [
      for (final kit in ClubKits.all)
        if (kit.slot == JerseyOption.france)
          kit.copyWith(body: const Color(0xFFBB22CC), dressPlayers: false)
        else
          kit,
    ];
    ClubKits.setFromJson([for (final kit in changed) kit.toJson()]);
    await tester.pump();
    expect(dressedPortrait().kit.body, const Color(0xFFBB22CC));
  });

  testWidgets('la fiche joueur peut fournir sa tenue sans scope de match',
      (tester) async {
    final kit = ClubKits.of(JerseyOption.france).copyWith(dressPlayers: true);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PlayerAvatar(
          photoUrl: 'https://example.test/joueur.png',
          size: 112,
          kit: kit,
        ),
      ),
    ));
    final image = tester.widget<Image>(find.byType(Image));
    final dressed = image.frameBuilder!(
      tester.element(find.byType(PlayerAvatar)),
      const SizedBox(),
      0,
      false,
    );
    expect(dressed, isA<KitPortrait>());
  });

  testWidgets('sans habillage, aucune icône maillot n’est ajoutée',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CompositionKitScope(
      kit: ClubKits.of(JerseyOption.france),
      child: const PlayerAvatar(photoUrl: null, size: 58),
    ))));
    expect(find.byType(KitPortrait), findsNothing);
    expect(find.byIcon(Icons.checkroom), findsNothing);
  });

  test('les couleurs vives du club gardent leur teinte', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Future<ui.Image> load(String asset) async {
      final bytes = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      return (await codec.getNextFrame()).image;
    }

    final luma = await load('assets/composition/portrait_jersey_luma.webp');
    final collar = await load('assets/composition/portrait_jersey_collar.webp');
    // Jaune d'or : éclairci sans précaution, il virait au citron.
    const or = Color(0xFFFFC107);
    final recorder = ui.PictureRecorder();
    PortraitJerseyPainter(
      body: or,
      trim: or,
      pattern: KitPattern.plain,
      luma: luma,
      collar: collar,
    ).paint(Canvas(recorder), const Size(300, 300));
    final image = await recorder.endRecording().toImage(300, 300);
    final data = (await image.toByteData())!;
    for (final (x, y) in [(150, 231), (150, 260), (120, 270)]) {
      final p = (y * 300 + x) * 4;
      final rouge = data.getUint8(p);
      final vert = data.getUint8(p + 1);
      expect(vert / rouge, closeTo(or.g / or.r, .02), reason: '($x, $y)');
      expect(rouge, greaterThan(200), reason: '($x, $y)');
    }
  });

  test('la couronne garde les proportions de son image', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await rootBundle.load('assets/images/couronne.webp');
    final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
    final image = (await codec.getNextFrame()).image;
    expect(image.width / image.height, closeTo(Couronne.rapport, .01));
  });

  test('aucune ligne parasite en haut du maillot', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Future<ui.Image> load(String asset) async {
      final bytes = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    }

    final luma = await load('assets/composition/portrait_jersey_luma.webp');
    final collar = await load('assets/composition/portrait_jersey_collar.webp');
    // 246 px = avatar du profil (82 points) sur un écran x3 : le haut du
    // maillot (60 %) tombe à 147,6 px, entre deux rangées de pixels.
    for (final dimension in [222, 246, 287]) {
      final recorder = ui.PictureRecorder();
      PortraitJerseyPainter(
        body: Colors.white,
        trim: Colors.red,
        pattern: KitPattern.plain,
        luma: luma,
        collar: collar,
      ).paint(Canvas(recorder), Size.square(dimension.toDouble()));
      final picture = recorder.endRecording();
      final raster = await picture.toImage(dimension, dimension);
      final bytes = (await raster.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!
          .buffer
          .asUint8List();
      // Au-dessus des épaules, rien ne doit être peint, sur toute la largeur.
      for (var y = (dimension * .55).floor(); y < dimension * .62; y++) {
        for (final x in [2, dimension ~/ 2, dimension - 3]) {
          expect(bytes[(y * dimension + x) * 4 + 3], 0,
              reason: 'pixel ($x, $y) à $dimension px');
        }
      }
      raster.dispose();
      picture.dispose();
    }
  });
}
