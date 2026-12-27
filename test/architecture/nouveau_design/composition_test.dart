// L'onglet Compo, vu par le coach puis par un joueur, contre un adversaire puis
// entre nous, avec les données de la maquette
// (docs/refonte/valides/5-composition.html).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/internal_match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/internal_team_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/film_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'accueil_outils.dart';
import 'effectif_outils.dart';
import 'photo_outils.dart';

ClubKit _kit(
        JerseyOption place, String nom, int corps, int bord, int gardien) =>
    ClubKit(
      slot: place,
      label: nom,
      body: Color(corps),
      trim: Color(bord),
      goalkeeperBody: Color(gardien),
      goalkeeperTrim: const Color(0xFF1D2622),
      enabled: true,
    );

const _joueurs = [
  'Driss',
  'Thomas Ra.',
  'Thomas Pe.',
  'Pierre-Emmanuel',
  'Margaux',
  'Baptiste',
  'Samba',
  'Aurélien',
  'Tiago',
  'Gaël',
  'Corentin',
  'Rayan',
  'Nassim',
  'Hugo',
  'Yanis',
];
const _onze = 'GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|'
    'DD:Thomas Ra.|MDG:Aurélien|MDD:Nassim|MOC:Tiago|AG:Gaël|BU:Corentin|'
    'AD:Hugo';
const _banc = ['Driss', 'Thomas Pe.', 'Baptiste', 'Rayan'];
const _fois = {
  'Driss': 2,
  'Thomas Pe.': 3,
  'Baptiste': 1,
  'Rayan': 2,
  'Hugo': 1,
  'Nassim': 2,
  'Gaël': 1,
};

/// Le poste habituel de chacun range les joueurs d'un match entre nous.
const _postes = {
  'Thomas Ra.': 'DD',
  'Pierre-Emmanuel': 'DCD',
  'Margaux': 'DG',
  'Samba': 'DCG',
  'Driss': 'MC',
  'Thomas Pe.': 'MC',
  'Baptiste': 'MC',
  'Aurélien': 'MDG',
  'Tiago': 'MOC',
  'Nassim': 'MDD',
  'Gaël': 'AG',
  'Corentin': 'BU',
  'Rayan': 'BU',
  'Hugo': 'AD',
};
const _rouges = [
  'Driss',
  'Thomas Ra.',
  'Thomas Pe.',
  'Pierre-Emmanuel',
  'Samba',
  'Gaël',
  'Yanis',
];
const _blancs = [
  'Margaux',
  'Baptiste',
  'Aurélien',
  'Tiago',
  'Corentin',
  'Rayan',
  'Nassim',
  'Hugo',
];

/// « GB:Yanis|DG:Maximilien… », puis le banc.
MatchComposition _compo(
  String dispositif,
  String onze,
  List<String> banc, {
  bool publiee = true,
}) {
  final places = {
    for (final p in formationForCode(dispositif).slots) p.label: p.position,
  };
  MatchCompositionEntry un(String nom, int rang, [String? poste]) =>
      MatchCompositionEntry(
        participantId: nom,
        seasonPlayerId: 'sp-$nom',
        displayName: nom,
        isGoalkeeper: poste == 'GB',
        zone: poste == null
            ? MatchCompositionZone.bench
            : MatchCompositionZone.field,
        x: places[poste]?.dx,
        y: places[poste]?.dy,
        slotLabel: poste,
        sortOrder: rang,
        availabilityStatus: 'available',
        convocationStatus: 'convoked',
        selectionStatus: poste == null ? 'substitute' : 'starter',
      );
  return MatchComposition(
    matchId: 'm',
    formationCode: dispositif,
    status: publiee ? 'published' : 'draft',
    version: publiee ? 1 : 0,
    hasUnpublishedChanges: !publiee,
    squadSizeExceptionApproved: false,
    entries: [
      for (final (i, p) in onze.split('|').indexed)
        un(p.split(':').last, i, p.split(':').first),
      for (final (i, n) in banc.indexed) un(n, 11 + i),
    ],
  );
}

/// Le match entre nous. [un] et [deux] : les deux équipes. [places] : chacun à
/// son poste, « DCG:Samba|… » pour chaque équipe, et tout est en ligne.
InternalMatchComposition _entreNous({
  List<String> un = const [],
  List<String> deux = const [],
  String nom = 'Les Rouges',
  (String, String)? places,
}) {
  final postes = <String, (String, Offset)>{
    if (places case (final a, final b))
      for (final (equipe, taille) in [(a, 7), (b, 8)])
        for (final p in equipe.split('|'))
          p.split(':').last: (
            p.split(':').first,
            internalDefaultFormations[taille]!
                .slots
                .firstWhere((s) => s.label == p.split(':').first)
                .position,
          ),
  };
  return InternalMatchComposition(
    matchId: 'm',
    team1Name: nom,
    team2Name: 'Les Blancs',
    team1JerseyId: JerseyOption.france.id,
    team2JerseyId: JerseyOption.orange.id,
    team1FormationCode: places == null ? null : '2-3-1',
    team2FormationCode: places == null ? null : '3-3-1',
    online: places != null,
    entries: [
      for (final n in _joueurs)
        InternalCompositionEntry(
          participantId: n,
          seasonPlayerId: 'sp-$n',
          displayName: n,
          isGuest: false,
          isGoalkeeper: n == 'Yanis',
          teamNo: un.contains(n)
              ? 1
              : deux.contains(n)
                  ? 2
                  : null,
          zone: postes[n] == null ? 'available' : 'field',
          slotLabel: postes[n]?.$1,
          x: postes[n]?.$2.dx,
          y: postes[n]?.$2.dy,
        ),
    ],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'composition_video_seen.m': true});
    ClubKits.setFromJson([
      for (final (place, nom, corps, bord, gardien) in const [
        (JerseyOption.france, 'Domicile', 0xFFE01B36, 0xFFFFFFFF, 0xFFFFC21F),
        (JerseyOption.orange, 'Extérieur', 0xFFFFFFFF, 0xFFE01B36, 0xFF7B4BD6),
        (JerseyOption.blue, 'Rayures', 0xFF1A4AC0, 0xFFFFFFFF, 0xFFFFC21F),
      ])
        _kit(place, nom, corps, bord, gardien).toJson(),
    ]);
  });
  tearDown(() => ClubKits.setFromJson(null));

  Future<void> ouvre(
    WidgetTester t, {
    bool admin = true,
    MatchComposition? compo,
    InternalMatchComposition? entreNous,
    List<String> joueurs = _joueurs,
    Map<String, int> fois = _fois,
    Set<String> derniers = const {'Hugo', 'Nassim'},
    String autre = 'FC Pont-Merlan',
    double hauteur = 845,
    Duration avant = const Duration(hours: 22),
  }) async {
    telephone(t, hauteur);
    final quand = ClubTime.fromWallClock(
      entreNous == null ? DateTime(2027, 1, 3, 10) : DateTime(2027, 1, 6, 20),
    );
    onEst(quand.subtract(avant));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      appli(
        const SizedBox(),
        reglages: reglagesAccueil(
          ListeDesMatchs([
            unMatch(
              'm',
              quand.difference(ServerClock.now()),
              autre,
              journee: entreNous == null ? 11 : null,
              type: entreNous == null ? 'championnat' : 'entre_nous',
              maillot: JerseyOption.france.id,
            ),
          ]),
          repond: true,
          meteo: false,
          admin: admin,
          effectif: UnEffectif(
            convoques: ['Franck', ...joueurs],
            coach: 'Franck',
            gardien: 'Yanis',
            absents: const ['Sofiane', 'Abdoulaye'],
            sansReponse: const ['Moussa', 'Élodie', 'Quentin'],
            limite: 16,
          )
            ..quand = quand
            ..autre = autre
            ..type = entreNous == null ? 'championnat' : 'entre_nous',
          compo: UneCompo(
            compo,
            FinishedBenchHistory(counts: fois, benchedLastTime: derniers),
          ),
          entreNous: UneCompoEntreNous(entreNous),
          postes: _postes,
        ),
        routeur: pageDuMatch('m', 'composition'),
      ),
    );
    await attends(t);
  }

  Future<void> touche(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pump();
    await t.tap(f.first, warnIfMissed: false);
    await attends(t);
  }

  /// La place libre [poste] du terrain, ou le joueur qui l'occupe.
  Finder place(String poste) => find.descendant(
        of: find.byType(TerrainNuit),
        matching: find.text(poste),
      );

  photographie('Le terrain est vide', (t) async {
    await ouvre(t);
    expect(find.text('Simuler une composition'), findsOneWidget);
    await photo(t, 'compo-vide');
    // Une place touchée : les remplaçants montent, le terrain reste visible.
    await touche(t, place('GB'));
    expect(find.text('Qui joue gardien\u00A0?'), findsOneWidget);
    await photo(t, 'compo-place');
    await t.tap(croix.last);
    await attends(t);
    // Les dispositifs : la liste s'ouvre sur celui de l'équipe.
    await touche(t, find.text('Dispositif'));
    await photo(t, 'compo-dispositif');
    // Longue : elle monte jusqu'à 44 points du haut de l'écran.
    feuille(t, 845 - 44);
    await t.tap(croix.last);
    await attends(t);
    // Simulée, elle peut être publiée.
    await touche(t, find.text('Simuler une composition'));
    await attends(t, 40);
    await touche(t, find.text('Enregistrer'));
    await photo(t, 'compo-publie');
    question(t, 188);
  });

  photographie('L’équipe est placée', (t) async {
    await ouvre(t, compo: _compo('4-2-1-3', _onze, _banc));
    // Enregistrée, elle est déjà publiée : on la rouvre.
    await touche(t, find.text('Modifier la composition'));
    await photo(t, 'compo-prete');
    await touche(t, place('Yanis'));
    expect(find.text('Touche celui qui prend sa place.'), findsOneWidget);
    await photo(t, 'compo-choisi');
    await t.tap(croix.last);
    await attends(t);
    await touche(t, find.text('Simuler une composition'));
    await photo(t, 'compo-simule');
    question(t, 188);
  });

  photographie('La compo est publiée', (t) async {
    await ouvre(t, compo: _compo('4-2-1-3', _onze, _banc));
    expect(find.text('Composition publiée'), findsOneWidget);
    await photo(t, 'compo-publiee');
  });

  photographie('Un quart d’heure avant le match', (t) async {
    await ouvre(
      t,
      compo: _compo('4-2-1-3', _onze, _banc),
      avant: const Duration(minutes: 10),
    );
    expect(find.text('Modifier la composition'), findsNothing);
    expect(find.text('Ouvrir le Live'), findsOneWidget);
    await photo(t, 'compo-verrou');
  });

  photographie('Vue par un joueur', (t) async {
    await ouvre(t, admin: false, compo: _compo('4-2-1-3', _onze, _banc));
    expect(find.text('Modifier la composition'), findsNothing);
    await photo(t, 'compo-joueur');
  });

  photographie('La vidéo de la compo', (t) async {
    // À la première visite, elle se lance toute seule.
    SharedPreferences.setMockInitialValues({});
    await ouvre(t, admin: false, compo: _compo('4-2-1-3', _onze, _banc));
    expect(find.byType(FilmNuit), findsOneWidget);
    final film = t.state<FilmNuitState>(find.byType(FilmNuit));
    film.arrete(film.moments['Affiche']!);
    await t.pump();
    await t.pump();
    await photo(t, 'compo-video');
    await t.pumpWidget(const SizedBox());
  });

  photographie('Pas encore publiée', (t) async {
    await ouvre(t, admin: false);
    expect(find.text('Composition non publiée.'), findsOneWidget);
    await photo(t, 'compo-rien');
  });

  photographie('Cinq au milieu, prénoms longs', (t) async {
    ClubIdentity.set(
      name: 'Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes',
      shortName: 'Valbrume',
    );
    const banc = [
      'Anne-Charlotte',
      'Thomas Ra.',
      'Emmanuelle',
      'Jean-Baptiste',
    ];
    const onze = 'GB:Yanis|DG:Maximilien|DCG:Jean-Christophe|'
        'DCD:Pierre-Emmanuel|DD:Barthélemy|MG:Marie-Antoinette|MCG:Alexandre|'
        'MC:Christopher|MCD:Abdoulaye|MD:Guillaume|BU:Constantin';
    for (final (h, suite) in [(845.0, ''), (1500.0, '-long')]) {
      await ouvre(
        t,
        hauteur: h,
        autre: 'Association Sportive et Culturelle du '
            'Pont-Merlan-sur-Valbrume',
        joueurs: [
          for (final p in onze.split('|')) p.split(':').last,
          ...banc,
        ],
        compo: _compo('4-5-1', onze, banc),
        fois: const {
          'Maximilien': 12,
          'Jean-Christophe': 4,
          'Barthélemy': 1,
          'Marie-Antoinette': 2,
          'Alexandre': 11,
          'Pierre-Emmanuel': 3,
          'Abdoulaye': 2,
          'Guillaume': 5,
          'Christopher': 1,
          'Anne-Charlotte': 6,
          'Constantin': 1,
          'Emmanuelle': 3,
          'Jean-Baptiste': 10,
        },
        derniers: const {
          'Jean-Christophe',
          'Alexandre',
          'Guillaume',
          'Emmanuelle',
        },
      );
      await touche(t, find.text('Modifier la composition'));
      expect(find.text('Enregistrer'), findsOneWidget);
      await photo(t, 'compo-longs$suite');
    }
  });

  photographie('Entre nous, partager les joueurs', (t) async {
    await ouvre(t, entreNous: _entreNous());
    expect(find.text('Touche un joueur, puis son équipe.'), findsOneWidget);
    await photo(t, 'compo-partager');
    await touche(t, find.text('Thomas Ra.'));
    expect(find.text('Équipe de Thomas Ra.'), findsOneWidget);
    await photo(t, 'compo-vers-libre');
  });

  photographie('Entre nous, tout le monde est réparti', (t) async {
    await ouvre(t, entreNous: _entreNous(un: _rouges, deux: _blancs));
    expect(find.text('Tous les joueurs sont répartis.'), findsOneWidget);
    await photo(t, 'compo-partages');
    await touche(t, find.text('Driss'));
    await photo(t, 'compo-vers-equipe');
    await touche(t, find.text('Driss'));
    await touche(t, find.text('Changer le maillot'));
    expect(find.text('Porté par Les Blancs · échanger'), findsOneWidget);
    await photo(t, 'compo-maillot');
    feuille(t, 298);
    await t.tap(croix.last);
    await attends(t);
    await touche(t, find.text('Réinitialiser'));
    await photo(t, 'compo-zero');
    question(t, 209);
    await touche(t, find.text('Annuler'));
    // Puis on les place.
    await touche(t, find.bySemanticsLabel(RegExp('Sur terrain')));
    await photo(t, 'compo-terrain');
  });

  photographie('Entre nous, vu par un joueur', (t) async {
    await ouvre(
      t,
      admin: false,
      entreNous: _entreNous(
        un: _rouges,
        deux: _blancs,
        places: (
          'GB:Yanis|DCG:Samba|DCD:Thomas Ra.|MCG:Driss|MC:Pierre-Emmanuel|'
              'MCD:Thomas Pe.|BU:Gaël',
          'GB:Hugo|DCG:Margaux|DC:Aurélien|DCD:Nassim|MCG:Tiago|MC:Baptiste|'
              'MCD:Rayan|BU:Corentin',
        ),
      ),
    );
    await photo(t, 'compo-nousj');
    // Rien n'est en ligne tant que les deux terrains ne sont pas complets.
    await ouvre(
      t,
      admin: false,
      entreNous: _entreNous(un: _rouges, deux: _blancs),
    );
    expect(
      find.text('Les compositions ne sont pas encore en ligne.'),
      findsOneWidget,
    );
    await photo(t, 'compo-nousrien');
  });

  photographie('Entre nous, noms d’équipe longs', (t) async {
    for (final (h, suite) in [(845.0, ''), (1500.0, '-long')]) {
      await ouvre(
        t,
        hauteur: h,
        entreNous: _entreNous(
          un: _rouges,
          deux: _blancs,
          nom: 'Les Anciens de Saint-Valbrume-en-Montco',
        ),
      );
      await photo(t, 'compo-nouslong$suite');
    }
    if (!nouveau) return;
    // Le nom d'équipe : mêmes mesures que sur la maquette.
    final nom = find.text('Les Blancs');
    final cadre = find.ancestor(
      of: nom,
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color == NuitCouleurs.sol,
      ),
    );
    expect(t.getTopLeft(nom) - t.getTopLeft(cadre), const Offset(12, 13));
    if (MediaQuery.textScalerOf(t.element(nom)).scale(10) > 10) return;
    expect(t.getSize(cadre).height, 64);
    final crayon = find.byIcon(NuitIcones.crayon).last;
    expect(t.getSize(crayon), const Size(24, 24));
    expect(t.getTopRight(cadre).dx - t.getTopRight(crayon).dx, 7);
    // Toucher le bas du cadre suffit pour écrire.
    await t.tapAt(t.getBottomLeft(cadre) + const Offset(60, -6));
    await attends(t);
    expect(t.testTextInput.isVisible, isTrue);
  });
}
