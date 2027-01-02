import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/visage_avatar.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/data/featured_badges_repository.dart';
import 'package:petit_filet/features/badges/data/statistics_badge_emblems_provider.dart';
import 'package:petit_filet/features/badges/domain/badge_admin_access.dart';
import 'package:petit_filet/features/badges/presentation/armoire_page.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/players/data/player_card_repository.dart';
import 'package:petit_filet/features/players/data/player_stat_ranking.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/players/presentation/player_card_page.dart';
import 'package:petit_filet/features/players/presentation/player_stat_ranking_page.dart';
import 'package:petit_filet/features/statistics/data/statistics_repository.dart';

/// La fiche joueur, les classements et l'armoire.
const _cle = (profileId: 'p1', fullName: 'Karim Ben', isGoalkeeper: false);

PlayerStatistics _joueur(String nom, int matchs, int buts, {int gagnes = 0}) =>
    PlayerStatistics(
      period: StatisticsPeriod.current,
      periodLabel: '2026-2027',
      rank: 1,
      displayOrder: 1,
      playerName: nom.split(' ').first,
      fullName: nom,
      profileId: nom == 'Karim Ben' ? 'p1' : nom,
      isGoalkeeper: false,
      matchesPlayed: matchs,
      wins: gagnes,
      draws: 0,
      losses: matchs - gagnes,
      goals: buts,
      assists: 0,
      hdm: 0,
      cleanSheets: 0,
    );

final _effectif = [
  _joueur('Karim Ben', 3, 2, gagnes: 3),
  _joueur('Hugo Roy', 8, 5, gagnes: 4),
];

BadgeDef _badge(String code, String nom, {bool secret = false}) => BadgeDef(
      code: code,
      name: nom,
      description: 'Ce qu’il faut faire.',
      emoji: 'x',
      imageUrl: null,
      color: null,
      family: 'joueur',
      kind: 'tier',
      category: 'saison',
      metric: secret ? null : 'goals_season',
      threshold: 5,
      sortOrder: 1,
      secret: secret,
    );

void main() {
  Future<void> ouvre(
    WidgetTester tester,
    Widget page, {
    PlayerCardDetails? fiche,
    Armoire? armoire,
    List<BadgeDef> catalogue = const [],
    Avatar? avatar,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1000, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clubModulesProvider.overrideWith(
            (ref) async => const ClubModules.allEnabled(),
          ),
          openSeasonIdProvider.overrideWith((ref) async => null),
          for (final p in StatisticsPeriod.values)
            statisticsPeriodProvider(p).overrideWith(
              (ref) async => StatisticsPeriodData(
                period: p,
                label: '2026-2027',
                players: _effectif,
              ),
            ),
          teamStatisticsPeriodProvider
              .overrideWith((ref, p) async => throw StateError('non lu')),
          playerCardDetailsProvider(_cle).overrideWith(
            (ref) async =>
                fiche ??
                PlayerCardDetails(
                  firstName: 'Karim',
                  photoUrl: null,
                  profileId: 'p1',
                  recentMatches: [
                    PlayerMatchLine(
                      matchId: 'm',
                      date: DateTime(DateTime.now().year, 11, 29),
                      opponentName: 'US Clairval',
                      ownScore: 4,
                      opponentScore: 0,
                      isHome: false,
                      matchType: 'championnat',
                      goals: 2,
                      assists: 1,
                      isManOfTheMatch: false,
                    ),
                  ],
                ),
          ),
          playerSeasonStatsProvider(_cle).overrideWith((ref) async => const []),
          playerCardBadgesProvider('p1').overrideWith((ref) async => const []),
          avatarDuJoueurProvider.overrideWith(
            (ref, id) async => avatar ?? (throw StateError('pas lu')),
          ),
          statisticsBadgeEmblemsProvider.overrideWith((ref) async => const {}),
          if (armoire != null)
            myArmoireProvider.overrideWith((ref) async => armoire),
          myFeaturedCodesProvider.overrideWith((ref) async => {'porte'}),
          canManageBadgesProvider.overrideWithValue(false),
          badgeCatalogProvider.overrideWith((ref) async => catalogue),
          badgeHoldersProvider.overrideWith((ref) async => const {}),
        ],
        child: MaterialApp(home: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('la fiche montre l’avatar du joueur', (tester) async {
    final sien = Avatar.base.avec(TraitAvatar.coupe, 1);
    await ouvre(tester, const PlayerCardPage(playerKey: _cle), avatar: sien);

    expect(tester.widget<VisageAvatar>(find.byType(VisageAvatar)).avatar, sien);
  });

  testWidgets('sans réponse, la fiche garde le visage de base', (tester) async {
    await ouvre(tester, const PlayerCardPage(playerKey: _cle));

    expect(tester.widget<VisageAvatar>(find.byType(VisageAvatar)).avatar,
        Avatar.base);
    expect(find.text('Karim'), findsOneWidget);
  });

  testWidgets('sans réponse, la fiche reprend le visage de la pelouse',
      (tester) async {
    final vu = Avatar.base.avec(TraitAvatar.coupe, 2);
    await ouvre(tester, PlayerCardPage(playerKey: _cle, avatarPelouse: vu));
    expect(tester.widget<VisageAvatar>(find.byType(VisageAvatar)).avatar, vu);
  });

  testWidgets('la fiche écrit les rangs et les matchs en mots', (tester) async {
    await ouvre(tester, const PlayerCardPage(playerKey: _cle));

    expect(find.text('Saison 2026-2027'), findsOneWidget);
    // Trois matchs seulement : ses moyennes ne sont pas classées.
    expect(find.text('Moins de 5 matchs'), findsNWidgets(2));
    expect(find.text('2e du club'), findsNWidgets(2));
    expect(find.text('Pas classé'), findsNWidgets(2));
    // Gagné 4-0 à l'extérieur : l'équipe qui reçoit d'abord.
    expect(find.text('0 – 4'), findsOneWidget);
    // Le résultat se lit à la couleur ; seul le lecteur d'écran le dit.
    expect(find.text('Gagné'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('0-4, Gagné')), findsOneWidget);
    expect(find.text('29 novembre'), findsOneWidget);
    expect(find.text('Championnat, extérieur'), findsWidgets);
    expect(find.text('2 buts'), findsOneWidget);
    expect(find.text('1 passe décisive'), findsOneWidget);
    expect(find.text('Aucun badge gagné pour l’instant.'), findsOneWidget);
  });

  testWidgets('sans aucun match : pas de fiche', (tester) async {
    await ouvre(
      tester,
      const PlayerCardPage(
        playerKey: _cle,
      ),
      fiche: const PlayerCardDetails(
        firstName: 'Karim',
        photoUrl: null,
        profileId: null,
        recentMatches: [],
      ),
    );
    expect(
      find.text('Aucun match suivi dans l’application pour l’instant.'),
      findsOneWidget,
    );
    // Sans compte, pas de badges.
    expect(find.text('Badges'), findsNothing);
  });

  testWidgets('le classement met à part ceux qui ont trop peu joué',
      (tester) async {
    await ouvre(
      tester,
      const PlayerStatRankingPage(
        stat: PlayerStat.winRate,
        initialPeriod: StatisticsPeriod.current,
        playerKey: _cle,
      ),
    );
    final note = tester.getCenter(find.text('Pas classés : moins de 5 matchs'));
    expect(tester.getCenter(find.text('Hugo')).dy, lessThan(note.dy));
    expect(tester.getCenter(find.text('Karim')).dy, greaterThan(note.dy));
    expect(find.text('–'), findsOneWidget);
  });

  testWidgets('l’armoire cache le nom d’un badge que personne n’a',
      (tester) async {
    await ouvre(
      tester,
      const ArmoirePage(),
      armoire: Armoire(
        validated: [
          ArmoireBadge(
            def: _badge('porte', 'Buteur'),
            state: BadgeState.validated,
            displayValue: 7,
          ),
        ],
        inProgress: const [],
        locked: [
          ArmoireBadge(
            def: _badge('custom_a', 'Secret', secret: true),
            state: BadgeState.locked,
          ),
        ],
      ),
    );
    expect(find.text('Arboré'), findsOneWidget);
    expect(find.text('Mystère'), findsOneWidget);
    expect(find.text('Secret'), findsNothing);
    expect(find.text('1 badge'), findsNWidgets(2));

    await tester.tap(find.text('Buteur'));
    await tester.pumpAndSettle();
    expect(find.text('Personne ne l’a encore obtenu'), findsOneWidget);
    expect(find.text('Ne plus arborer'), findsOneWidget);
  });

  testWidgets('l’armoire compte les jours sur l’appli', (tester) async {
    final jours = [
      for (final (i, (seuil, nom)) in const [
        (10, 'Jongle niveau 1'),
        (20, 'Jongle niveau 2'),
        (50, 'Jongle niveau 3'),
        (100, 'Jongle niveau 4'),
      ].indexed)
        BadgeDef(
          code: 'app_days__$seuil',
          name: nom,
          description: 'Se connecter $seuil jours sur l’appli.',
          emoji: 'x',
          imageUrl: null,
          color: null,
          family: 'joueur',
          kind: 'tier',
          category: 'joueur_all_time',
          metric: 'app_days',
          threshold: seuil,
          sortOrder: 90 + i,
          auto: true,
        ),
    ];
    await ouvre(
      tester,
      const ArmoirePage(),
      catalogue: jours,
      armoire: buildArmoire(
        catalog: jours,
        earnedAt: {'app_days__10': DateTime(2026, 12, 20)},
        featuredCodes: const {},
        seenCodes: const {'app_days__10'},
        metrics: const {'app_days': 14},
        displayMetrics: const {'app_days': 14},
        starCounts: const {},
      ),
    );

    expect(find.text('Jongle niveau 1'), findsOneWidget);
    expect(find.text('Jours sur l’appli'), findsNothing);
    expect(find.text('Jongle niveau 2'), findsOneWidget);
    expect(find.text('14 sur 20'), findsOneWidget);

    // Tous les paliers, sous le même nom.
    await tester.tap(find.text('Jongle niveau 2'));
    await tester.pumpAndSettle();
    expect(find.text('Jours sur l’appli'), findsOneWidget);
    expect(find.text('Jongle niveau 4'), findsOneWidget);
  });
}
