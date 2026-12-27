// L'onglet Compo vu par le coach, avec les données de la maquette
// (docs/refonte/valides/5-composition.html).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/sports_management/data/internal_match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/player_identity_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/internal_match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/admin_squad_plan_page.dart';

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

final _match = ClubTime.fromWallClock(DateTime(2027, 1, 3, 10));

/// « GB:Yanis|DG:Maximilien… », puis le banc.
MatchComposition _compo(String dispositif, String onze, List<String> banc) {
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
    status: 'draft',
    version: 1,
    hasUnpublishedChanges: true,
    squadSizeExceptionApproved: false,
    entries: [
      for (final (i, p) in onze.split('|').indexed)
        un(p.split(':').last, i, p.split(':').first),
      for (final (i, n) in banc.indexed) un(n, 11 + i),
    ],
  );
}

void main() {
  setUp(
    () => ClubKits.setFromJson([
      _kit(
        JerseyOption.france,
        'Domicile',
        0xFFE01B36,
        0xFFFFFFFF,
        0xFFFFC21F,
      ).toJson(),
      _kit(
        JerseyOption.orange,
        'Extérieur',
        0xFFFFFFFF,
        0xFFE01B36,
        0xFF7B4BD6,
      ).toJson(),
    ]),
  );
  tearDown(() => ClubKits.setFromJson(null));

  Future<void> ouvre(
    WidgetTester t, {
    required List<String> joueurs,
    MatchComposition? compo,
    InternalMatchComposition? entreNous,
    Map<String, int> fois = const {},
    Set<String> derniers = const {},
    String autre = 'FC Pont-Merlan',
    double hauteur = 845,
  }) async {
    telephone(t, hauteur);
    onEst(ClubTime.fromWallClock(DateTime(2027, 1, 2, 12)));
    final quand = entreNous == null
        ? _match
        : ClubTime.fromWallClock(DateTime(2027, 1, 6, 20));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      appli(
        AdminSquadPlanPage(
          key: UniqueKey(),
          initialMatchId: 'm',
          initialStep: 'composition',
          showPredictionStep: entreNous == null,
        ),
        onglet: 1,
        reglages: [
          sportWaitlistRepositoryProvider.overrideWithValue(
            UnEffectif(convoques: joueurs, gardien: 'Yanis', limite: 16)
              ..quand = _match,
          ),
          matchCompositionRepositoryProvider.overrideWithValue(
            UneCompo(
              compo,
              FinishedBenchHistory(counts: fois, benchedLastTime: derniers),
            ),
          ),
          internalMatchCompositionRepositoryProvider
              .overrideWithValue(UneCompoEntreNous(entreNous)),
          playerPositionArchiveProvider.overrideWith((ref) async => const {}),
          matchKitSnapshotProvider.overrideWith((ref, id) async => null),
          upcomingMatchFixtureProvider.overrideWith(
            (ref, _) async => UpcomingMatchFixtureData(
              status: 'a_venir',
              location: 'domicile',
              opponentName: autre,
              kickoffAt: quand,
              matchType: entreNous == null ? 'championnat' : 'entre_nous',
              championshipRound: entreNous == null ? 11 : null,
              address: tilleuls,
            ),
          ),
          matchInfoProvider.overrideWith(
            (ref, _) async => MatchInfo(
              kickoffAt: quand,
              address: tilleuls,
              lastEncounters: const [],
              championshipRound: entreNous == null ? 11 : null,
              matchType: entreNous == null ? 'championnat' : 'entre_nous',
              jerseyNote: JerseyOption.france.id,
            ),
          ),
        ],
      ),
    );
    await attends(t);
  }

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
      // Enregistrée, elle est déjà publiée : on la rouvre.
      await t.ensureVisible(find.text('Modifier la composition'));
      await t.tap(find.text('Modifier la composition'));
      await attends(t);
      expect(find.text('Enregistrer'), findsOneWidget);
      await photo(t, 'compo-longs$suite');
    }
  });

  photographie('Entre nous, noms d’équipe longs', (t) async {
    const un = [
      'Driss',
      'Thomas Ra.',
      'Thomas Pe.',
      'Pierre-Emmanuel',
      'Samba',
      'Gaël',
      'Yanis',
    ];
    const deux = [
      'Margaux',
      'Baptiste',
      'Aurélien',
      'Tiago',
      'Corentin',
      'Rayan',
      'Nassim',
      'Hugo',
    ];
    for (final (h, suite) in [(845.0, ''), (1500.0, '-long')]) {
      await ouvre(
        t,
        hauteur: h,
        joueurs: [...un, ...deux],
        entreNous: InternalMatchComposition(
          matchId: 'm',
          team1Name: 'Les Anciens de Saint-Valbrume-en-Montco',
          team2Name: 'Équipe 2',
          team1JerseyId: JerseyOption.france.id,
          team2JerseyId: JerseyOption.orange.id,
          entries: [
            for (final (equipe, noms) in [(1, un), (2, deux)])
              for (final n in noms)
                InternalCompositionEntry(
                  participantId: n,
                  seasonPlayerId: 'sp-$n',
                  displayName: n,
                  isGuest: false,
                  isGoalkeeper: n == 'Yanis',
                  teamNo: equipe,
                ),
          ],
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
