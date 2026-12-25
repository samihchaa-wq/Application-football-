// Le prono, son classement et le vote de l'Homme du match, dans le nouveau design.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/predictions/data/leaderboard_repository.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'package:petit_filet/features/matches/presentation/upcoming_match_prediction_page.dart';
import 'package:petit_filet/features/predictions/presentation/pronos_hub_page.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/core/nuit/nuit.dart';

import 'photo_outils.dart';

class _Compte implements AuthRepository {
  @override
  Stream<supabase.AuthState> get authStateChanges => const Stream.empty();
  @override
  bool get hasSession => true;
  @override
  bool get currentUserHasNoClub => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Etat extends AuthController {
  _Etat() : super(_Compte()) {
    state = AuthState(
      isLoading: false,
      isAuthenticated: true,
      hasSession: true,
      profile: AuthProfile(
        id: 'p1',
        username: 'karim.benali',
        firstName: 'Karim',
        lastName: 'Benali',
        role: AuthRole.pronostiqueur,
        isGoalkeeper: false,
        isActive: true,
        mustChangePassword: false,
      ),
    );
  }
}

final _coup = DateTime.utc(2027, 1, 10, 9);
final _ouvert = DateTime(2020);

class _Pronos implements PredictionsRepository {
  _Pronos(this.rempli, {this.statut = 'a_venir'});
  final bool rempli;
  final String statut;
  final envois = <String>[];
  @override
  Future<void> savePrediction({
    required String matchId,
    required int scoreOwn,
    required int scoreOpponent,
  }) async =>
      envois.add('$scoreOwn-$scoreOpponent');
  @override
  Future<MatchPredictionItem?> fetchMatchPrediction(String id) async =>
      MatchPredictionItem(
        matchId: id,
        opponentName: 'AS Montcornu',
        kickoffAt: _coup,
        status: statut,
        scoreOwn: rempli ? 2 : 0,
        scoreOpponent: rempli ? 1 : 0,
        isFilled: rempli,
        oddsWin: 1.24,
        oddsDraw: 9.33,
        oddsLoss: 11.20,
        actualScoreOwn: null,
        actualScoreOpponent: null,
        availabilityOpensAt: _ouvert,
      );
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

MatchDetailsData _details() => MatchDetailsData(
      matchId: 'm',
      opponentId: 'o',
      opponentName: 'AS Montcornu',
      isInternal: false,
      kickoffAt: _coup,
      status: 'a_venir',
      resultValidatedAt: null,
      location: 'domicile',
      address: 'Stade des Tilleuls, 4 rue du Lavoir',
      matchType: 'championnat',
      championshipRound: 12,
      scoreOwn: null,
      scoreOpponent: null,
      oddsWin: 1.24,
      oddsDraw: 9.33,
      oddsLoss: 11.20,
      predictionParticipantCount: 0,
      headToHead: [
        HeadToHeadMatch(
            date: DateTime(2026, 9, 20),
            scoreOwn: 3,
            scoreOpponent: 1,
            ownIsHome: true),
        HeadToHeadMatch(
            date: DateTime(2026, 3, 22),
            scoreOwn: 4,
            scoreOpponent: 1,
            ownIsHome: true),
        HeadToHeadMatch(
            date: DateTime(2025, 10, 5),
            scoreOwn: 0,
            scoreOpponent: 0,
            ownIsHome: true),
      ],
      predictions: const [],
    );

LeaderboardEntry _l(
        String id, String n, int pr, int bons, int ex, double pts) =>
    LeaderboardEntry(
        profileId: id,
        name: n,
        matchPoints: pts,
        matchBons: bons,
        matchExacts: ex,
        matchPronos: pr);

List<Override> _r({bool rempli = false, _Pronos? pronos, bool vide = false}) =>
    [
      authControllerProvider.overrideWith((ref) => _Etat()),
      isAdminViewProvider.overrideWithValue(false),
      sportsManagementEnabledProvider.overrideWithValue(true),
      clubModulesProvider
          .overrideWith((ref) async => const ClubModules.allEnabled()),
      predictionsRepositoryProvider
          .overrideWithValue(pronos ?? _Pronos(rempli)),
      matchDetailsProvider('m').overrideWith((ref) async => _details()),
      matchInfoProvider('m').overrideWith((ref) async => MatchInfo(
            kickoffAt: _coup,
            address: 'Stade des Tilleuls, 4 rue du Lavoir',
            lastEncounters: const [],
            availabilityOpensAt: _ouvert,
          )),
      upcomingMatchFixtureProvider('m')
          .overrideWith((ref) async => UpcomingMatchFixtureData(
                status: 'a_venir',
                location: 'domicile',
                opponentName: 'AS Montcornu',
                kickoffAt: _coup,
                address: 'Stade des Tilleuls, 4 rue du Lavoir',
                championshipRound: 12,
              )),
      publishedMatchCompositionProvider('m').overrideWith((ref) async => null),
      statisticsBadgeEmblemsProvider.overrideWith((ref) async => const {}),
      periodLeaderboardProvider.overrideWith((ref, p) async => vide
          ? []
          : [
              _l('p2', 'Hugo', 11, 8, 2, 14.35),
              _l('p3', 'Samba', 11, 7, 2, 12.80),
              _l('p1', 'Karim', 10, 7, 1, 11.42),
              _l('p4', 'Margaux', 9, 6, 2, 11.42),
              _l('p5', 'Théo', 11, 6, 1, 9.65),
              _l('p6', 'Pierre-Emmanuel', 10, 5, 1, 8.10),
              _l('p7', 'Franck', 8, 5, 0, 6.72),
              _l('p8', 'Yanis', 11, 4, 1, 6.30),
              _l('p9', 'Driss', 7, 4, 0, 5.15),
              _l('p10', 'Baptiste', 6, 2, 0, 2.48),
              _l('p11', 'Adam', 3, 1, 0, 1.24),
            ]),
    ];

Widget _prono() => const UpcomingMatchPredictionPage(matchId: 'm');

void main() {
  photographie('prono', (t) async {
    telephone(t);
    for (final (nom, p) in [
      ('prono', _Pronos(false)),
      ('prono-fait', _Pronos(true)),
      ('prono-ferme', _Pronos(true, statut: 'en_cours')),
    ]) {
      await t.pumpWidget(
        appli(_prono(), onglet: 1, reglages: [..._r(pronos: p)]),
      );
      await attends(t);
      await photo(t, nom);
    }
  });

  photographie('prono saisi puis envoyé', (t) async {
    telephone(t);
    final p = _Pronos(false);
    await t.pumpWidget(
      appli(_prono(), onglet: 1, reglages: [..._r(pronos: p)]),
    );
    await attends(t);
    final plus = find.byIcon(NuitIcones.plus);
    await t.tap(plus.first);
    await t.pump();
    await t.tap(plus.first);
    await t.pump();
    await t.tap(plus.last);
    await attends(t);
    await photo(t, 'prono-saisi');
    // Quitter sans enregistrer : la question dit le score.
    await t.tap(find.bySemanticsLabel('Retour'));
    await attends(t);
    expect(find.textContaining('n’est pas enregistré'), findsOneWidget);
    await photo(t, 'prono-quitter');
    await t.tap(find.text('Continuer la saisie'));
    await attends(t);
    final bouton = find.text('Enregistrer 2\u00A0–\u00A01');
    await t.ensureVisible(bouton);
    await t.tap(bouton);
    await attends(t);
    expect(p.envois, ['2-1']);
  });

  photographie('classement', (t) async {
    // Le téléphone a du réseau.
    for (final c in ['connectivity', 'connectivity_status']) {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel('dev.fluttercommunity.plus/$c'),
        (m) async => m.method == 'check' ? ['wifi'] : null,
      );
    }
    telephone(t);
    for (final vide in [false, true]) {
      await t.pumpWidget(
        appli(
          const NuitPage(
            titre: 'Stats',
            retour: false,
            corps: RankingsPanel(period: StatisticsPeriod.current),
          ),
          onglet: 2,
          reglages: [..._r(vide: vide)],
        ),
      );
      await attends(t);
      await photo(t, vide ? 'pronos-vide' : 'pronos');
      if (vide) continue;
      await t.tap(find.text('Exacts'));
      await attends(t);
      await photo(t, 'pronos-exacts');
    }
  });
}
