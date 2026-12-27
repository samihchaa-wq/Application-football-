// Chaque écran du nouveau design, ouvert avec de fausses données, sur deux
// téléphones : un courant, et un petit avec un texte agrandi. L'essai échoue si
// quelque chose déborde ou se casse.
//
// Avec SORTIE=<dossier>, il enregistre aussi les photos, à comparer aux
// maquettes de docs/refonte. NOUVEAU=0 : l'ancien dessin. RELEVE=1 : à la place
// des photos, la liste des textes, icônes, fonds et traits, à comparer à celle
// de la maquette (docs/refonte/outils/releve.js).
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';
import 'package:petit_filet/core/nuit/nuit_messages.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';

import 'releve_outils.dart';

const _cle = Key('photo');

final _env = Platform.environment;
double _largeur = 393;
double _texte = 1;

/// NOUVEAU=0 : les mêmes écrans, avec l'ancien dessin.
final bool nouveau = _env['NOUVEAU'] != '0';

/// Où vont les photos ; sans lui, on vérifie seulement.
final String? _sortie = _env['SORTIE'];

/// LARGEUR=320 TEXTE=1.6 : un seul téléphone, au choix. Une photo : 393, le
/// téléphone de la maquette.
final List<(double, double)> _telephones = [
  if (_env['LARGEUR'] != null || _env['TEXTE'] != null || _sortie != null)
    (
      double.parse(_env['LARGEUR'] ?? '393'),
      double.parse(_env['TEXTE'] ?? '1'),
    )
  else ...[(393, 1), (320, 1.6)],
];

/// Les écritures de l'appli. Roboto et les icônes viennent de Flutter, comme dans le navigateur.
Future<void> _polices() async {
  Future<void> charge(String famille, List<String> chemins) async {
    final l = FontLoader(famille);
    for (final c in chemins.where((c) => File(c).existsSync())) {
      l.addFont(Future.value(ByteData.view(File(c).readAsBytesSync().buffer)));
    }
    await l.load();
  }

  final flutter = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .parent
      .parent
      .parent
      .path;
  final polices =
      '${Platform.environment['FLUTTER_ROOT'] ?? flutter}/bin/cache/artifacts/material_fonts';
  // Une seule épaisseur de Roboto, comme en ligne (point 108 de l'audit).
  for (final f in ['Roboto', 'FlutterTest', 'Ahem']) {
    await charge(f, ['$polices/Roboto-Regular.ttf']);
  }
  await charge('MaterialIcons', ['$polices/MaterialIcons-Regular.otf']);
  await charge('Emoji', ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf']);
  await charge(
      'Lora', ['assets/fonts/Lora-Regular.ttf', 'assets/fonts/Lora-Bold.ttf']);
  await charge('NuitIcones', ['assets/fonts/NuitIcones.ttf']);
  await charge('SofiaSansCondensed', [
    for (final e in ['Regular', 'Medium', 'SemiBold'])
      'assets/fonts/SofiaSansCondensed-$e.ttf',
  ]);
  await charge('Oswald', [
    'assets/fonts/Oswald-Light.ttf',
    'assets/fonts/Oswald-Regular.ttf',
    'assets/fonts/Oswald-Medium.ttf',
    'assets/fonts/Oswald-Bold.ttf',
  ]);
}

/// Un essai qui sert à photographier. Le club s'appelle toujours pareil : c'est le faux club de l'audit.
void photographie(String nom, Future<void> Function(WidgetTester t) corps) {
  for (final (largeur, texte) in _telephones) {
    _photographie('$nom, $largeur points, texte ×$texte', (t) {
      _largeur = largeur;
      _texte = texte;
      return corps(t);
    });
  }
}

void _photographie(String nom, Future<void> Function(WidgetTester t) corps) {
  testWidgets(nom, (t) async {
    addTearDown(() => NouveauDesign.regle(actif: false));
    await t.runAsync(_polices);
    ClubIdentity.set(
      name: 'Étoile Sportive de Valbrume-Tilleuls',
      shortName: 'ESV',
    );
    ClubRules.reset();
    NouveauDesign.regle(actif: nouveau);
    // Les vraies ombres, comme sur un téléphone.
    debugDisableShadows = false;
    try {
      await corps(t);
      // Laisse finir les minuteries, sinon l'essai se plaint à la fin.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    } finally {
      debugDisableShadows = true;
    }
  });
}

/// Un iPhone de 393×845. Pour voir toute une longue page : une hauteur plus grande.
void telephone(WidgetTester t, [double hauteur = 845]) {
  t.view
    ..physicalSize = Size(_largeur * 2, hauteur * 2)
    ..devicePixelRatio = 2;
  addTearDown(t.view.reset);
}

/// L'écran [page] dans l'appli. [onglet] : le menu du bas, avec l'onglet allumé (0 accueil, 1 calendrier, 2 stats) ; null : pas de menu.
/// [reglages] : les fausses données, à prendre dans les essais du même écran (test/features/…).
/// [routeur] : plusieurs écrans et le passage de l'un à l'autre ; [page] ne sert alors pas.
Widget appli(
  Widget page, {
  List<Override> reglages = const [],
  int? onglet,
  GoRouter? routeur,
}) {
  final router = routeur ??
      GoRouter(
        initialLocation: '/avant/page',
        routes: [
          ShellRoute(
            builder: (context, state, child) => onglet == null
                ? child
                : Scaffold(
                    backgroundColor: AppTheme.background,
                    body: SafeArea(child: child),
                    bottomNavigationBar:
                        ShellBottomNav(selectedIndex: onglet, onSelect: (_) {}),
                  ),
            routes: [
              // La page est ouverte depuis une autre : sa flèche de retour est donc là.
              GoRoute(
                path: '/avant',
                builder: (_, __) => const SizedBox(),
                routes: [GoRoute(path: 'page', builder: (_, __) => page)],
              ),
            ],
          ),
        ],
      );
  return RepaintBoundary(
    key: _cle,
    child: ProviderScope(
      key: UniqueKey(),
      overrides: reglages,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light.copyWith(
          scaffoldBackgroundColor: AppTheme.background,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
        ),
        routerConfig: router,
        // L'appli agrandit tous ses textes de 10 % (plus avec le nouveau design).
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(_texte * (nouveau ? 1 : 1.10))),
          child: ColoredBox(
            color: AppTheme.background,
            child: MessagesNuit(child: child!),
          ),
        ),
      ),
    ),
  );
}

/// Le texte n'est pas agrandi : les mesures de la maquette se vérifient.
bool mesures(WidgetTester t) =>
    MediaQuery.textScalerOf(t.element(find.byType(Navigator).first))
        .scale(10) ==
    10;

/// La croix d'une feuille longue.
final croix = find.byTooltip('Fermer');

/// La question au milieu de l'écran : la hauteur de la maquette.
void question(WidgetTester t, double haut) {
  if (!mesures(t)) return;
  final boite = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(Material),
  );
  expect(t.getSize(boite.first).height, haut);
}

/// La dernière feuille ouverte : sa croix (ou « Annuler ») en haut, aucun bouton
/// « Fermer » en bas, et la hauteur de la maquette.
void feuille(WidgetTester t, double haut, {bool annule = false}) {
  expect(croix, annule ? findsNothing : findsWidgets);
  expect(find.text('Annuler'), annule ? findsOneWidget : findsNothing);
  expect(find.text('Fermer'), findsNothing);
  if (mesures(t)) {
    expect(t.getSize(find.byType(BottomSheet).last).height, haut);
  }
}

/// La feuille des écrans secondaires : ses boutons sont en bas.
void feuilleBoutons(WidgetTester t, double haut) {
  if (mesures(t)) {
    expect(t.getSize(find.byType(BottomSheet).last).height, haut);
  }
}

/// Laisse le temps aux données, aux images et aux animations d'arriver.
Future<void> attends(WidgetTester t, [int dixiemes = 14]) async {
  await t.pump(const Duration(milliseconds: 100));
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      await precacheImage((e.widget as Image).image, e, onError: (_, __) {});
    }
  });
  for (var i = 0; i < dixiemes; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Aucun texte sous 12 points une fois dessiné, même rétréci pour tenir. Seule
/// exception : la légende dans l'image d'un badge, que l'écran redit à côté.
void _lisible(WidgetTester t, String nom) {
  for (final e in find.byType(RichText).evaluate()) {
    final o = e.renderObject! as RenderParagraph;
    if (o.text.toPlainText().trim().isEmpty ||
        e.findAncestorWidgetOfExactType<BadgeEmblem>() != null) {
      continue;
    }
    final taille = _plusPetit(o.text, 14);
    if (taille.isInfinite) continue;
    expect(
      o.textScaler.scale(taille) * o.getTransformTo(null).getMaxScaleOnAxis(),
      greaterThanOrEqualTo(12),
      reason: '$nom : « ${o.text.toPlainText()} » est trop petit',
    );
  }
}

/// La plus petite taille d'un texte ; un morceau sans taille à lui prend celle
/// du morceau qui le contient.
double _plusPetit(InlineSpan s, double dessus) {
  if (s is! TextSpan) return double.infinity;
  final ici = s.style?.fontSize ?? dessus;
  return [
    if ((s.text ?? '').trim().isNotEmpty) ici,
    for (final e in s.children ?? const <InlineSpan>[]) _plusPetit(e, ici),
  ].fold(double.infinity, min);
}

/// Rien ne déborde. Avec SORTIE, enregistre [nom].png, deux fois plus fin que
/// l'écran.
Future<void> photo(WidgetTester t, String nom) async {
  await t.pump();
  expect(t.takeException(), isNull, reason: nom);
  _lisible(t, nom);
  final sortie = _sortie;
  if (sortie == null) return;
  if (_env['RELEVE'] != null) {
    // Toute la page d'un coup, aussi haute que le relevé de la maquette.
    final avant = t.view.physicalSize;
    t.view.physicalSize = Size(avant.width, 3000 * 2);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    Directory(sortie).createSync(recursive: true);
    File('$sortie/$nom.json').writeAsStringSync(releve(find.byKey(_cle)));
    t.view.physicalSize = avant;
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    t.takeException();
    return;
  }
  final b = t.renderObject<RenderRepaintBoundary>(find.byKey(_cle));
  await t.runAsync(() async {
    final image = await b.toImage(pixelRatio: 2);
    final o = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(sortie).createSync(recursive: true);
    File('$sortie/$nom.png').writeAsBytesSync(o!.buffer.asUint8List());
  });
}
