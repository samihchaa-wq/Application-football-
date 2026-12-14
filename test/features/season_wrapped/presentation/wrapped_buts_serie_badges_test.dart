import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/season_wrapped_repository.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';

SeasonWrapped _wrapped({
  int goals = 0,
  int goalsBefore = 0,
  int matches = 17,
  int clubMatches = 20,
  int? presence,
  int badges = 0,
}) =>
    SeasonWrapped.fromJson({
      'season_name': '2026',
      'roster_size': 19,
      'matches_played': matches,
      'club_matches': clubMatches,
      'presence_matches': presence ?? matches,
      'goals': goals,
      'goals_before': goalsBefore,
      'longest_streak': 10,
      'streak_rank': 7,
      'badge_count': badges,
      'badges': [
        for (var i = 0; i < badges; i += 1)
          {'code': 'b$i', 'name': 'Badge $i', 'emoji': '🏅'},
      ],
    });

ArmoireBadge _badge(int i) => ArmoireBadge(
      def: BadgeDef(
        code: 'b$i',
        name: 'Badge $i',
        description: '',
        emoji: '🏅',
        imageUrl: null,
        color: null,
        family: 'joueur',
        kind: 'tier',
        category: 'all_time',
        metric: 'matches',
        threshold: 10 * (i + 1),
        sortOrder: i,
      ),
      state: BadgeState.validated,
    );

Future<void> _montrer(
  WidgetTester tester,
  SeasonWrapped wrapped,
  WrappedSlideKind kind, {
  Size size = const Size(390, 844),
  double scale = 1,
  String? capture,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final index = wrappedSlidePlan(wrapped, 0x7fffffff).indexOf(kind);
  expect(index, isNonNegative, reason: 'écran absent du plan');
  final slides = buildWrappedSlides(
    wrapped: wrapped,
    playerName: 'Samih',
    onShare: () {},
  );
  final key = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        myArmoireProvider.overrideWith(
          (ref) async => Armoire(
            validated: [
              for (var i = 0; i < wrapped.badges.length; i += 1) _badge(i),
            ],
            inProgress: const [],
            locked: const [],
          ),
        ),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            disableAnimations: true,
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            body: RepaintBoundary(key: key, child: slides[index]),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 3));
  final dir = Platform.environment['CAPTURE_DIR'];
  if (dir != null && capture != null) {
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$capture.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }
}

/// Pour les captures seulement : les vraies polices à la place des blocs.
Future<void> _chargerPolices() async {
  for (final (famille, fichiers) in [
    (
      'Oswald',
      ['Oswald-Light', 'Oswald-Regular', 'Oswald-Medium', 'Oswald-Bold']
    ),
    ('Roboto', ['Roboto-Regular']),
  ]) {
    final loader = FontLoader(famille);
    for (final f in fichiers) {
      loader.addFont(
        File('assets/fonts/$f.ttf').readAsBytes().then(
              (b) => ByteData.sublistView(b),
            ),
      );
    }
    await loader.load();
  }
}

void main() {
  setUpAll(() async {
    if (Platform.environment['CAPTURE_DIR'] != null) await _chargerPolices();
  });

  testWidgets('buts à 0 : la phrase tient compte des saisons précédentes', (
    tester,
  ) async {
    await _montrer(tester, _wrapped(goalsBefore: 4), WrappedSlideKind.goals,
        capture: 'buts_avec_historique');
    expect(find.textContaining('4 au compteur avant'), findsOneWidget);
    expect(find.textContaining('l’an prochain'), findsNothing);
  });

  testWidgets('buts à 0 sans aucun but avant : pas de faux historique', (
    tester,
  ) async {
    await _montrer(tester, _wrapped(), WrappedSlideKind.goals,
        capture: 'buts_jamais_marque');
    expect(find.textContaining('Toujours à la recherche du premier'),
        findsOneWidget);
    expect(find.textContaining('avant'), findsNothing);
  });

  testWidgets('série : le pourcentage de présence remplace « pas une absence »',
      (tester) async {
    await _montrer(tester, _wrapped(), WrappedSlideKind.streak,
        capture: 'serie');
    expect(find.textContaining('85 % de présence'), findsOneWidget);
    expect(find.textContaining('Pas une absence'), findsNothing);
  });

  test('présence : sans matchs du club, aucun pourcentage', () {
    expect(_wrapped(clubMatches: 0).presencePct, isNull);
    expect(_wrapped(matches: 20, clubMatches: 20).presencePct, 100);
    // Récap archivé plus ancien que la lecture du jour : 10 présences sur 12.
    expect(
        _wrapped(matches: 20, clubMatches: 12, presence: 10).presencePct, 83);
  });

  for (final n in [12, 14, 21, 30]) {
    testWidgets('badges : les $n sont tous montrés, sans « et N autres »', (
      tester,
    ) async {
      final erreurs = <String>[];
      final ancien = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) {
          erreurs.add(d.exceptionAsString().split('\n').first);
        } else {
          ancien?.call(d);
        }
      };
      addTearDown(() => FlutterError.onError = ancien);

      await _montrer(tester, _wrapped(badges: n), WrappedSlideKind.badges,
          size: const Size(360, 740), scale: 1.1, capture: 'badges_$n');
      for (var i = 0; i < n; i += 1) {
        expect(find.text('Badge $i'), findsOneWidget, reason: 'badge $i');
      }
      expect(find.textContaining('autre'), findsNothing);
      expect(erreurs, isEmpty);
    });
  }
}
