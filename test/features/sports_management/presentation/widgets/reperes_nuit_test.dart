// Les ballons, les chaussures et la couronne posés à côté des joueurs : comment
// ils tombent. Les hauteurs sont celles de la maquette.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/couronne.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';

MatchCompositionEntry _joueur(
  String nom, {
  int buts = 0,
  int passes = 0,
  bool couronne = false,
}) =>
    MatchCompositionEntry(
      participantId: nom,
      seasonPlayerId: nom,
      displayName: nom,
      isGuest: false,
      isGoalkeeper: false,
      zone: MatchCompositionZone.field,
      x: .5,
      y: .5,
      sortOrder: 0,
      availabilityStatus: 'available',
      convocationStatus: 'convoked',
      selectionStatus: 'starter',
    ).copyWith(goals: buts, assists: passes, isMotm: couronne);

Finder _dessin(String repere) => find.descendant(
      of: find.byKey(ValueKey(repere)),
      matching: find.byWidgetPredicate((w) => w is DessinNuit || w is Couronne),
    );

/// Sa hauteur sur l'écran, et à quel point on le voit.
(double, double) _ou(WidgetTester t, String repere) {
  final dessin = _dessin(repere);
  final voiles = find.ancestor(
    of: dessin,
    matching: find.descendant(
      of: find.byKey(ValueKey(repere)),
      matching: find.byType(Opacity),
    ),
  );
  return (
    t.getCenter(dessin).dy,
    voiles.evaluate().isEmpty ? 1 : t.widget<Opacity>(voiles.first).opacity,
  );
}

void main() {
  Future<void> pose(
    WidgetTester t,
    MatchCompositionEntry joueur, {
    ScrollController? page,
  }) async {
    t.view.physicalSize = const Size(393, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            controller: page,
            children: [
              TerrainNuit(equipe: EquipeNuit.lecture([joueur])),
              const SizedBox(height: 3000),
            ],
          ),
        ),
      ),
    );
  }

  /// Où est le repère, tous les [ms], jusqu'au repos.
  Future<List<(double, double)>> chute(
    WidgetTester t,
    String repere,
    List<int> ms,
  ) async {
    final vus = <(double, double)>[];
    var avant = 0;
    for (final m in ms) {
      await t.pump(Duration(milliseconds: m - avant));
      avant = m;
      vus.add(_ou(t, repere));
    }
    await t.pump(const Duration(seconds: 2));
    final (repos, _) = _ou(t, repere);
    return [for (final (y, o) in vus) (y - repos, o)];
  }

  testWidgets('un but vient d’être marqué : le ballon tombe et rebondit',
      (t) async {
    await pose(t, _joueur('Hugo'));
    expect(_dessin('buts-Hugo'), findsNothing);
    await pose(t, _joueur('Hugo', buts: 1));
    final [(haut, cache), (milieu, vu), (fin, _)] =
        await chute(t, 'buts-Hugo', [0, 450, 900]);
    expect(haut, moreOrLessEquals(-46));
    expect(cache, 0);
    expect(milieu, moreOrLessEquals(-13, epsilon: .1));
    expect(vu, 1);
    expect(fin, moreOrLessEquals(0));
  });

  testWidgets('en touchant l’herbe il s’écrase, sans passer dessous',
      (t) async {
    await pose(t, _joueur('Hugo'));
    await pose(t, _joueur('Hugo', buts: 1));
    var ecrase = 0;
    final hauteurs = <double>[];
    for (var ms = 0; ms <= 900; ms += 30) {
      final r = t.getRect(_dessin('buts-Hugo'));
      if (r.width > r.height * 1.1) ecrase++;
      hauteurs.add(r.center.dy);
      await t.pump(const Duration(milliseconds: 30));
    }
    final repos = t.getCenter(_dessin('buts-Hugo')).dy;
    expect(ecrase, greaterThan(2));
    expect(hauteurs.every((y) => y <= repos + .01), isTrue);
  });

  testWidgets('une passe de plus : la chaussure rebondit, pas le ballon',
      (t) async {
    await pose(t, _joueur('Hugo', buts: 1, passes: 1));
    await pose(t, _joueur('Hugo', buts: 1, passes: 2));
    final (ballon, vu) = _ou(t, 'buts-Hugo');
    final [(haut, cache)] = await chute(t, 'passes-Hugo', [0]);
    expect(haut, moreOrLessEquals(-46));
    expect(cache, 0);
    expect((ballon, vu), (_ou(t, 'buts-Hugo').$1, 1));
    expect(find.text('2'), findsWidgets);
  });

  testWidgets('ce qui était déjà là à l’ouverture ne bouge pas', (t) async {
    await pose(t, _joueur('Hugo', buts: 2, passes: 1));
    for (final repere in ['buts-Hugo', 'passes-Hugo']) {
      final [(depart, vu)] = await chute(t, repere, [0]);
      expect((depart, vu), (0, 1));
    }
  });

  testWidgets('moins d’animations : rien ne tombe', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pose(t, _joueur('Hugo'));
    await pose(t, _joueur('Hugo', buts: 1, couronne: true));
    for (final repere in ['buts-Hugo', 'couronne-Hugo']) {
      final [(depart, vu)] = await chute(t, repere, [0]);
      expect((depart, vu), (0, 1));
    }
  });

  testWidgets('la couronne tombe, rebondit une fois et se pose', (t) async {
    await pose(t, _joueur('Hugo', couronne: true));
    final [(haut, cache), (milieu, vu), (fin, _)] =
        await chute(t, 'couronne-Hugo', [0, 410, 820]);
    expect(haut, moreOrLessEquals(-40));
    expect(cache, 0);
    // À la moitié, elle remonte vers ses neuf points.
    expect(milieu, moreOrLessEquals(-6.75, epsilon: .1));
    expect(vu, 1);
    expect(fin, moreOrLessEquals(0));
  });

  testWidgets('la couronne ne retombe pas quand on remonte la page', (t) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    await pose(t, _joueur('Hugo', couronne: true), page: page);
    await t.pump(const Duration(seconds: 1));
    final (repos, _) = _ou(t, 'couronne-Hugo');
    page.jumpTo(2500);
    await t.pump();
    page.jumpTo(0);
    await t.pump();
    expect(_ou(t, 'couronne-Hugo'), (repos, 1));
  });

  testWidgets('la couronne est posée sur la photo comme au cadrage', (t) async {
    await pose(t, _joueur('Hugo', couronne: true));
    await t.pump(const Duration(seconds: 3));
    final photo = t.getRect(find.byType(PlayerAvatar).first);
    final attendue = Couronne.surPhoto(photo.width).shift(photo.topLeft);
    final vue = t.getRect(find.byType(Couronne).first);
    expect(vue.bottom, moreOrLessEquals(attendue.bottom, epsilon: .6));
    expect(vue.center.dx, moreOrLessEquals(attendue.center.dx, epsilon: .6));
    expect(vue.width, moreOrLessEquals(attendue.width, epsilon: .6));
  });
}
