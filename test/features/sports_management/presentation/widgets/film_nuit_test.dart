import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_presentation.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/film_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';

MatchCompositionEntry _joueur(String nom, String poste, double x, double y) =>
    MatchCompositionEntry(
      participantId: nom,
      seasonPlayerId: nom,
      displayName: nom,
      isGoalkeeper: poste == 'GB',
      zone: poste.isEmpty
          ? MatchCompositionZone.bench
          : MatchCompositionZone.field,
      sortOrder: 0,
      availabilityStatus: 'present',
      convocationStatus: 'convoked',
      selectionStatus: 'starter',
      slotLabel: poste,
      x: x,
      y: y,
    );

final _onze = [
  _joueur('Yanis', 'GB', .5, .92),
  _joueur('Samba', 'DCG', .35, .75),
  _joueur('Driss', 'DCD', .65, .75),
  _joueur('Karim', 'MC', .5, .5),
  _joueur('Rayan', 'BU', .5, .14),
];

/// La vidéo de la compo.
const _photoCoach = 'coach/avatar_1.png';

void main() {
  tearDown(() => TerrainNuit.enFilm.value = false);

  Future<void> ouvre(
    WidgetTester t, {
    List<MatchCompositionEntry>? field,
    CompositionPresentationCoach? coach,
    bool calme = false,
  }) async {
    t.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final onze = field ?? _onze;
    final pose = CompositionLanding();
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: calme),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => ListView(
              padding: const EdgeInsets.all(10),
              children: [
                SizedBox(
                  height: 300,
                  child: TextButton(
                    onPressed: () => showCompositionPresentation(
                      context,
                      landing: pose,
                      data: CompositionPresentationData(
                        homeName: 'Étoile Sportive',
                        awayName: 'Olympique',
                        ownIsHome: true,
                        field: onze,
                        bench: [_joueur('Léo', '', 0, 0)],
                        coach: coach,
                        formationCode: '2-1-1',
                        kickoffAt: DateTime.utc(2027, 1, 3, 9),
                      ),
                    ),
                    child: const Text('Lancer'),
                  ),
                ),
                TerrainNuit(
                  equipe: EquipeNuit.lecture(onze),
                  terrainKey: pose.pitch,
                ),
                const SizedBox(height: 500),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.tap(find.text('Lancer'));
    await t.pump();
    await t.pump();
  }

  FilmNuitState film(WidgetTester t) => t.state(find.byType(FilmNuit));

  testWidgets('le coach a la photo du maillot porté, comme un joueur',
      (t) async {
    KitPhotos.setFromJson({
      'mode': 'per_kit',
      'photos': {
        'coach': {'orange': 'coach/avatar_other_2.jpg'},
      },
    });
    addTearDown(KitPhotos.reset);
    expect(
      KitPhotos.resolve(_photoCoach, slot: JerseyOption.orange),
      'coach/avatar_other_2.jpg',
    );
    await ouvre(
      t,
      coach: const CompositionPresentationCoach(
        id: 'c',
        name: 'Franck',
        photoUrl: _photoCoach,
      ),
    );
    film(t).arrete(film(t).moments['Coach']!);
    await t.pump();
    expect(
      t
          .widgetList<PlayerAvatar>(find.byType(PlayerAvatar))
          .map((a) => a.photoUrl),
      contains(_photoCoach),
    );
  });

  testWidgets('une ligne à la fois, puis la page reprend la main', (t) async {
    await ouvre(
      t,
      coach: const CompositionPresentationCoach(id: 'c', name: 'Franck'),
    );
    final m = film(t).moments;
    expect(m.keys, [
      'Affiche',
      'Gardien',
      'Défenseurs',
      'Milieu',
      'Attaquant',
      'Remplaçant',
      'Coach',
      'Dessus',
      'Fin',
      'Durée',
    ]);
    expect(TerrainNuit.enFilm.value, isTrue);

    film(t).arrete(m['Affiche']!);
    await t.pump();
    expect(find.text('Composition'), findsOneWidget);
    expect(find.text('Dimanche 3 janvier 2027'), findsOneWidget);
    expect(find.text('10h00'), findsOneWidget);

    film(t).arrete(m['Défenseurs']!);
    await t.pump();
    expect(find.text('Le onze de départ'), findsOneWidget);
    expect(find.text('Défenseurs'), findsOneWidget);
    expect(find.text('Gardien'), findsNothing);

    film(t).arrete(m['Durée']!);
    await t.pump();
    await t.pumpAndSettle();
    expect(find.byType(FilmNuit), findsNothing);
    expect(TerrainNuit.enFilm.value, isFalse);
  });

  testWidgets('à la fin, chacun est exactement à sa place sur la page', (
    t,
  ) async {
    await ouvre(t);
    final m = film(t).moments;
    film(t).arrete(.6);
    await t.pump();
    film(t).arrete(m['Durée']! - .0001);
    await t.pump();
    await t.pump();
    for (final j in _onze) {
      final deux = find.text(j.displayName);
      expect(deux, findsNWidgets(2), reason: j.displayName);
      final a = t.getCenter(deux.at(0)), b = t.getCenter(deux.at(1));
      expect((a - b).distance, lessThan(1), reason: j.displayName);
    }
  });

  testWidgets('« Passer » rend la page tout de suite', (t) async {
    await ouvre(t);
    // Pas de coach présent, pas d'écran « Coach ».
    expect(film(t).moments.keys, isNot(contains('Coach')));
    await t.pump(const Duration(milliseconds: 50));
    film(t).arrete(1.9);
    await t.pump();
    await t.tap(find.text('Passer'));
    await t.pumpAndSettle();
    expect(find.byType(FilmNuit), findsNothing);
    expect(TerrainNuit.enFilm.value, isFalse);
  });

  testWidgets('elle se joue seule jusqu’au bout', (t) async {
    await ouvre(t);
    for (var i = 0; i < 700 && t.any(find.byType(FilmNuit)); i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(FilmNuit), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('animations réduites, ou personne sur le terrain', (t) async {
    await ouvre(t, calme: true);
    for (final v in film(t).moments.values.toList()) {
      if (!t.any(find.byType(FilmNuit))) break;
      film(t).arrete(v);
      await t.pump();
      expect(t.takeException(), isNull);
    }
    await t.pumpAndSettle();
    await ouvre(t, field: const []);
    for (final v in film(t).moments.values.toList()) {
      film(t).arrete(v);
      await t.pump();
      expect(t.takeException(), isNull);
    }
    await t.pumpAndSettle();
  });
}
