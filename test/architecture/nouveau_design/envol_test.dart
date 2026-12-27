// Valider le compte rendu : le score s'envole de la question jusqu'à la fenêtre
// du match terminé. Les vraies pages, la vraie question, le vrai menu.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/app/router/fiche_match_differee.dart';
import 'package:petit_filet/app/shell/app_shell.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/match_live/domain/match_live_state_bundle.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_providers.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/match_details_page.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/players/presentation/dessins_nuit.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_sport_report_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_motm_vote_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/availability_reminder_models.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/match_goal_action.dart';
import 'package:petit_filet/features/sports_management/domain/match_sport_report.dart';
import 'package:petit_filet/features/sports_management/domain/sport_motm_vote.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:petit_filet/features/sports_management/presentation/admin_squad_plan_page.dart';
import 'package:petit_filet/features/sports_management/presentation/match_report_page.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/rendu_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'photo_outils.dart';

final _quand = DateTime.now().subtract(const Duration(hours: 4));
const _adresse = 'Stade des Tilleuls, 4 rue du Lavoir';
const _onze = 'GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|DD:Thomas Ra.|'
    'MDG:Aurélien|MDD:Baptiste|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Rayan';
const _banc = ['Driss', 'Thomas Pe.', 'Nassim', 'Hugo'];

const _oui = 'Compte rendu validé. Les statistiques sont à jour.';

Map<String, dynamic> _compo({bool finie = false}) {
  final places = formationForCode('4-2-1-3').slots;
  Map<String, dynamic> joueur(String nom, String zone, int i, Offset? ou) => {
        'participant_id': nom,
        'season_player_id': 'sp-$nom',
        'display_name': nom,
        'is_goalkeeper': nom == 'Yanis',
        'zone': zone,
        'x': ou?.dx,
        'y': ou?.dy,
        'sort_order': i,
        if (finie) ...{
          'goals': nom == 'Corentin'
              ? 2
              : nom == 'Hugo'
                  ? 1
                  : 0,
          'assists': nom == 'Tiago' ? 1 : 0,
        } else ...{
          'availability_status': 'available',
          'convocation_status': 'convoked',
          'selection_status': zone == 'field' ? 'starter' : 'substitute',
        },
      };
  return {
    'match_id': 'm',
    'formation_code': '4-2-1-3',
    'status': 'published',
    'version': 1,
    'entries': [
      for (final (i, p) in _onze.split('|').indexed)
        joueur(
          p.split(':')[1],
          'field',
          i,
          places.firstWhere((s) => s.label == p.split(':')[0]).position,
        ),
      for (final (i, n) in _banc.indexed) joueur(n, 'bench', i, null),
    ],
  };
}

Map<String, dynamic> _but(int minute, {String? de, String? passe}) => {
      'id': 'b$minute',
      'minute': minute,
      'team_side': de == null ? 'opponent' : 'as_grinta',
      'scorer_participant_id': de,
      'scorer_name': de,
      'assist_participant_id': passe,
      'assist_name': passe,
      'assist_kind': passe == null ? 'none' : 'player',
      'source': 'live',
    };

final _buts = [
  _but(8, de: 'Corentin', passe: 'Tiago'),
  _but(19),
  _but(31, de: 'Corentin'),
  _but(74, de: 'Hugo'),
];

MatchSportReport _rendu({int version = 0}) => MatchSportReport.fromRpc({
      'match_id': 'm',
      'opponent_name': 'FC Pont-Merlan',
      'is_home': true,
      'kickoff_at': _quand.toUtc().toIso8601String(),
      'score_own': 3,
      'score_as_grinta': 3,
      'score_adverse': 1,
      'version': version,
      'is_correction': version > 0,
      'is_editable': true,
      'live_finished': true,
      'lineup': _compo(),
      'goal_actions': _buts,
      'add_player_options': {'roster': <Object>[], 'guests': <Object>[]},
    });

MatchDetailsData _details({required bool valide}) => MatchDetailsData(
      matchId: 'm',
      opponentId: 'o',
      opponentName: 'FC Pont-Merlan',
      isInternal: false,
      kickoffAt: _quand,
      status: valide ? 'termine' : 'a_venir',
      resultValidatedAt: valide ? DateTime.now() : null,
      location: 'domicile',
      address: _adresse,
      matchType: 'championnat',
      championshipRound: 11,
      scoreOwn: valide ? 3 : null,
      scoreOpponent: valide ? 1 : null,
      oddsWin: null,
      oddsDraw: null,
      oddsLoss: null,
      predictionParticipantCount: 0,
      headToHead: const [],
      predictions: const [],
    );

/// Le serveur : il répond à la validation quand [ecrit] se termine.
class _Serveur implements MatchSportReportRepository {
  _Serveur({this.version = 0});

  int version;
  var ecrit = Completer<void>();
  bool valide = false;

  @override
  Future<MatchSportReport> fetch(String matchId) async =>
      _rendu(version: version);

  @override
  Future<MatchSportReport> submit({
    required String matchId,
    required int knownVersion,
    required int scoreOwn,
    required int scoreAdverse,
    required MatchComposition lineup,
    required List<MatchGoalAction> goalActions,
    String? reason,
  }) async {
    await ecrit.future;
    valide = true;
    return _rendu(version: ++version);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Auth extends StateNotifier<AuthState> implements AuthController {
  _Auth() : super(const AuthState(isLoading: false));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// Un match fini, dont personne n'a lancé le Live.
class _Live extends MatchLiveStateController {
  @override
  Future<MatchLiveStateBundle> build(String arg) async =>
      MatchLiveStateBundle.fromRpc(const <String, dynamic>{});
}

class _Listes implements SportWaitlistRepository {
  @override
  Future<List<AdminSportMatch>> fetchUpcomingMatches() async => [
        AdminSportMatch(
          id: 'm',
          opponentName: 'FC Pont-Merlan',
          kickoffAt: _quand,
        ),
      ];

  @override
  Future<MatchConvocations> fetchMatchConvocations(String matchId) =>
      Completer<MatchConvocations>().future;
  @override
  Future<AvailabilityReminderSummary> fetchReminderSummary(String matchId) =>
      Completer<AvailabilityReminderSummary>().future;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Compos implements MatchCompositionRepository {
  @override
  Future<MatchComposition?> fetchAdminComposition(String matchId) =>
      Completer<MatchComposition?>().future;
  @override
  Future<FinishedBenchHistory> fetchFinishedBenchHistory(String matchId) =>
      Completer<FinishedBenchHistory>().future;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

List<Override> _donnees(
  _Serveur serveur, {
  bool responsable = false,
  Duration lent = const Duration(milliseconds: 300),
}) =>
    [
      isAdminViewProvider.overrideWithValue(responsable),
      isMatchCoachOrAdminProvider.overrideWith((ref, id) async => true),
      isMatchLiveCoachProvider.overrideWith((ref, id) async => !responsable),
      sportWaitlistRepositoryProvider.overrideWithValue(_Listes()),
      matchCompositionRepositoryProvider.overrideWithValue(_Compos()),
      matchSportReportRepositoryProvider.overrideWithValue(serveur),
      matchLiveStateProvider.overrideWith(_Live.new),
      authControllerProvider.overrideWith((ref) => _Auth()),
      sportsManagementEnabledProvider.overrideWithValue(true),
      sportsManagementRoutingStateProvider.overrideWithValue(true),
      onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
      clubModulesProvider
          .overrideWith((ref) async => const ClubModules.allEnabled()),
      matchKitSnapshotProvider.overrideWith((ref, id) async => null),
      avatarsDuMatchProvider.overrideWith((ref, id) async => const {}),
      matchCoreProvider.overrideWith(
        (ref, id) async => MatchCore(
          kickoffAt: _quand,
          address: _adresse,
          opponentId: 'o',
          status: serveur.valide ? 'termine' : 'a_venir',
          location: 'domicile',
          opponentName: 'FC Pont-Merlan',
          matchType: 'championnat',
          championshipRound: 11,
          ownScore: serveur.valide ? 3 : null,
          opponentScore: serveur.valide ? 1 : null,
          availabilityOpensAt: _quand.subtract(const Duration(days: 6)),
        ),
      ),
      matchDetailsProvider.overrideWith((ref, id) async {
        if (serveur.valide) await Future<void>.delayed(lent);
        return _details(valide: serveur.valide);
      }),
      publishedMatchCompositionProvider.overrideWith((ref, id) async {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        return MatchComposition.tryFromRpc(_compo(finie: true));
      }),
      matchGoalActionsProvider.overrideWith(
        (ref, id) async => [
          for (final (i, b) in _buts.indexed) MatchGoalAction.fromJson(b, i),
        ],
      ),
      sportMotmVoteProvider.overrideWith(
        (ref, id) async => SportMotmVote.fromJson({
          'match_id': id,
          'state': 'open',
          'is_eligible_voter': true,
          'candidates': <Object>[],
        }),
      ),
    ];

GoRouter _routeur({bool iphone = false}) => GoRouter(
      initialLocation: '/accueil',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, state, shell) => AppShell(
            location: state.uri.toString(),
            navigationShell: shell,
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/accueil',
                  pageBuilder: (_, __) => const NoTransitionPage(
                    child: Center(child: Text('L’accueil')),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              initialLocation: '/matches',
              routes: [
                GoRoute(
                  path: '/matches',
                  builder: (_, __) => const Text('Le calendrier'),
                ),
                GoRoute(
                  path: '/matches/:matchId',
                  pageBuilder: (_, state) {
                    final page = MatchDetailsPage(
                      matchId: 'm',
                      envol: envolDe(state),
                    );
                    // Safari a sa propre page, sans glissement.
                    return iphone
                        ? NoTransitionPage(key: state.pageKey, child: page)
                        : pageFicheMatch(state, matchId: 'm', child: page);
                  },
                ),
                GoRoute(
                  path: '/matches/:matchId/lineup',
                  pageBuilder: (_, state) => FicheMatchDifferee.page(state),
                ),
                GoRoute(
                  path: '/matches/:matchId/composition',
                  builder: (_, state) => AdminSquadPlanPage(
                    initialMatchId: 'm',
                    initialStep: state.uri.queryParameters['step'],
                  ),
                ),
                GoRoute(
                  path: '/matches/:matchId/finalize',
                  builder: (_, __) => const MatchReportPage(matchId: 'm'),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/stats', builder: (_, __) => const SizedBox()),
              ],
            ),
          ],
        ),
      ],
    );

void main() {
  late GoRouter routeur;
  String adresse() =>
      routeur.routerDelegate.currentConfiguration.last.matchedLocation;

  /// La saisie, ouverte depuis l'accueil, ou par un lien [direct].
  Future<void> ouvre(
    WidgetTester t,
    List<Override> donnees, {
    String ou = '/matches/m/lineup?section=live',
    bool direct = false,
    bool iphone = false,
  }) async {
    telephone(t);
    routeur = _routeur(iphone: iphone);
    await t.pumpWidget(
      appli(const SizedBox(), routeur: routeur, reglages: donnees),
    );
    await attends(t);
    direct ? routeur.go(ou) : unawaited(routeur.push(ou));
    await attends(t, 20);
    expect(find.byType(MatchReportView), findsOneWidget);
  }

  Finder dansLaQuestion(String texte) => find.descendant(
        of: find.byType(ConfirmeRenduNuit),
        matching: find.text(texte),
      );

  /// Touche « Valider le compte rendu », puis « Valider ».
  Future<void> valide(WidgetTester t, {String bouton = 'Valider'}) async {
    final bas = find.byType(ValiderNuit);
    await t.tap(find.descendant(of: bas, matching: find.byType(NuitBouton)));
    await attends(t, 6);
    expect(find.byType(ConfirmeRenduNuit), findsOneWidget);
    await t.tap(dansLaQuestion(bouton));
    await t.pump();
    await t.pump();
  }

  Rect place(WidgetTester t, PieceNuit piece, [int rang = 0]) => t.getRect(
        find.byWidgetPredicate(
          (w) => w is MorceauNuit && w.piece == piece && w.rang == rang,
        ),
      );

  Rect message(WidgetTester t, String mot) => t.getRect(
        find
            .ancestor(of: find.text(mot), matching: find.byType(DecoratedBox))
            .first,
      );

  photographie('Valider : le score s’envole vers le match terminé', (t) async {
    if (!nouveau) return;
    const live = '/matches/m/lineup?section=live';
    for (final (nom, responsable, ou, direct, iphone) in [
      ('coach', false, live, false, false),
      ('responsable', true, live, false, false),
      ('gestion', true, '/matches/m/composition?step=live', false, false),
      ('lien', false, live, true, false),
      ('iphone', false, live, false, true),
      ('iphone-lien', false, live, true, true),
    ]) {
      final serveur = _Serveur();
      await ouvre(
        t,
        _donnees(serveur, responsable: responsable),
        ou: ou,
        direct: direct,
        iphone: iphone,
      );
      final barre = t.getRect(find.byType(BarreNuit)).top;
      await valide(t);

      // La question attend la réponse : elle ne se ferme pas.
      expect(find.byType(ConfirmeRenduNuit), findsOneWidget);
      await t.tapAt(const Offset(8, 60));
      await t.tap(dansLaQuestion('Annuler'), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(ConfirmeRenduNuit), findsOneWidget);
      expect(find.byType(MatchReportView), findsOneWidget);

      // Écrit : le match terminé est dessous, la question le cache encore.
      serveur.ecrit.complete();
      await t.pump();
      await t.pump();
      expect(find.byType(MatchReportView), findsNothing);
      expect(find.byType(MatchDetailsPage), findsOneWidget);
      expect(find.byType(ConfirmeRenduNuit), findsOneWidget);
      expect(find.byType(SignesNuit), findsNothing);
      expect(adresse(), '/matches/m');
      final depart = [
        for (final s in ['3', '–', '1']) t.getCenter(dansLaQuestion(s)),
      ];

      // Ses données sont là : la question se ferme, le score part.
      await t.pump(const Duration(milliseconds: 310));
      await t.pump();
      await t.pump();
      final signes = t.renderObject<RenderSignesNuit>(find.byType(SignesNuit));
      expect(
        [for (final s in signes.signes) s.milieu],
        [for (final d in depart) offsetMoreOrLessEquals(d, epsilon: .01)],
      );
      expect(find.text(_oui), findsOneWidget);
      await t.pump(const Duration(milliseconds: 180));
      expect(find.byType(ConfirmeRenduNuit), findsNothing);

      await t.pump(const Duration(milliseconds: 300));
      expect(signes.signes, hasLength(3));
      expect(t.takeException(), isNull);
      await attends(t, 20);
      // Le message, au-dessus de la barre qui s'en allait, n'a pas bougé.
      expect(message(t, _oui).bottom, moreOrLessEquals(barre - 10));
      expect(find.byType(SignesNuit), findsNothing);
      expect(place(t, PieceNuit.score).height, greaterThan(40));
      expect(find.text('Voter pour l’Homme du match'), findsOneWidget);
      expect(place(t, PieceNuit.jeu).top,
          greaterThan(place(t, PieceNuit.fenetre).bottom));
      await photo(t, 'envol-arrive-$nom');

      // D'où on venait est toujours dessous.
      await t.tap(find.bySemanticsLabel('Retour'));
      await attends(t, 8);
      expect(
        find.text(direct ? 'Le calendrier' : 'L’accueil'),
        findsOneWidget,
      );
      expect(find.byType(MatchDetailsPage), findsNothing);
      await t.pump(const Duration(seconds: 7));
    }
    // Le délai pour corriger, 24 h, que la fiche attend.
    await t.pump(const Duration(days: 2));
  });

  /// La hauteur d'un ballon ou d'une chaussure, et à quel point on le voit.
  (double, double) repere(WidgetTester t, String nom) {
    final cle = find.byKey(ValueKey(nom));
    final voile = find.descendant(of: cle, matching: find.byType(Opacity));
    return (
      t
          .getCenter(
            find.descendant(of: cle, matching: find.byType(DessinNuit)),
          )
          .dy,
      voile.evaluate().isEmpty ? 1 : t.widget<Opacity>(voile).opacity,
    );
  }

  photographie('Le score parti, ballons et chaussures tombent chacun son tour',
      (t) async {
    if (!nouveau) return;
    final serveur = _Serveur()..ecrit.complete();
    await ouvre(t, _donnees(serveur));
    await valide(t);
    await t.pump(const Duration(milliseconds: 310));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    // Le banc, puis le terrain depuis le gardien.
    const reperes = ['buts-Hugo', 'passes-Tiago', 'buts-Corentin'];
    await t.pump(const Duration(milliseconds: 530));
    for (final r in reperes) {
      expect(repere(t, r).$2, 0, reason: r);
    }
    final milieux = <double>[];
    for (final (i, r) in reperes.indexed) {
      await t.pump(Duration(milliseconds: i == 0 ? 460 : 160));
      final (y, vu) = repere(t, r);
      expect(vu, 1, reason: r);
      milieux.add(y);
    }
    await t.pump(const Duration(milliseconds: 500));
    for (final (i, r) in reperes.indexed) {
      final (y, vu) = repere(t, r);
      expect(vu, 1, reason: r);
      expect(milieux[i] - y, moreOrLessEquals(-13, epsilon: .1), reason: r);
    }
    await t.pump(const Duration(seconds: 7));
  });

  photographie('Validation refusée : la question se ferme, la saisie reste',
      (t) async {
    if (!nouveau) return;
    final serveur = _Serveur();
    await ouvre(t, _donnees(serveur));
    await valide(t);
    serveur.ecrit.completeError(
      const PostgrestException(message: 'Refusé pour l’essai.', code: 'P0001'),
    );
    await attends(t, 6);
    expect(find.byType(ConfirmeRenduNuit), findsNothing);
    expect(find.byType(MatchReportView), findsOneWidget);
    expect(
      find.byKey(const ValueKey('match-report-submit-error')),
      findsOneWidget,
    );
    expect(adresse(), '/matches/m/lineup');
    await photo(t, 'envol-refus');

    // On peut réessayer aussitôt : le message ne cache pas « Valider ».
    expect(find.text('Refusé pour l’essai.'), findsOneWidget);
    serveur.ecrit = Completer<void>()..complete();
    await valide(t);
    await attends(t, 25);
    expect(find.byType(MatchDetailsPage), findsOneWidget);
    expect(find.byType(ConfirmeRenduNuit), findsNothing);
    await t.pump(const Duration(seconds: 7));
  });

  photographie('Un autre vient de valider : sa version, question fermée',
      (t) async {
    if (!nouveau) return;
    final serveur = _Serveur();
    await ouvre(t, _donnees(serveur));
    await valide(t);
    serveur.version = 1;
    serveur.ecrit.completeError(
      const PostgrestException(message: 'conflit', code: 'PT409'),
    );
    await attends(t, 6);
    expect(find.byType(ConfirmeRenduNuit), findsNothing);
    expect(find.text('Corriger le compte rendu'), findsOneWidget);
    expect(find.textContaining('validé par quelqu’un d’autre'), findsWidgets);
    await t.pump(const Duration(seconds: 7));
  });

  photographie('Le match terminé se fait attendre : il s’ouvre quand même',
      (t) async {
    if (!nouveau) return;
    final serveur = _Serveur()..ecrit.complete();
    await ouvre(t, _donnees(serveur, lent: const Duration(seconds: 30)));
    await valide(t);
    await attends(t, 20);
    expect(find.byType(ConfirmeRenduNuit), findsOneWidget);
    await attends(t, 10);
    expect(find.byType(ConfirmeRenduNuit), findsNothing);
    expect(find.byType(MatchDetailsPage), findsOneWidget);
    expect(find.byType(SignesNuit), findsNothing);
    expect(find.text(_oui), findsOneWidget);
    await t.pump(const Duration(seconds: 30));
    await t.pump();
    // Pas de vol : les ballons sont déjà là.
    expect(repere(t, 'buts-Hugo').$2, 1);
    await attends(t, 6);
    expect(place(t, PieceNuit.score).height, greaterThan(40));
  });

  photographie('Moins d’animations : le match terminé, sans vol', (t) async {
    if (!nouveau) return;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final serveur = _Serveur()..ecrit.complete();
    await ouvre(t, _donnees(serveur));
    await valide(t);
    await attends(t, 6);
    expect(find.byType(ConfirmeRenduNuit), findsNothing);
    expect(find.byType(SignesNuit), findsNothing);
    expect(find.byType(MatchDetailsPage), findsOneWidget);
    expect(find.text(_oui), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
  });

  photographie('Corriger : on reste sur la saisie', (t) async {
    if (!nouveau) return;
    final serveur = _Serveur(version: 1)..ecrit.complete();
    await ouvre(t, _donnees(serveur));
    await valide(t, bouton: 'Corriger');
    await attends(t, 6);
    expect(find.byType(ConfirmeRenduNuit), findsNothing);
    expect(find.byType(MatchReportView), findsOneWidget);
    expect(
      find.text('Correction enregistrée. Les statistiques sont à jour.'),
      findsOneWidget,
    );
    await t.pump(const Duration(seconds: 7));
  });

  photographie('Dans sa propre page, le compte rendu n’a pas de vol',
      (t) async {
    if (!nouveau) return;
    final serveur = _Serveur()..ecrit.complete();
    await ouvre(t, _donnees(serveur), ou: '/matches/m/finalize');
    await valide(t);
    await attends(t, 10);
    expect(find.byType(SignesNuit), findsNothing);
    expect(find.byType(ConfirmeRenduNuit), findsNothing);
    expect(find.byType(MatchDetailsPage), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
  });

  photographie('Pendant l’attente, le banc et le terrain ne bougent pas',
      (t) async {
    if (!nouveau) return;
    final serveur = _Serveur()..ecrit.complete();
    await ouvre(t, _donnees(serveur));
    final avant = t.getTopLeft(find.byType(JeuNuit)).dy;
    await valide(t);
    await t.pump(const Duration(milliseconds: 310));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    // Au départ du vol, le banc et le terrain sont où ils étaient.
    expect(t.getTopLeft(find.byType(JeuNuit)).dy,
        moreOrLessEquals(avant, epsilon: .5));
    await attends(t, 12);
    expect(t.getTopLeft(find.byType(JeuNuit)).dy, isNot(closeTo(avant, 1)));
    await t.pump(const Duration(seconds: 7));
  });
}
