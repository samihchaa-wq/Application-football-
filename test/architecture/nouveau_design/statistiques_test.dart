// Les Statistiques, avec les chiffres de la maquette
// (docs/refonte/ecrans/statistiques).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/features/auth/data/auth_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/presentation/badge_descriptor.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:petit_filet/features/statistics/presentation/stats_hub_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'accueil_outils.dart' show ListeDesMatchs;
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
            mustChangePassword: false));
  }
}

PlayerStatistics _j(
  String n,
  int matchs,
  int buts,
  int passes,
  int propres,
  int homme,
  int gagnes,
  int nuls,
  int perdus,
) =>
    PlayerStatistics(
      period: StatisticsPeriod.current,
      periodLabel: '',
      rank: 1,
      displayOrder: 1,
      playerName: n,
      profileId: n,
      isGoalkeeper: n == 'Yanis',
      matchesPlayed: matchs,
      wins: gagnes,
      draws: nuls,
      losses: perdus,
      goals: buts,
      assists: passes,
      hdm: homme,
      cleanSheets: 0,
      teamCleanSheets: propres,
    );

/// Les chiffres de la maquette.
final _saison = [
  _j('Corentin', 11, 6, 4, 3, 2, 7, 2, 2),
  _j('Hugo', 11, 2, 3, 3, 1, 7, 2, 2),
  _j('Gaël', 10, 5, 1, 3, 1, 6, 2, 2),
  _j('Karim', 10, 7, 2, 3, 3, 6, 2, 2),
  _j('Pierre-Emmanuel', 10, 0, 2, 2, 0, 6, 1, 3),
  _j('Théo', 10, 1, 5, 3, 1, 6, 2, 2),
  _j('Yanis', 10, 0, 0, 3, 2, 6, 2, 2),
  _j('Margaux', 9, 3, 3, 2, 1, 5, 2, 2),
  _j('Rayan', 9, 2, 0, 3, 0, 6, 1, 2),
  _j('Samba', 8, 1, 1, 2, 0, 5, 1, 2),
  _j('Thomas Ra.', 7, 0, 1, 2, 0, 4, 1, 2),
  _j('Tiago', 7, 1, 0, 1, 0, 4, 2, 1),
  _j('Baptiste', 5, 0, 0, 1, 0, 3, 1, 1),
  _j('Adam', 3, 0, 0, 1, 0, 2, 0, 1),
];

const _rien = TeamStreak(length: 0, startDate: null, endDate: null);

class _Stats implements StatisticsRepository {
  const _Stats({this.vide = false, this.panne = false});

  final bool vide;
  final bool panne;

  @override
  Future<StatisticsPeriodData> fetchPlayers(StatisticsPeriod period) async {
    // Sans réseau, la demande reste en attente.
    if (panne) await Completer<void>().future;
    return StatisticsPeriodData(
      period: period,
      label: '',
      players: vide ? const [] : _saison,
    );
  }

  @override
  Future<TeamStatistics> fetchTeam(StatisticsPeriod period) async => vide
      ? TeamStatistics(
          period: period,
          periodLabel: '',
          matchesPlayed: 0,
          wins: 0,
          draws: 0,
          losses: 0,
          goalsFor: 0,
          goalsAgainst: 0,
          goalDifference: 0,
          recentResults: const [],
          scoreMarginDistribution: const {},
          bestWinStreak: _rien,
          bestUnbeatenStreak: _rien,
          worstLossStreak: _rien,
          worstWinlessStreak: _rien,
        )
      : TeamStatistics(
          period: period,
          periodLabel: '',
          matchesPlayed: 11,
          wins: 7,
          draws: 2,
          losses: 2,
          goalsFor: 28,
          goalsAgainst: 12,
          goalDifference: 16,
          recentResults: const ['V', 'V', 'D', 'N', 'V'],
          scoreMarginDistribution: const {
            -2: 1,
            -1: 1,
            0: 2,
            1: 2,
            2: 2,
            3: 1,
            4: 1,
            6: 1,
          },
          bestWinStreak: const TeamStreak(
            length: 4,
            startDate: '2026-09-13',
            endDate: '2026-10-11',
          ),
          bestUnbeatenStreak: const TeamStreak(
            length: 6,
            startDate: '2026-09-13',
            endDate: '2026-11-08',
          ),
          worstLossStreak: const TeamStreak(
            length: 1,
            startDate: '2026-11-22',
            endDate: '2026-11-22',
          ),
          worstWinlessStreak: const TeamStreak(
            length: 2,
            startDate: '2026-12-06',
            endDate: '2026-12-13',
          ),
        );

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

List<StatisticsBadgeEmblemData> _b(
        String code, String emoji, String couleur, String cat,
        {String? metric,
        String? v,
        String? nom,
        bool star = false,
        int n = 1}) =>
    [
      StatisticsBadgeEmblemData(
          emoji: emoji,
          imageUrl: null,
          color: couleur,
          valueLabel: v,
          category: cat,
          hasStar: star,
          stars: n,
          descriptor: badgeDescriptorFor(
              code: code, metric: metric, category: cat, name: nom))
    ];

/// Les badges portés, à droite du nom.
final _portes = {
  'Corentin':
      _b('goals__25', '⚽', '#4FA9E8', 'all_time', metric: 'goals', v: '41'),
  'Hugo': _b('max_match_goals__3', '🎩', '#F1706E', 'faits_de_jeu',
      metric: 'max_match_goals'),
  'Karim': _b('title_top_scorer', '🥇', '#5FC9D9', 'palmares',
      metric: 'title_top_scorer', star: true, n: 2),
  'Gaël': _b('goals_season__5', '⚽', '#6E7A86', 'saison',
      metric: 'goals_season', v: '5'),
  'Pierre-Emmanuel': _b('matches_played__50', '👟', '#4FA9E8', 'all_time',
      metric: 'matches_played', v: '58'),
  'Théo': _b('custom_clutch', '⏱️', '#D7263D', 'faits_de_jeu', nom: 'Clutch'),
  'Samba': _b('matches_played__50', '👟', '#4FA9E8', 'all_time',
      metric: 'matches_played', v: '58'),
};

/// Les emojis, que l'essai n'affiche pas tout seul.
Widget _e(Widget page) => Builder(
    builder: (c) => Theme(
        data: Theme.of(c).copyWith(
            textTheme: Theme.of(c)
                .textTheme
                .apply(fontFamilyFallback: const ['Emoji'])),
        child: page));

List<Override> _r(_Stats stats) => [
      authControllerProvider.overrideWith((ref) => _Etat()),
      statisticsRepositoryProvider.overrideWithValue(stats),
      onlineStatusProvider.overrideWith((ref) => Stream.value(!stats.panne)),
      statisticsBadgeEmblemsProvider.overrideWith((ref) async => _portes),
      clubModulesProvider
          .overrideWith((ref) async => const ClubModules.allEnabled()),
      matchesControllerProvider.overrideWith((ref) => ListeDesMatchs([])),
      allHistoricalMatchesProvider.overrideWith((ref) => Stream.value([])),
    ];

void main() {
  photographie('statistiques', (t) async {
    for (final canal in ['connectivity', 'connectivity_status']) {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel('dev.fluttercommunity.plus/$canal'),
        (m) async => m.method == 'check' ? ['wifi'] : null,
      );
    }
    for (final (nom, partie, stats, h) in [
      ('stats', 'players', const _Stats(), 845.0),
      ('stats-vide', 'players', const _Stats(vide: true), 845.0),
      ('stats-panne', 'players', const _Stats(panne: true), 845.0),
      ('equipe', 'team', const _Stats(), 845.0),
      ('equipe-long', 'team', const _Stats(), 1500.0),
      ('equipe-vide', 'team', const _Stats(vide: true), 845.0),
    ]) {
      telephone(t, h);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        appli(
          _e(StatsHubPage(initialSection: partie)),
          onglet: 2,
          reglages: _r(stats),
        ),
      );
      await attends(t);
      await photo(t, nom);
      if (nom != 'stats') continue;
      await t.tap(find.text(nouveau ? 'Buts' : 'B'));
      await attends(t);
      await photo(t, 'stats-buts');
    }
  });
}
