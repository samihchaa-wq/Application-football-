import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/app_update_button.dart';

Widget _bar(bool ready, {bool labeled = false}) {
  Widget bubble(IconData i, Color c) => IconButton(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(4),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        style: IconButton.styleFrom(
          foregroundColor: c,
          backgroundColor: c.withValues(alpha: .08),
          side: BorderSide(color: c.withValues(alpha: .18)),
        ),
        icon: SizedBox(width: 30, height: 30, child: Icon(i, size: 26)),
        onPressed: () {},
      );
  return ProviderScope(
    key: ValueKey(ready),
    overrides: [
      appUpdateReadyProvider.overrideWith((ref) => Stream.value(ready)),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Scaffold(
        backgroundColor: AppTheme.background,
        body: Align(
          alignment: Alignment.topCenter,
          child: RepaintBoundary(
            key: const ValueKey('shot'),
            child: Container(
              width: 390,
              height: 60,
              color: AppTheme.surface,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  bubble(Icons.auto_awesome, AppTheme.reward),
                  const SizedBox(width: 2),
                  AppUpdateButton(showLabel: labeled),
                  const SizedBox(width: 2),
                  bubble(Icons.workspace_premium_outlined, AppTheme.reward),
                  const SizedBox(width: 2),
                  bubble(Icons.notifications_none, AppTheme.textSecondary),
                  const SizedBox(width: 2),
                  bubble(Icons.settings_outlined, AppTheme.textSecondary),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    final dir = Platform.environment['MATERIAL_ICONS_DIR'];
    if (dir == null) return;
    final bytes = File('$dir/MaterialIcons-Regular.otf').readAsBytesSync();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  });

  testWidgets('point d’alerte seulement quand une mise à jour est prête',
      (tester) async {
    await tester.pumpWidget(_bar(false));
    await tester.pump();
    expect(find.byIcon(Icons.sync), findsOneWidget);
    expect(find.byKey(const ValueKey('update-ready-indicator')), findsNothing);

    await tester.pumpWidget(_bar(true));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('update-ready-indicator')),
      findsOneWidget,
    );
  });

  testWidgets('hors navigateur, l’appui dit que tout est à jour',
      (tester) async {
    await tester.pumpWidget(_bar(false));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.sync));
    await tester.pump();
    await tester.pump();
    expect(find.text('Tu as déjà la dernière version.'), findsOneWidget);
  });

  testWidgets('capture de la barre', (tester) async {
    final dir = Platform.environment['SHOTS_DIR'];
    if (dir == null) return;
    for (final ready in [false, true]) {
      await tester.pumpWidget(_bar(ready));
      await tester.pump();
      await tester.runAsync(() async {
        final b = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('shot')));
        final img = await b.toImage(pixelRatio: 3);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/barre_${ready ? 'prete' : 'normale'}.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
      });
    }
  });
}
