import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/match_detail_header_card.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/match_details_page.dart';
import 'package:petit_filet/features/matches/presentation/widgets/admin_match_options_button.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_termine_nuit.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/reperes_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

const _id = 'match-1';

MatchDetailsData _details({String status = 'termine'}) => MatchDetailsData(
      matchId: _id,
      opponentId: 'opp',
      opponentName: 'FC Pont-Merlan',
      isInternal: false,
      kickoffAt: DateTime(2027, 1, 3, 10),
      status: status,
      resultValidatedAt: status == 'termine' ? DateTime.now() : null,
      location: 'domicile',
      address: 'Stade des Tilleuls, 4 rue du Lavoir',
      matchType: 'championnat',
      championshipRound: 11,
      scoreOwn: 3,
      scoreOpponent: 1,
      oddsWin: null,
      oddsDraw: null,
      oddsLoss: null,
      predictionParticipantCount: 0,
      headToHead: const [],
      predictions: [
        for (final (n, a, b, p) in const [
          ('Baptiste', 2, 2, 0.0),
          ('Corentin', 2, 1, 1.35),
          ('Nassim', 3, 1, 1.8),
          ('Franck', 1, 0, .9),
        ])
          MatchPredictionResult(
            profileId: n,
            name: n,
            scoreOwn: a,
            scoreOpponent: b,
            points: p,
          ),
      ],
    );

/// (prénom, x, y, buts, passes)
const _onze = [
  ('Corentin', .5, .14, 1, 1),
  ('Gaël', .14, .24, 2, 0),
  ('Hugo', .86, .24, 0, 2),
  ('Tiago', .5, .38, 0, 1),
  ('Aurélien', .35, .57, 0, 0),
  ('Nassim', .65, .57, 0, 0),
  ('Margaux', .1, .69, 0, 0),
  ('Samba', .35, .75, 0, 0),
  ('Pierre-Emmanuel', .65, .75, 0, 0),
  ('', .9, .69, 0, 0),
  ('Yanis', .5, .9, 0, 0),
];

MatchComposition _compo([
  List<String> banc = const ['Driss', 'Thomas Pe.', 'Baptiste', 'Rayan'],
]) =>
    MatchComposition.tryFromRpc({
      'match_id': _id,
      'status': 'published',
      'entries': [
        for (final (i, (n, x, y, b, p)) in _onze.indexed)
          {
            'participant_id': 'p$i',
            'season_player_id': 's$i',
            'display_name': n.isEmpty ? 'Thomas' : n,
            'zone': 'field',
            'x': x,
            'y': y,
            'goals': b,
            'assists': p,
            'is_motm': i == 0,
            'is_goalkeeper': n == 'Yanis',
            'sort_order': i,
          },
        for (final (i, n) in banc.indexed)
          {
            'participant_id': 'b$i',
            'season_player_id': 'sb$i',
            'display_name': n,
            'zone': 'bench',
            'goals': n == 'Rayan' ? 1 : 0,
            'sort_order': i,
          },
      ],
    })!;

MatchGoalAction _but(int i, int min, {String? de, String? passe}) =>
    MatchGoalAction(
      localKey: 'g$i',
      teamSide: de == null ? MatchGoalTeamSide.opponent : MatchGoalTeamSide.own,
      minute: min,
      scorerParticipantId: de,
      assistParticipantId: passe,
      assistKind:
          passe == null ? MatchGoalAssistKind.none : MatchGoalAssistKind.player,
    );

SportMotmVote _vote({bool ouvert = false}) => SportMotmVote.fromJson({
      'match_id': _id,
      'state': ouvert ? 'open' : 'closed',
      'is_eligible_voter': true,
      'candidates': [
        for (final (id, n, v) in const [
          ('p0', 'Corentin', 6),
          ('p1', 'Gaël', 4),
          ('p3', 'Tiago', 2),
          ('p10', 'Yanis', 2),
        ])
          {
            'participant_id': id,
            'display_name': n,
            'votes_count': ouvert ? null : v,
            'is_winner': !ouvert && id == 'p0',
            'is_goalkeeper': n == 'Yanis',
          },
      ],
    });

List<Override> _reglages({
  MatchDetailsData? details,
  bool ouvert = false,
  bool admin = false,
}) =>
    [
      clubModulesProvider
          .overrideWith((ref) async => const ClubModules.allEnabled()),
      matchDetailsProvider(_id)
          .overrideWith((ref) async => details ?? _details()),
      sportMotmVoteProvider(_id)
          .overrideWith((ref) async => _vote(ouvert: ouvert)),
      authControllerProvider
          .overrideWith((ref) => AuthController(_FakeAuthRepository())),
      onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
      matchCoreProvider(_id).overrideWith((ref) async => null),
      sportsManagementEnabledProvider.overrideWithValue(true),
      isAdminViewProvider.overrideWithValue(admin),
      publishedMatchCompositionProvider(_id)
          .overrideWith((ref) async => _compo()),
      matchGoalActionsProvider(_id).overrideWith(
        (ref) async => [
          _but(0, 8, de: 'p0', passe: 'p3'),
          _but(1, 19),
          _but(2, 31, de: 'p1'),
          _but(3, 74, de: 'b3', passe: 'p0'),
        ],
      ),
    ];

Widget _appli(Widget page, List<Override> reglages) => ProviderScope(
      overrides: reglages,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: page,
      ),
    );

/// Laisse passer le délai de correction des statistiques.
Future<void> finDuDelai(WidgetTester t) => t.pump(const Duration(days: 2));

void main() {
  Future<void> ouvre(WidgetTester t, List<Override> reglages) async {
    await t.pumpWidget(_appli(const MatchDetailsPage(matchId: _id), reglages));
    await t.pumpAndSettle();
  }

  testWidgets('match terminé : terrain, légende, trois blocs fermés',
      (t) async {
    await t.binding.setSurfaceSize(const Size(393, 1600));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await ouvre(t, _reglages(admin: true));

    expect(find.text('Match'), findsOneWidget);
    expect(find.text('Banc 4'), findsOneWidget);
    expect(find.text('But'), findsOneWidget);
    expect(find.text('Passe décisive'), findsOneWidget);
    expect(find.text('Homme du match'), findsOneWidget);
    expect(find.text('Modifier les statistiques'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp('Corentin.*1 but, 1 passe décisive, Homme du match'),
      ),
      findsOneWidget,
    );

    // Fermés à l'ouverture.
    expect(find.text('But adverse').hitTestable(), findsNothing);
    await t.tap(find.text('Faits du match'));
    await t.pumpAndSettle();
    expect(find.text('But adverse').hitTestable(), findsOneWidget);
    expect(find.text('3 – 1'), findsWidgets);
    expect(find.text('19’'), findsOneWidget);

    await t.tap(find.text('Votes de l’Homme du match'));
    await t.pumpAndSettle();
    expect(find.text('6\u00A0voix').hitTestable(), findsOneWidget);
    // Deux ex æquo : troisièmes tous les deux.
    expect(find.text('3'), findsWidgets);
    expect(find.text('4'), findsNothing);

    await t.tap(find.text('Prono'));
    await t.pumpAndSettle();
    for (final mot in [
      'Score exact',
      'Bon écart de buts, ou un des deux scores',
      'Bon vainqueur',
      'Aucun point',
      '180 points',
      '0 point',
    ]) {
      expect(find.text(mot), findsOneWidget);
    }
    expect(t.takeException(), isNull);
    await finDuDelai(t);
  });

  testWidgets('le score reste à l’échelle des noms des équipes', (t) async {
    await ouvre(t, _reglages());
    double taille(Finder f) => t.widget<Text>(f).style!.fontSize!;
    final entete = find.byType(MatchDetailHeaderCard);
    final score = find.descendant(of: entete, matching: find.text('3'));
    expect(score, findsOneWidget);
    expect(taille(score), lessThanOrEqualTo(28));
    await finDuDelai(t);
  });

  testWidgets('ballon et crampons : petits, l’un au-dessus de l’autre',
      (t) async {
    final compo = _compo();
    {
      for (final aDroite in [false, true]) {
        for (final (buts, passes) in [(1, 1), (2, 1), (1, 3), (5, 2)]) {
          final e = compo.entries.first.copyWith(goals: buts, assists: passes);
          await t.pumpWidget(_appli(
            Center(
              child: SizedBox.square(
                dimension: 200,
                child: Stack(
                  children: ReperesNuit.autour(
                    e,
                    const Offset(100, 100),
                    40,
                    aDroite: aDroite,
                  ),
                ),
              ),
            ),
            const [],
          ));
          await t.pumpAndSettle();
          Rect dessin(String quoi) => t.getRect(find.descendant(
                of: find.byKey(ValueKey('$quoi-${e.participantId}')),
                matching: find.byType(DessinNuit),
              ));
          final ballon = dessin('buts');
          final crampons = dessin('passes');
          expect(ballon.center.dx, moreOrLessEquals(crampons.center.dx));
          expect(ballon.height, lessThanOrEqualTo(15));
          expect(crampons.height, lessThanOrEqualTo(15));
          expect(ballon.bottom, lessThan(crampons.top));
          // Le trait imaginaire qui les sépare passe au milieu du joueur.
          expect(
            (ballon.bottom + crampons.top) / 2,
            moreOrLessEquals(
              t.getCenter(find.byType(MaterialApp)).dy + 40 * (.56 - .5),
            ),
          );
          // Le nombre, à partir de deux seulement, en haut à droite.
          expect(find.text('1'), findsNothing);
          for (final (n, ou) in [(buts, ballon), (passes, crampons)]) {
            if (n < 2) continue;
            final nombre = t.getRect(find.text('$n'));
            expect(nombre.left, greaterThanOrEqualTo(ou.right - 2));
            expect(nombre.center.dy, lessThan(ou.center.dy));
          }
        }
      }
    }
  });

  test('un ballon ou un crampon seul : en plein milieu du joueur', () {
    const taille = 50.0;
    for (final buts in [true, false]) {
      final (ballon, crampon) =
          ReperesNuit.hauteurs(taille, buts: buts, passes: !buts);
      expect(
        taille / 2 + (buts ? ballon : crampon) + ReperesNuit.haut / 2,
        moreOrLessEquals(taille * ReperesNuit.milieu),
      );
    }
  });

  testWidgets('vote ouvert : le bouton rouge, sans classement', (t) async {
    await ouvre(t, _reglages(ouvert: true));
    expect(find.text('Voter pour l’Homme du match'), findsOneWidget);
    expect(find.text('Votes de l’Homme du match'), findsNothing);
    expect(find.text('Modifier les statistiques'), findsNothing);
  });

  testWidgets('petit écran, texte très agrandi : rien ne déborde', (t) async {
    // La police d'essai est bien plus large que la vraie.
    final police = FontLoader(NuitTexte.police)
      ..addFont(rootBundle.load('assets/fonts/SofiaSansCondensed-Regular.ttf'));
    await police.load();
    await t.binding.setSurfaceSize(const Size(320, 3600));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await ouvre(t, _reglages(admin: true));
    for (final bloc in [
      'Faits du match',
      'Votes de l’Homme du match',
      'Prono',
    ]) {
      await t.tap(find.text(bloc));
      await t.pumpAndSettle();
    }
    expect(t.takeException(), isNull);
    await finDuDelai(t);
  });

  /// Le terrain et chaque remplaçant, depuis le coin du bloc.
  Future<Map<String, Rect>> places(WidgetTester t, Widget jeu) async {
    await t.pumpWidget(_appli(
      Scaffold(body: ListView(children: [jeu])),
      const [],
    ));
    await t.pumpAndSettle();
    final coin = t.getTopLeft(find.byType(ListView));
    return {
      'terrain': t.getRect(find.byType(TerrainNuit)).shift(-coin),
      for (final n in ['Driss', 'Thomas Pe.', 'Baptiste', 'Rayan'])
        n: t
            .getRect(find.byWidgetPredicate(
              (w) => w is PhotoNuit && w.entree.displayName == n,
            ))
            .shift(-coin),
    };
  }

  testWidgets('le banc et le terrain sont à la même place que dans la saisie',
      (t) async {
    await t.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final compo = _compo();
    final onze = compo.entriesFor(MatchCompositionZone.field);
    final banc = compo.entriesFor(MatchCompositionZone.bench);
    final equipe = EquipeNuit.lecture(onze, banc: banc);
    final choix = ChoixNuit();
    addTearDown(choix.dispose);
    final saisie = await places(
      t,
      JeuNuit(
        choix: choix,
        equipe: EquipeNuit(
          places: equipe.places,
          onze: equipe.onze,
          banc: banc,
          live: const ReperesLive(),
          surPlace: (_, __) {},
          surBanc: (_) {},
        ),
      ),
    );
    final fini = await places(
      t,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: NuitMesures.espace),
        child: CompoTermineeNuit(onze: onze, banc: banc),
      ),
    );
    expect(fini, saisie);
    // Une case du banc fait 73 points de haut, sa photo est à 7 du haut.
    expect(saisie['Driss']!.top, 36 + 5 + 7);
    expect(saisie['Thomas Pe.']!.top - saisie['Driss']!.top, 73);
  });

  testWidgets('sans remplaçant, le terrain garde sa taille, au milieu',
      (t) async {
    for (final taille in [const Size(390, 1200), const Size(1000, 1200)]) {
      await t.binding.setSurfaceSize(taille);
      addTearDown(() => t.binding.setSurfaceSize(null));
      final compo = _compo();
      final onze = compo.entriesFor(MatchCompositionZone.field);
      Future<Rect> terrain(List<MatchCompositionEntry> banc) async {
        await t.pumpWidget(_appli(
          Scaffold(
            body: ListView(
              children: [CompoTermineeNuit(onze: onze, banc: banc)],
            ),
          ),
          const [],
        ));
        await t.pumpAndSettle();
        return t.getRect(find.byType(PelouseNuit));
      }

      final avec = await terrain([
        compo.entriesFor(MatchCompositionZone.bench).first,
      ]);
      final sans = await terrain(const []);
      expect(sans.size, avec.size);
      expect(sans.center.dx, moreOrLessEquals(taille.width / 2, epsilon: .6));
      expect(find.textContaining('Banc'), findsNothing);
    }
  });

  testWidgets('la couronne d’un remplaçant pousse sa photo', (t) async {
    final compo = _compo();
    final banc = [
      for (final e in compo.entriesFor(MatchCompositionZone.bench))
        e.displayName == 'Driss' ? e.copyWith(isMotm: true) : e,
    ];
    final p = await places(
      t,
      CompoTermineeNuit(
        onze: compo.entriesFor(MatchCompositionZone.field),
        banc: banc,
      ),
    );
    expect(p['Driss']!.top, 36 + 5 + 15);
  });

  testWidgets('un long banc : le terrain reste à l’écran', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final compo = _compo([for (var i = 0; i < 14; i++) 'Un $i']);
    final page = ScrollController();
    addTearDown(page.dispose);
    await t.pumpWidget(_appli(
      Scaffold(
        body: ListView(
          controller: page,
          children: [
            CompoTermineeNuit(
              onze: compo.entriesFor(MatchCompositionZone.field),
              banc: compo.entriesFor(MatchCompositionZone.bench),
            ),
          ],
        ),
      ),
      const [],
    ));
    await t.pumpAndSettle();
    page.jumpTo(300);
    await t.pump();
    expect(t.getTopLeft(find.byType(PelouseNuit)).dy, 0);
  });

  testWidgets('match annulé : la page le dit et ne propose rien', (t) async {
    await ouvre(t, _reglages(details: _details(status: 'annule')));
    expect(find.text('Match annulé'), findsOneWidget);
    expect(find.text('Prono'), findsNothing);
  });

  testWidgets('options d’un match : une feuille, un mot à taper', (t) async {
    final match = MatchModel(
      id: _id,
      seasonId: 's',
      opponentId: 'opp',
      isHome: true,
      plannedDurationMinutes: 90,
      ownScore: null,
      opponentScore: null,
      kickoffAt: DateTime.now().subtract(const Duration(hours: 3)),
      status: 'a_venir',
      matchType: 'championnat',
      opponentName: 'FC Pont-Merlan',
    );
    await t.pumpWidget(
      _appli(
        Scaffold(body: Center(child: AdminMatchOptionsButton(match: match))),
        const [],
      ),
    );
    await t.tap(find.byTooltip('Options du match'));
    await t.pumpAndSettle();
    expect(find.text('FC Pont-Merlan'), findsOneWidget);
    await t.tap(find.text('Supprimer définitivement'));
    await t.pumpAndSettle();
    expect(find.text('Supprimer ce match joué\u00A0?'), findsOneWidget);
    // Sans le mot, le bouton rouge ne fait rien.
    await t.tap(find.text('Supprimer'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.text('Supprimer ce match joué\u00A0?'), findsOneWidget);
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    expect(find.text('Supprimer ce match joué\u00A0?'), findsNothing);
  });
}

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get currentUserHasNoClub => false;

  @override
  Future<bool> isPlatformOperator() async => false;

  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();

  @override
  bool get hasSession => false;

  @override
  Future<AuthProfile?> fetchProfile({bool retryAfterSignIn = false}) async =>
      null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
