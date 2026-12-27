// La fiche joueur, le classement d'une statistique et l'armoire à badges.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/data/featured_badges_repository.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/domain/badge_admin_access.dart';
import 'package:petit_filet/features/badges/presentation/armoire_page.dart';
import 'package:petit_filet/features/badges/presentation/badge_descriptor.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:petit_filet/features/players/data/player_stat_ranking.dart';
import 'package:petit_filet/features/players/presentation/player_card_page.dart';
import 'package:petit_filet/features/players/presentation/player_stat_ranking_page.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;

import 'photo_outils.dart';

const _cle = (profileId: 'p1', fullName: 'Karim Benali', isGoalkeeper: false);

PlayerStatistics _j(StatisticsPeriod p, String nom, int j, int v, int n, int b,
        int pd, int hdm,
        [String? id]) =>
    PlayerStatistics(
      period: p,
      periodLabel: '',
      rank: 1,
      displayOrder: 1,
      playerName: nom.split(' ').first,
      fullName: nom,
      profileId: id,
      isGoalkeeper: false,
      matchesPlayed: j,
      wins: v,
      draws: n,
      losses: j - v - n,
      goals: b,
      assists: pd,
      hdm: hdm,
      cleanSheets: 0,
    );

List<PlayerStatistics> _effectif(StatisticsPeriod p) => switch (p) {
      StatisticsPeriod.allTime => [
          _j(p, 'Karim Benali', 58, 34, 9, 41, 6, 9, 'p1'),
          _j(p, 'Hugo Lefort', 71, 42, 12, 45, 2, 7),
          _j(p, 'Théo Marchand', 90, 52, 14, 12, 5, 4),
        ],
      StatisticsPeriod.previous => [
          _j(p, 'Karim Benali', 22, 13, 3, 17, 0, 4, 'p1'),
          _j(p, 'Hugo Lefort', 20, 12, 3, 14, 0, 3),
        ],
      _ => [
          _j(p, 'Karim Benali', 10, 6, 2, 7, 2, 3, 'p1'),
          _j(p, 'Hugo Lefort', 9, 6, 1, 9, 1, 2),
          _j(p, 'Théo Marchand', 10, 6, 2, 4, 5, 1),
          _j(p, 'Maximilien Roche-Vauvert', 9, 5, 2, 4, 3, 0),
          _j(p, 'Driss Amrani', 8, 5, 1, 3, 0, 1),
          _j(p, 'Yanis Costa', 7, 4, 1, 2, 4, 0),
          _j(p, 'Lucas Perrin', 9, 5, 2, 1, 1, 0),
          _j(p, 'Mathis Garnier', 6, 3, 1, 1, 0, 0),
          _j(p, 'Adam Keller', 3, 3, 0, 1, 0, 0),
          _j(p, 'Noé Vasseur', 8, 4, 2, 0, 1, 0),
          _j(p, 'Enzo Moretti', 2, 1, 0, 0, 0, 0),
        ],
    };

PlayerMatchLine _m(String nom, DateTime d, int nous, int eux,
        {bool chez = true,
        int b = 0,
        int p = 0,
        bool h = false,
        String type = 'championnat'}) =>
    PlayerMatchLine(
      matchId: nom,
      date: d,
      opponentName: nom,
      ownScore: nous,
      opponentScore: eux,
      isHome: chez,
      matchType: type,
      goals: b,
      assists: p,
      isManOfTheMatch: h,
    );

BadgeDef _b(String code, String nom, String dit, String emoji, String? couleur,
        {String cat = 'saison',
        String? metric,
        int? seuil,
        bool star = false,
        bool secret = false,
        bool auto = false}) =>
    BadgeDef(
      code: code,
      name: nom,
      description: dit,
      emoji: emoji,
      imageUrl: null,
      color: couleur,
      family: 'joueur',
      kind: 'tier',
      category: cat,
      metric: metric,
      threshold: seuil,
      sortOrder: 1,
      hasStar: star,
      secret: secret,
      auto: auto,
    );

final _gachette = _b('goals_season__5', 'Première gâchette',
    'Marquer 5 buts au cours d’une même saison.', '⚽', '#6E7A86',
    metric: 'goals_season', seuil: 5);
final _fidele = _b('matches_played__50', 'Fidèle',
    'Atteindre 50 matchs joués avec le club.', '👟', '#4FA9E8',
    cat: 'all_time', metric: 'matches_played', seuil: 50);
final _triple = _b('max_match_goals__3', 'Triplé',
    'Marquer exactement trois buts au cours d’un même match.', '🎩', '#F1706E',
    cat: 'faits_de_jeu', metric: 'max_match_goals');
final _machine = _b(
    'title_top_scorer',
    'Meilleur buteur',
    'Terminer une saison en étant le joueur ayant marqué le plus grand nombre de buts.',
    '🥇',
    '#5FC9D9',
    cat: 'palmares',
    metric: 'title_top_scorer',
    star: true);
final _confirme = _b('goals__25', 'Buteur confirmé',
    'Atteindre 25 buts marqués avec le club.', '⚽', '#4FA9E8',
    cat: 'all_time', metric: 'goals', seuil: 25);
final _clutch = _b(
    'custom_clutch',
    'Clutch',
    'Marquer le but de la victoire dans les cinq dernières minutes.',
    '⏱️',
    '#D7263D',
    cat: 'faits_de_jeu',
    secret: true);

/// Les quatre badges des jours où il a ouvert l'appli.
final _jours = [
  for (final (n, nom, geste, couleur) in const [
    (10, 'Apprenti jongleur', 'ne fait plus tomber le ballon', '#4FA9E8'),
    (20, 'Jongleur', 'jongle aussi de la tête et de la cuisse', '#1E3A8A'),
    (50, 'Technicien', 'jongle aussi du talon et de l’épaule', '#7C3AED'),
    (
      100,
      'Magicien du ballon',
      'apprend le contrôle de la nuque et le tour du monde',
      '#1C1C24'
    ),
  ])
    _b('app_days__$n', nom,
        'Ouvrir l’appli $n jours différents. Ton avatar $geste.', '🤹', couleur,
        cat: 'joueur_all_time',
        metric: 'app_days',
        seuil: n,
        star: n == 100,
        auto: true),
];
final _boucher = _b('custom_boucher', 'Le Boucher',
    'Commettre une faute qui donne un penalty à l’adversaire.', '🪓', '#D7263D',
    cat: 'faits_de_jeu', secret: true);

ArmoireBadge _a(BadgeDef d, BadgeState s,
        {int? c,
        int? t,
        int? v,
        bool neuf = false,
        bool connu = false,
        int etoiles = 1}) =>
    ArmoireBadge(
      def: d,
      state: s,
      current: c,
      target: t,
      displayValue: v,
      isNew: neuf,
      knownToClub: connu,
      stars: etoiles,
    );

final _gagnes = [
  _a(_machine, BadgeState.validated, etoiles: 2),
  _a(_triple, BadgeState.validated, neuf: true),
  _a(_gachette, BadgeState.validated, v: 7),
  _a(_fidele, BadgeState.validated, v: 58),
  _a(_confirme, BadgeState.validated, v: 41),
  _a(_clutch, BadgeState.validated),
  _a(_jours[0], BadgeState.validated, v: 14),
];

final _armoire = Armoire(
  validated: _gagnes,
  inProgress: [
    _a(_jours[1], BadgeState.inProgress, c: 14, t: 20, v: 14),
    _a(
        _b(
            'matches_played_season__15',
            'Habitué',
            'Participer à 15 matchs au cours d’une même saison.',
            '👟',
            '#6E7A86',
            metric: 'matches_played_season',
            seuil: 15),
        BadgeState.inProgress,
        c: 10,
        t: 15,
        v: 10),
    _a(
        _b('goals_season__10', 'Finisseur',
            'Marquer 10 buts au cours d’une même saison.', '⚽', '#B87333',
            metric: 'goals_season', seuil: 10),
        BadgeState.inProgress,
        c: 7,
        t: 10,
        v: 7),
    _a(
        _b('goals__50', 'Canonnier', 'Atteindre 50 buts marqués avec le club.',
            '⚽', '#1E3A8A',
            cat: 'all_time', metric: 'goals', seuil: 50),
        BadgeState.inProgress,
        c: 41,
        t: 50,
        v: 41),
  ],
  locked: [
    _a(_boucher, BadgeState.locked, connu: true),
    for (var i = 0; i < 5; i++)
      _a(_b('custom_x$i', 'x', '', '❓', null, secret: true), BadgeState.locked),
  ],
);

List<Override> _r({
  bool vide = false,
  bool admin = false,
  bool debut = false,
  bool rien = false,
}) =>
    [
      clubModulesProvider
          .overrideWith((ref) async => const ClubModules.allEnabled()),
      for (final p in StatisticsPeriod.values) ...[
        statisticsPeriodProvider(p).overrideWith((ref) async =>
            StatisticsPeriodData(
                period: p,
                label: switch (p) {
                  StatisticsPeriod.current => '2026-2027',
                  StatisticsPeriod.previous => '2025-2026',
                  _ => p.fallbackLabel,
                },
                players: rien || (debut && p == StatisticsPeriod.current)
                    ? const []
                    : _effectif(p))),
      ],
      playerCardDetailsProvider(_cle)
          .overrideWith((ref) async => PlayerCardDetails(
                firstName: rien ? null : 'Karim',
                nickname: 'Le Renard',
                photoUrl: null,
                profileId: 'p1',
                recentMatches: [
                  _m('Racing Corvenoire', DateTime(2026, 12, 20), 3, 1,
                      b: 2, h: true),
                  _m('FC Pont-Merlan', DateTime(2026, 12, 13), 1, 1,
                      chez: false, p: 1),
                  _m('Olympique de Saint-Aubin-les-Tilleuls',
                      DateTime(2026, 12, 6), 0, 2,
                      type: 'amical'),
                  _m('US Clairval', DateTime(2026, 11, 29), 4, 0,
                      b: 1, chez: false),
                  _m('AS Montcornu', DateTime(2026, 11, 22), 2, 1, b: 1, p: 1),
                ],
              )),
      playerSeasonStatsProvider(_cle).overrideWith((ref) async => const [
            PlayerSeasonStats(
                seasonName: '2024-2025',
                isCurrent: false,
                matchesPlayed: 26,
                wins: 15,
                draws: 4,
                losses: 7,
                goals: 17,
                hdm: 2),
            PlayerSeasonStats(
                seasonName: '2025-2026',
                isCurrent: false,
                matchesPlayed: 22,
                wins: 13,
                draws: 3,
                losses: 6,
                goals: 17,
                hdm: 4),
            PlayerSeasonStats(
                seasonName: '2026-2027',
                isCurrent: true,
                matchesPlayed: 10,
                wins: 6,
                draws: 2,
                losses: 2,
                goals: 7,
                hdm: 3),
          ]),
      statisticsBadgeEmblemsProvider.overrideWith((ref) async => {
            if (!debut)
              'p1': const [
                StatisticsBadgeEmblemData(
                  emoji: '🥇',
                  imageUrl: null,
                  color: '#5FC9D9',
                  valueLabel: null,
                  descriptor: BadgeDescriptor('MACHINE À BUTS', 'SAISON'),
                  hasStar: true,
                  stars: 2,
                  category: 'palmares',
                ),
              ],
          }),
      playerCardBadgesProvider('p1')
          .overrideWith((ref) async => debut ? const [] : _gagnes),
      myArmoireProvider.overrideWith((ref) async => vide
          ? const Armoire(validated: [], inProgress: [], locked: [])
          : _armoire),
      myFeaturedCodesProvider.overrideWith((ref) async => {'title_top_scorer'}),
      badgeCatalogProvider.overrideWith((ref) async => _jours),
      badgeHoldersProvider.overrideWith((ref) async => {
            'max_match_goals__3': const [
              BadgeHolder(profileId: 'p1', name: 'Karim'),
              BadgeHolder(profileId: 'p2', name: 'Hugo'),
            ],
            'custom_boucher': const [
              BadgeHolder(profileId: 'p4', name: 'Yanis'),
            ],
            'title_top_scorer': const [
              BadgeHolder(profileId: 'p1', name: 'Karim'),
            ],
          }),
      supabaseClientProvider.overrideWithValue(
        SupabaseClient('https://exemple.supabase.co', 'x',
            authOptions: const AuthClientOptions(autoRefreshToken: false)),
      ),
      isAdminViewProvider.overrideWithValue(admin),
      canManageBadgesProvider.overrideWithValue(admin),
      teamStatisticsPeriodProvider
          .overrideWith((ref, p) async => throw StateError('non lu')),
    ];

/// Les emojis, que l'essai n'affiche pas tout seul.
Widget _e(Widget page) => Builder(
    builder: (c) => Theme(
        data: Theme.of(c).copyWith(
            textTheme: Theme.of(c)
                .textTheme
                .apply(fontFamilyFallback: const ['Emoji'])),
        child: page));

void main() {
  Future<void> ouvre(
    WidgetTester t,
    Widget page,
    String nom, {
    List<Override>? reglages,
    double hauteur = 845,
    int onglet = 2,
  }) async {
    telephone(t, hauteur);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
        appli(_e(page), onglet: onglet, reglages: reglages ?? _r()));
    await attends(t);
    await photo(t, nom);
  }

  photographie('joueur', (t) async {
    const fiche = PlayerCardPage(playerKey: _cle);
    await ouvre(t, fiche, 'joueur', hauteur: 2400);
    // « Nouveau » se dit dans l'armoire, pas sur la fiche.
    if (nouveau) expect(find.text('Nouveau'), findsNothing);
    await t.tap(find.text('Carrière'));
    await attends(t);
    await photo(t, 'joueur-carriere');
    await ouvre(t, fiche, 'joueur-debut',
        reglages: _r(debut: true), hauteur: 1500);
    await ouvre(t, fiche, 'joueur-rien', reglages: _r(rien: true));
  });
  photographie('classement', (t) async {
    for (final (stat, periode, nom) in [
      (PlayerStat.goals, StatisticsPeriod.current, 'buts'),
      (PlayerStat.winRate, StatisticsPeriod.current, 'victoires'),
      (PlayerStat.assists, StatisticsPeriod.previous, 'passes'),
    ]) {
      await ouvre(
        t,
        PlayerStatRankingPage(
            stat: stat, initialPeriod: periode, playerKey: _cle),
        'classement-$nom',
      );
    }
  });
  photographie('armoire', (t) async {
    await ouvre(t, const ArmoirePage(), 'armoire', hauteur: 1500, onglet: 0);
    if (nouveau) {
      Future<void> feuille(String badge, String nom) async {
        await t.ensureVisible(find.text(badge).first);
        await t.tap(find.text(badge).first);
        await attends(t);
        await photo(t, nom);
        await t.ensureVisible(find.text('Fermer'));
        await t.tap(find.text('Fermer'));
        await attends(t);
      }

      await feuille('Triplé', 'armoire-badge');
      await feuille('Meilleur buteur', 'armoire-porte');
      await feuille('Le Boucher', 'armoire-boucher');
    }
    await t.tap(find.text('Jongleur'));
    await attends(t);
    await photo(t, 'armoire-jours');
    await ouvre(t, const ArmoirePage(), 'armoire-admin',
        onglet: 0, reglages: _r(admin: true));
    await t.tap(find.text('Apprenti jongleur'), warnIfMissed: false);
    await attends(t);
    await photo(t, 'armoire-jours-badge');
    await ouvre(t, const ArmoirePage(), 'armoire-vide',
        onglet: 0, reglages: _r(vide: true));
  });
}
