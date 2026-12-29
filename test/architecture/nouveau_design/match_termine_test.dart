// La page d'un match terminé et le vote de l'Homme du match, avec les données
// des maquettes (docs/refonte/valides/4-compte-rendu.html et
// docs/refonte/ecrans/pronos-vote).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/match_detail_header_card.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/historical_match_detail_repository.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/historical_match_detail_page.dart';
import 'package:petit_filet/features/matches/presentation/match_details_page.dart';
import 'package:petit_filet/features/matches/presentation/widgets/completed_match_composition_card.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_termine_nuit.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/motm_vote_sheet.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/reperes_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';

import 'accueil_outils.dart';
import 'photo_outils.dart';

const _id = 'm11';
const _onze = 'GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|DD:Thomas Ra.|'
    'MDG:Aurélien|MDD:Nassim|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Hugo';
const _banc = ['Driss', 'Thomas Pe.', 'Baptiste', 'Rayan'];
const _pronos = [
  ('Nassim', 3, 1, 180),
  ('Tiago', 3, 1, 180),
  ('Corentin', 2, 1, 135),
  ('Hugo', 4, 2, 135),
  ('Margaux', 2, 0, 135),
  ('Franck', 1, 0, 90),
  ('Samba', 4, 0, 90),
  ('Baptiste', 2, 2, 0),
  ('Driss', 1, 2, 0),
  ('Yanis', 1, 1, 0),
];

typedef _But = ({int min, bool nous, String? de, String? passe, bool csc});

/// Un but pour nous. [csc] : l'adversaire l'a mis contre lui.
_But _but(int min, {String? de, String? passe, bool csc = false}) =>
    (min: min, nous: true, de: de, passe: passe, csc: csc);

/// Un but de l'adversaire. [csc] : on l'a mis contre nous.
_But _contre(int min, {bool csc = false}) =>
    (min: min, nous: false, de: null, passe: null, csc: csc);

final _buts = [
  _but(8, de: 'Corentin', passe: 'Tiago'),
  _contre(19),
  _but(31, de: 'Gaël'),
  _but(74, de: 'Rayan', passe: 'Corentin'),
];

const _voix = [
  ('Corentin', 6),
  ('Gaël', 4),
  ('Tiago', 2),
  ('Yanis', 2),
  ('Rayan', 1),
];

/// Ceux pour qui on peut voter : nom, buts, passes.
const _candidats = [
  ('Corentin', 1, 1),
  ('Gaël', 1, 0),
  ('Tiago', 0, 1),
  ('Yanis', 0, 0),
  ('Rayan', 1, 0),
  ('Hugo', 0, 0),
  ('Aurélien', 0, 0),
  ('Nassim', 0, 0),
  ('Margaux', 0, 0),
  ('Samba', 0, 0),
  ('Pierre-Emmanuel', 0, 0),
  ('Thomas Ra.', 0, 0),
  ('Thomas Pe.', 0, 0),
];

class _Urne implements SportMotmVoteRepository {
  final voix = <String>[];

  @override
  Future<void> castVote({
    required String matchId,
    required String candidateParticipantId,
  }) async =>
      voix.add(candidateParticipantId);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth extends StateNotifier<AuthState> implements AuthController {
  _Auth()
      : super(
          const AuthState(
            isLoading: false,
            isAuthenticated: true,
            hasSession: true,
            profile: AuthProfile(
              id: 'Nassim',
              username: 'nassim',
              firstName: 'Nassim',
              lastName: 'X',
              role: AuthRole.pronostiqueur,
              isGoalkeeper: false,
              isActive: true,
              mustChangePassword: false,
              contactEmail: null,
            ),
          ),
        );

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  setUp(
    () => ClubKits.setFromJson([
      const ClubKit(
        slot: JerseyOption.france,
        label: 'Domicile',
        body: Color(0xFFE01B36),
        trim: Color(0xFFFFFFFF),
        goalkeeperBody: Color(0xFFFFC21F),
        goalkeeperTrim: Color(0xFF1D2622),
        enabled: true,
      ).toJson(),
    ]),
  );
  tearDown(() => ClubKits.setFromJson(null));

  Future<void> ouvre(
    WidgetTester t, {
    String autre = 'FC Pont-Merlan',
    String adresse = tilleuls,
    bool chezNous = true,
    int nous = 3,
    int eux = 1,
    String systeme = '4-2-1-3',
    String onze = _onze,
    List<String> banc = _banc,
    List<_But>? buts,
    List<(String, int, int, int)> pronos = _pronos,
    bool aVote = false,
    List<(String, int)>? voix,
    String? vote,
    bool present = true,
    _Urne? urne,
    bool admin = false,
    double hauteur = 845,
  }) async {
    final quand = ClubTime.fromWallClock(DateTime(2027, 1, 3, 10));
    onEst(quand.add(const Duration(hours: 5)));
    final faits = buts ?? _buts;
    final places = formationForCode(systeme).slots;
    final terrain = [
      for (final p in onze.split('|'))
        (
          p.split(':')[1],
          places.firstWhere((s) => s.label == p.split(':')[0]).position,
        ),
    ];
    Map<String, dynamic> joueur(int i, String nom, Offset? ou) => {
          'participant_id': nom,
          'season_player_id': 'sp-$nom',
          'display_name': nom,
          'is_goalkeeper': nom == 'Yanis',
          'zone': ou == null ? 'bench' : 'field',
          'x': ou?.dx,
          'y': ou?.dy,
          'sort_order': i,
          'goals': faits.where((b) => b.de == nom).length,
          'assists': faits.where((b) => b.passe == nom).length,
          'is_motm': voix?.first.$1 == nom,
        };
    telephone(t, hauteur);
    await t.pumpWidget(
      appli(
        const MatchDetailsPage(matchId: _id),
        onglet: 1,
        reglages: [
          authControllerProvider.overrideWith((ref) => _Auth()),
          isAdminViewProvider.overrideWithValue(admin),
          clubModulesProvider
              .overrideWith((ref) async => const ClubModules.allEnabled()),
          sportsManagementEnabledProvider.overrideWithValue(true),
          onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
          matchCoreProvider.overrideWith((ref, id) async => null),
          matchKitSnapshotProvider.overrideWith((ref, id) async => null),
          avatarsDuMatchProvider.overrideWith((ref, id) async => const {}),
          matchDetailsProvider.overrideWith(
            (ref, id) async => MatchDetailsData(
              matchId: id,
              opponentId: 'o',
              opponentName: autre,
              isInternal: false,
              kickoffAt: quand,
              status: 'termine',
              resultValidatedAt: quand.add(const Duration(hours: 3)),
              location: chezNous ? 'domicile' : 'exterieur',
              address: adresse,
              matchType: 'championnat',
              championshipRound: 11,
              scoreOwn: nous,
              scoreOpponent: eux,
              oddsWin: null,
              oddsDraw: null,
              oddsLoss: null,
              predictionParticipantCount: pronos.length,
              headToHead: const [],
              predictions: [
                for (final (nom, a, b, points) in pronos)
                  MatchPredictionResult(
                    profileId: nom,
                    name: nom,
                    scoreOwn: a,
                    scoreOpponent: b,
                    points: points / 100,
                  ),
              ],
            ),
          ),
          publishedMatchCompositionProvider.overrideWith(
            (ref, id) async => MatchComposition.tryFromRpc({
              'match_id': id,
              'formation_code': systeme,
              'status': 'published',
              'version': 1,
              'entries': [
                for (final (i, (nom, ou)) in terrain.indexed)
                  joueur(i, nom, ou),
                for (final (i, nom) in banc.indexed) joueur(i, nom, null),
              ],
            }),
          ),
          matchGoalActionsProvider.overrideWith(
            (ref, id) async => [
              for (final (i, b) in faits.indexed)
                MatchGoalAction.fromJson(
                  {
                    'id': 'b$i',
                    'minute': b.min,
                    'team_side': b.nous ? 'as_grinta' : 'opponent',
                    'scorer_participant_id': b.de,
                    'scorer_name': b.de,
                    'assist_participant_id': b.passe,
                    'assist_name': b.passe,
                    'assist_kind': b.passe == null ? 'none' : 'player',
                    'is_own_goal': b.csc,
                    'source': 'live',
                  },
                  i,
                ),
            ],
          ),
          if (urne != null)
            sportMotmVoteRepositoryProvider.overrideWithValue(urne),
          sportMotmVoteProvider.overrideWith((ref, id) async {
            if (vote == 'panne') throw 'panne';
            return SportMotmVote.fromJson({
              'match_id': id,
              'state': vote ?? (voix == null ? 'open' : 'closed'),
              'closes_at': quand
                  .add(const Duration(hours: 24, minutes: 45))
                  .toIso8601String(),
              'can_vote': voix == null,
              'has_voted': aVote,
              'is_eligible_voter': present,
              'candidates': [
                for (final (nom, n) in voix ?? const <(String, int)>[])
                  {
                    'participant_id': nom,
                    'display_name': nom,
                    'votes_count': n,
                    'is_winner': nom == voix!.first.$1,
                    'is_goalkeeper': nom == 'Yanis',
                  },
                if (voix == null)
                  for (final (nom, b, p) in _candidats)
                    {
                      'participant_id': nom,
                      'display_name': nom,
                      'is_guest': nom == 'Thomas Pe.',
                      'is_goalkeeper': nom == 'Yanis',
                      'can_choose': true,
                      'goals': b,
                      'assists': p,
                    },
              ],
            });
          }),
        ],
      ),
    );
    await attends(t, 30);
  }

  /// Le haut de la page, puis toute sa longueur, puis les blocs dépliés.
  Future<void> photos(
    WidgetTester t,
    String nom,
    Future<void> Function(double hauteur) ouvre,
  ) async {
    for (final (h, suite) in [(845.0, ''), (1700.0, '-long')]) {
      await ouvre(h);
      await photo(t, 'termine-$nom$suite');
    }
    var plis = 0;
    for (final titre in [
      'Prono',
      'Votes de l’Homme du match',
      'Faits du match'
    ]) {
      final bloc = find.text(titre);
      if (bloc.evaluate().isEmpty) continue;
      await t.ensureVisible(bloc);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(bloc);
      await attends(t);
      plis++;
    }
    if (plis > 0) await photo(t, 'termine-$nom-plis');
  }

  photographie('Le vote est ouvert, puis tu as voté', (t) async {
    await ouvre(t);
    expect(find.text('Voter pour l’Homme du match'), findsOneWidget);
    await photos(t, 'fini', (h) => ouvre(t, hauteur: h));
    // Au bord du petit terrain, un prénom composé reste sur une ligne, sous
    // sa photo.
    final nom = find.byKey(const ValueKey('nom-Thomas Ra.'));
    if (MediaQuery.textScalerOf(t.element(nom)).scale(10) == 10) {
      expect(t.getSize(nom).height, lessThan(25));
      expect(
        t.getCenter(nom).dy,
        greaterThan(
          t.getCenter(find.byKey(const ValueKey('joueur-Thomas Ra.'))).dy,
        ),
      );
    }
    // Le petit terrain, à côté du banc : lignes plus épaisses et prénoms plus
    // gras, sur du noir. Celui de la composition est plus léger.
    expect(
      t.widget<PelouseNuit>(find.byType(PelouseNuit).first).trait,
      .5,
    );
    final prenom = find.descendant(
      of: find.byKey(const ValueKey('nom-Corentin')),
      matching: find.byType(Text),
    );
    expect(t.widget<Text>(prenom).style!.fontWeight, FontWeight.w500);
    expect(
      t
          .widget<AnimatedContainer>(
            find
                .ancestor(of: prenom, matching: find.byType(AnimatedContainer))
                .first,
          )
          .decoration,
      isA<BoxDecoration>().having((d) => d.color, 'fond', NuitCouleurs.sol),
    );
    // Les joueurs de côté y sont à leur place exacte ; sur celui de la
    // composition, ils s'écartent un peu de la ligne de touche.
    final pelouse = t.getRect(find.byType(PelouseNuit).first);
    final ailier = formationForCode('4-2-1-3')
        .slots
        .reduce((a, b) => b.position.dx < a.position.dx ? b : a);
    final milieux = [
      for (final e in find
          .byWidgetPredicate(
            (w) =>
                w is AnimatedPositioned &&
                '${w.key}'.contains('joueur-') &&
                w.width != null,
          )
          .evaluate())
        t.getCenter(find.byWidget(e.widget)).dx,
    ];
    expect(
      milieux.reduce(math.min),
      moreOrLessEquals(
        pelouse.left + ailier.position.dx * pelouse.width,
        epsilon: .6,
      ),
    );
    await ouvre(t, aVote: true);
    expect(find.text('Vote enregistré'), findsOneWidget);
    await photos(t, 'vote', (h) => ouvre(t, aVote: true, hauteur: h));
    expect(find.text('Modifier les statistiques'), findsNothing);
  });

  photographie('Le vote est fermé', (t) async {
    await photos(
      t,
      'clos',
      (h) => ouvre(
        t,
        voix: _voix,
        hauteur: h,
      ),
    );
  });

  photographie('Sans remplaçant', (t) async {
    await photos(
      t,
      'sans-banc',
      (h) => ouvre(t, voix: _voix, banc: const [], hauteur: h),
    );
    expect(find.text('Banc'), findsNothing);
  });

  // Sans bouton sur la page, la feuille s'ouvre depuis une notification.
  photographie('La feuille du vote, à chaque moment', (t) async {
    for (final (nom, mot, ouvrePage) in [
      ('fait', 'Vote enregistré', () => ouvre(t, aVote: true)),
      ('fin', '6\u00A0voix', () => ouvre(t, voix: _voix)),
      (
        'absent',
        'Seuls les présents votent. Toi, tu regardes.',
        () => ouvre(t, present: false),
      ),
      (
        'tot',
        'Le vote s’ouvre après la validation du compte rendu.',
        () => ouvre(t, vote: 'scheduled', present: false),
      ),
      (
        'panne',
        'Vote indisponible pour le moment.',
        () => ouvre(t, vote: 'panne'),
      ),
    ]) {
      await t.pumpWidget(const SizedBox());
      await ouvrePage();
      showMotmVoteSheet(t.element(find.byType(MatchDetailsPage)), _id);
      await attends(t);
      expect(find.text(mot), findsWidgets, reason: nom);
      await photo(t, 'vote-$nom');
    }
  });

  photographie('Voter', (t) async {
    final urne = _Urne();
    await ouvre(t, urne: urne);
    await t.tap(find.text('Voter pour l’Homme du match'));
    await attends(t);
    await photo(t, 'vote');
    await t.ensureVisible(find.text('Yanis').last);
    await t.tap(find.text('Yanis').last);
    await attends(t);
    await photo(t, 'vote-question');
    expect(urne.voix, isEmpty);
    await t.tap(find.text('Annuler'));
    await attends(t);
    await t.ensureVisible(find.text('Corentin').last);
    await t.tap(find.text('Corentin').last);
    await attends(t);
    await t.tap(find.text('Voter'));
    await attends(t);
    expect(urne.voix, ['Corentin']);
    expect(find.text('Homme du match'), findsNothing);
    expect(find.text('Vote enregistré.'), findsOneWidget);
  });

  photographie('Vu par un admin', (t) async {
    await photos(t, 'admin', (h) => ouvre(t, admin: true, hauteur: h));
    expect(find.text('Modifier les statistiques'), findsOneWidget);
    // Laisse passer le délai de correction.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(days: 2));
  });

  photographie('Défaite à l’extérieur', (t) async {
    await photos(
      t,
      'perdu',
      (h) => ouvre(
        t,
        chezNous: false,
        nous: 1,
        eux: 2,
        adresse: 'Stade du Pont, 2 quai des Tanneurs',
        aVote: true,
        buts: [_contre(12), _but(38, csc: true), _contre(66, csc: true)],
        pronos: const [
          ('Driss', 1, 2, 180),
          ('Baptiste', 2, 2, 0),
          ('Yanis', 1, 1, 0),
        ],
        hauteur: h,
      ),
    );
    expect(find.text('2 – 1'), findsWidgets);
    // Un prono encadré garde son nom sous celui des autres.
    double bord(String nom) => t
        .getTopLeft(
          find.descendant(
            of: find.byType(PronosNuit),
            matching: find.text(nom),
          ),
        )
        .dx;
    expect(bord('Driss'), bord('Baptiste'));
    // Des chiffres de même largeur : les colonnes restent droites.
    for (final chiffres in ['2 – 1', '12’', '180 points', '2']) {
      expect(
        t.widget<Text>(find.text(chiffres).first).style!.fontFeatures,
        contains(const FontFeature.tabularFigures()),
        reason: chiffres,
      );
    }
  });

  // Seuls les vieux matchs importés ont des places sans nom.
  photographie('Un joueur sans nom', (t) async {
    onEst(DateTime.utc(2027, 1, 3, 14));
    final places = formationForCode('4-2-1-3').slots;
    HistoricalFieldPlayer joueur(String nom, [Offset? ou]) =>
        HistoricalFieldPlayer(
          name: nom,
          positionLabel: '',
          xPct: (ou?.dx ?? .5) * 100,
          yPct: (ou?.dy ?? .5) * 100,
          isGoalkeeper: nom == 'Yanis',
          photoUrl: null,
          isVacant: nom.isEmpty,
        );
    await photos(t, 'inconnu', (h) async {
      telephone(t, h);
      await t.pumpWidget(
        appli(
          HistoricalMatchDetailPage(
            matchId: 'h',
            initialMatch: HistoricalMatchResult(
              id: 'h',
              date: ClubTime.fromWallClock(DateTime(2027, 1, 3, 10)),
              hasTime: true,
              opponentName: 'FC Pont-Merlan',
              ownScore: 3,
              opponentScore: 1,
              isHome: true,
              address: tilleuls,
              matchType: 'championnat',
              championshipRound: 11,
            ),
          ),
          onglet: 1,
          reglages: [
            isAdminViewProvider.overrideWithValue(false),
            historicalMatchDetailProvider.overrideWith(
              (ref, id) async => HistoricalMatchDetail(
                formation: '4-2-1-3',
                fieldPlayers: [
                  for (final p in _onze.split('|'))
                    joueur(
                      const {'DD', 'AD'}.contains(p.split(':')[0])
                          ? ''
                          : p.split(':')[1],
                      places
                          .firstWhere((s) => s.label == p.split(':')[0])
                          .position,
                    ),
                ],
                benchPlayers: [for (final nom in _banc) joueur(nom)],
                presentNames: const [],
                scorers: const [
                  HistoricalScorer(name: 'Corentin', goals: 1),
                  HistoricalScorer(name: 'Gaël', goals: 1),
                  HistoricalScorer(name: 'Rayan', goals: 1),
                ],
                motmNames: const ['Rayan'],
              ),
            ),
          ],
        ),
      );
      await attends(t, 30);
    });
    expect(find.byType(NomPerdu), findsNWidgets(2));
    // Dix points entre deux bulles, comme sur les autres fiches.
    if (mesures(t)) {
      expect(
        t.getTopLeft(find.byType(CompletedCompositionCard)).dy -
            t.getBottomLeft(find.byType(MatchDetailHeaderCard)).dy,
        10,
      );
    }
    expect(find.textContaining('Les emplacements grisés'), findsOneWidget);
  });

  photographie('Noms très longs', (t) async {
    ClubIdentity.set(
      name: 'Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes',
      shortName: 'Valbrume',
    );
    await photos(
      t,
      'longsf',
      (h) => ouvre(
        t,
        autre: 'Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume',
        systeme: '4-5-1',
        onze: 'GB:Yanis|DG:Maximilien|DCG:Jean-Christophe|DCD:Pierre-Emmanuel|'
            'DD:Barthélemy|MG:Marie-Antoinette|MCG:Alexandre|MC:Christopher|'
            'MCD:Abdoulaye|MD:Guillaume|BU:Constantin',
        banc: const [
          'Anne-Charlotte',
          'Thomas Ra.',
          'Emmanuelle',
          'Jean-Baptiste',
        ],
        buts: [
          _but(8, de: 'Jean-Christophe', passe: 'Marie-Antoinette'),
          _contre(19, csc: true),
          _but(31, de: 'Pierre-Emmanuel'),
          _but(74, de: 'Constantin', passe: 'Jean-Baptiste'),
        ],
        voix: const [('Pierre-Emmanuel', 6), ('Jean-Baptiste', 4)],
        pronos: const [
          ('Marie-Antoinette', 3, 1, 180),
          ('Jean-Christophe', 10, 2, 90),
        ],
        hauteur: h,
      ),
    );
    // Côté visiteurs, un nom sur plusieurs lignes reste contre le score.
    expect(
      t.widget<Text>(find.textContaining('CSC Entente')).textAlign,
      TextAlign.right,
    );
  });
}
