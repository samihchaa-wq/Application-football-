// Le prono d'un match et le classement des pronos, avec les données de la
// maquette (docs/refonte/ecrans/pronos-vote).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/features/predictions/data/leaderboard_repository.dart';
import 'package:petit_filet/features/predictions/data/predictions_repository.dart';
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'accueil_outils.dart';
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
        id: 'Karim',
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

DateTime _le(int annee, int mois, int jour, [int h = 0]) =>
    ClubTime.fromWallClock(DateTime(annee, mois, jour, h));

final _coup = _le(2027, 1, 10, 10);

/// Le prono de Karim, là où il se lit et s'enregistre. [rempli] : le score déjà
/// enregistré. [coupe] : le réseau lâche pendant l'envoi.
class _Pronos implements PredictionsRepository {
  _Pronos(
    this.rempli, {
    this.adversaire = 'AS Montcornu',
    this.chezNous = true,
    this.statut = 'a_venir',
    this.coupe = false,
  });

  (int, int)? rempli;
  final String adversaire;
  final bool chezNous;
  final String statut;
  final bool coupe;
  final envois = <String>[];

  @override
  Future<void> savePrediction({
    required String matchId,
    required int scoreOwn,
    required int scoreOpponent,
  }) async {
    envois.add('$scoreOwn-$scoreOpponent');
    if (coupe) throw const PredictionWriteOutcomeUnknown();
    rempli = (scoreOwn, scoreOpponent);
  }

  @override
  Future<MatchPredictionItem?> fetchMatchPrediction(String id) async =>
      MatchPredictionItem(
        matchId: id,
        opponentName: adversaire,
        kickoffAt: _coup,
        status: statut,
        isHome: chezNous,
        scoreOwn: rempli?.$1 ?? 0,
        scoreOpponent: rempli?.$2 ?? 0,
        isFilled: rempli != null,
        oddsWin: chezNous ? 1.24 : 2.10,
        oddsDraw: chezNous ? 9.33 : 3.05,
        oddsLoss: chezNous ? 11.20 : 1.88,
        actualScoreOwn: null,
        actualScoreOpponent: null,
        availabilityOpensAt: DateTime(2020),
      );

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// L'onglet Prono du match du dimanche 10 janvier, cinq jours avant.
Future<void> _ouvre(WidgetTester t, _Pronos pronos) async {
  onEst(_le(2027, 1, 5, 12));
  telephone(t);
  HeadToHeadMatch contre(int nous, int eux, DateTime quand) => HeadToHeadMatch(
        id: '$quand',
        date: quand,
        scoreOwn: nous,
        scoreOpponent: eux,
        ownIsHome: true,
      );
  final chezNous = pronos.chezNous;
  final adresse =
      chezNous ? tilleuls : 'Stade municipal, 12 chemin des Peupliers';
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    appli(
      const SizedBox(),
      reglages: reglagesAccueil(
        ListeDesMatchs([
          unMatch(
            'm12',
            _coup.difference(ServerClock.now()),
            pronos.adversaire,
            chezNous: chezNous,
            journee: 12,
            adresse: adresse,
          ),
        ]),
        meteo: false,
        pronos: pronos,
        details: MatchDetailsData(
          matchId: 'm12',
          opponentId: 'o',
          opponentName: pronos.adversaire,
          isInternal: false,
          kickoffAt: _coup,
          status: 'a_venir',
          resultValidatedAt: null,
          location: chezNous ? 'domicile' : 'exterieur',
          address: adresse,
          matchType: 'championnat',
          championshipRound: 12,
          scoreOwn: null,
          scoreOpponent: null,
          oddsWin: null,
          oddsDraw: null,
          oddsLoss: null,
          predictionParticipantCount: 0,
          headToHead: [
            if (chezNous) ...[
              contre(3, 1, _le(2026, 9, 20)),
              contre(4, 1, _le(2026, 3, 22)),
              contre(0, 0, _le(2025, 10, 5)),
            ],
          ],
          predictions: const [],
        ),
      ),
      routeur: pageDuMatch('m12', 'prediction'),
    ),
  );
  await attends(t);
}

/// Les cadres allumés parmi « Victoire », « Match nul » et « Défaite ».
List<String> _allumes(WidgetTester t) => [
      for (final nom in ['Victoire', 'Match nul', 'Défaite'])
        if (t
                .widget<Semantics>(
                  find
                      .ancestor(
                        of: find.text(nom).first,
                        matching: find.byWidgetPredicate(
                          (w) =>
                              w is Semantics && w.properties.selected != null,
                        ),
                      )
                      .first,
                )
                .properties
                .selected ==
            true)
          nom,
    ];

void main() {
  photographie('prono', (t) async {
    for (final (nom, pronos, cadre) in [
      ('prono', _Pronos(null), null),
      ('prono-fait', _Pronos((2, 1)), 'Victoire'),
      (
        'prono-dehors',
        _Pronos(
          (1, 1),
          adversaire: 'Olympique de Saint-Aubin-les-Tilleuls',
          chezNous: false,
        ),
        'Match nul',
      ),
      ('prono-nul', _Pronos((1, 1)), 'Match nul'),
      ('prono-perdu', _Pronos((0, 2)), 'Défaite'),
      ('prono-ferme', _Pronos((2, 1), statut: 'en_cours'), 'Victoire'),
    ]) {
      await _ouvre(t, pronos);
      await photo(t, nom);
      if (nouveau) expect(_allumes(t), [if (cadre != null) cadre], reason: nom);
    }
  });

  photographie('prono saisi puis envoyé', (t) async {
    final pronos = _Pronos(null);
    await _ouvre(t, pronos);
    Future<void> plus(Key equipe) async {
      final bouton = find.descendant(
        of: find.byKey(equipe),
        matching: find.byIcon(NuitIcones.plus),
      );
      await t.ensureVisible(bouton);
      await t.tap(bouton);
      await t.pump();
    }

    await plus(const Key('prono-nous'));
    await plus(const Key('prono-nous'));
    await plus(const Key('prono-eux'));
    await attends(t);
    await photo(t, 'prono-saisi');
    // Quitter sans enregistrer : la question dit le score. Sur un petit
    // téléphone, les onglets sont sortis par le haut.
    await t.dragUntilVisible(
      find.text('Info'),
      find.byType(Scrollable).first,
      const Offset(0, 200),
    );
    await attends(t);
    await t.tap(find.text('Info'));
    await attends(t);
    expect(find.textContaining('n’est pas enregistré'), findsOneWidget);
    await photo(t, 'prono-quitter');
    await t.tap(find.text('Continuer la saisie'));
    await attends(t);
    final bouton = find.text('Enregistrer 2\u00A0–\u00A01');
    await t.ensureVisible(bouton);
    await t.tap(bouton);
    await attends(t);
    expect(pronos.envois, ['2-1']);
    expect(find.text('Pronostic enregistré.'), findsOneWidget);
    expect(find.text('Prono enregistré'), findsOneWidget);
  });

  // Le réseau lâche pendant l'envoi : l'appli ne sait pas si le prono est
  // passé, elle le dit, et le bouton reste là.
  photographie('prono coupé', (t) async {
    final pronos = _Pronos(null, coupe: true);
    await _ouvre(t, pronos);
    for (final equipe in ['prono-nous', 'prono-nous', 'prono-eux']) {
      final bouton = find.descendant(
        of: find.byKey(Key(equipe)),
        matching: find.byIcon(NuitIcones.plus),
      );
      await t.ensureVisible(bouton);
      await t.tap(bouton);
      await t.pump();
    }
    await attends(t);
    await photo(t, 'prono-coupe');
    final bouton = find.text('Enregistrer 2\u00A0–\u00A01');
    await t.ensureVisible(bouton);
    await t.tap(bouton);
    await attends(t);
    expect(pronos.envois, ['2-1']);
    expect(
      find.textContaining('Connexion interrompue : ton pronostic a peut-être'),
      findsOneWidget,
    );
    expect(bouton, findsOneWidget);
    await photo(t, 'prono-coupe-mot');
  });

  photographie('classement', (t) async {
    LeaderboardEntry ligne(
      String nom,
      int pronos,
      int bons,
      int exacts,
      int points,
    ) =>
        LeaderboardEntry(
          profileId: nom,
          name: nom,
          matchPoints: points / 100,
          matchBons: bons,
          matchExacts: exacts,
          matchPronos: pronos,
        );
    for (final vide in [false, true]) {
      telephone(t);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        appli(
          const StatsHubPage(initialSection: 'rankings'),
          onglet: 2,
          reglages: <Override>[
            authControllerProvider.overrideWith((ref) => _Etat()),
            onlineStatusProvider.overrideWith((ref) => Stream.value(true)),
            statisticsBadgeEmblemsProvider.overrideWith(
              (ref) async => {
                for (final nom in ['Hugo', 'Karim', 'Pierre-Emmanuel'])
                  nom: const [
                    StatisticsBadgeEmblemData(
                      emoji: '🔥',
                      imageUrl: null,
                      color: null,
                      valueLabel: '12',
                      descriptor: BadgeDescriptor('BUTS', 'SAISON'),
                      hasStar: false,
                      stars: 1,
                      category: 'joueur_saison',
                    ),
                  ],
              },
            ),
            clubModulesProvider
                .overrideWith((ref) async => const ClubModules.allEnabled()),
            periodLeaderboardProvider.overrideWith(
              (ref, p) async => [
                if (!vide) ...[
                  ligne('Hugo', 11, 8, 2, 1435),
                  ligne('Samba', 11, 7, 2, 1280),
                  ligne('Karim', 10, 7, 1, 1142),
                  ligne('Margaux', 9, 6, 2, 1142),
                  ligne('Théo', 11, 6, 1, 965),
                  ligne('Pierre-Emmanuel', 10, 5, 1, 810),
                  ligne('Franck', 8, 5, 0, 672),
                  ligne('Yanis', 11, 4, 1, 630),
                  ligne('Driss', 7, 4, 0, 515),
                  ligne('Baptiste', 6, 2, 0, 248),
                  ligne('Adam', 3, 1, 0, 124),
                ],
              ],
            ),
          ],
        ),
      );
      await attends(t);
      await photo(t, vide ? 'pronos-vide' : 'pronos');
      if (vide) continue;
      if (nouveau) {
        // Comme dans « Joueurs » : la photo de chacun, et son badge.
        expect(find.byType(PhotoMembre), findsNWidgets(11));
        expect(find.byType(BadgeEmblem), findsNWidgets(3));
      }
      await t.tap(find.text('Exacts'));
      await attends(t);
      await photo(t, 'pronos-exacts');
    }
  });
}
