// Les photos d'aujourd'hui : la saison, le récap de l'année et le Ballon d'or.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/admin_page.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';

import 'photo_outils.dart';

const _regles = <ClubRule>[
  ClubRule(
    key: 'wrapped_music',
    label: 'Bilan de saison : musique',
    description:
        'Jouer la musique pendant le bilan de fin de saison. Chaque joueur peut toujours couper le son.',
    unit: 'bool',
    group: 'Bilan de saison',
    defaultValue: 1,
    min: 0,
    max: 1,
    value: 1,
  ),
  ClubRule(
    key: 'wrapped_stats_mask',
    label: 'Bilan de saison : statistiques affichées',
    description:
        'Choisir les statistiques du bilan : matchs, résultats, pourcentage de victoires, buts, Homme du match, matchs sans encaisser, postes et polyvalence, réactivité et badges. Une catégorie minimum.',
    unit: 'mask',
    group: 'Bilan de saison',
    defaultValue: 511,
    min: 1,
    max: 65535,
    value: 65535,
  ),
  ClubRule(
    key: 'year_wrapped_open_now',
    label: 'Récap de l’année : ouvrir dès maintenant',
    description:
        'Rend le récap de l’année en cours visible tout de suite, même s’il reste des matchs à jouer. Il se met à jour après chaque compte rendu de match. Désactivé : il s’ouvre après le dernier match de l’année.',
    unit: 'bool',
    group: 'Bilan de saison',
    defaultValue: 0,
    min: 0,
    max: 1,
    value: 0,
  ),
  ClubRule(
    key: 'year_ceremony_enabled',
    label: 'Cérémonie Ballon d’or',
    description:
        'Active la cérémonie : chaque joueur vote pour les nominés des catégories que tu crées. Désactivé par défaut.',
    unit: 'bool',
    group: 'Bilan de saison',
    defaultValue: 0,
    min: 0,
    max: 1,
    value: 1,
  ),
  ClubRule(
    key: 'year_ceremony_days',
    label: 'Cérémonie : durée du vote',
    description:
        'Combien de jours le vote reste ouvert. L’administrateur peut aussi clôturer plus tôt.',
    unit: 'jours',
    group: 'Bilan de saison',
    defaultValue: 7,
    min: 1,
    max: 30,
    value: 7,
  ),
  ClubRule(
    key: 'year_ceremony_end_hour',
    label: 'Cérémonie : heure de fin du vote',
    description:
        'Heure (en France) à laquelle le vote se termine et les résultats sont dévoilés.',
    unit: 'h',
    group: 'Bilan de saison',
    defaultValue: 20,
    min: 0,
    max: 23,
    value: 20,
  ),
];

class _Club implements ClubRepository {
  @override
  Future<List<ClubRule>> fetchRules() async => _regles;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Ceremonie implements CeremonyRepository {
  @override
  Future<List<CeremonyCategorySetup>> adminSetup() async => [
        for (final (k, n, d) in const [
          ('g', 'But de l’année', 'Le plus beau but marqué cette année'),
          ('e', 'Révélation', 'Celui qu’on n’attendait pas'),
          ('m', 'Joueur de l’année', ''),
        ])
          CeremonyCategorySetup(
            key: k,
            label: n,
            hint: d,
            kind: 'general',
            auto: false,
            year: 2026,
          ),
      ];
  @override
  Future<CeremonyNominees> adminNominees(String c) async => CeremonyNominees(
        custom: true,
        players: [
          for (final (i, n) in const [
            'Adam Keller',
            'Driss Amrani',
            'Hugo Lefort',
            'Karim Benali',
            'Lucas Perrin',
            'Maximilien de la Roche-Vauvert',
            'Théo Marchand',
            'Yanis Costa',
          ].indexed)
            CeremonyPlayerChoice(id: '$i', name: n, nominated: i.isEven),
        ],
      );
  @override
  Future<CeremonyState> fetchState() async => const CeremonyState.off();
  @override
  Future<Map<String, CeremonyBadge>> adminBadges() async => const {};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  photographie('saison', (t) async {
    for (final (nom, ouverte) in [('saison', true), ('saison-aucune', false)]) {
      telephone(t, ouverte ? 1700 : 852);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        appli(
          const AdminSeasonPage(),
          onglet: 0,
          reglages: [
            clubRepositoryProvider.overrideWithValue(_Club()),
            ceremonyRepositoryProvider.overrideWithValue(_Ceremonie()),
            seasonArchiveBlockerProvider('s').overrideWith((ref) async => null),
            adminDashboardProvider.overrideWith(
              (ref) async => AdminDashboardData(
                profiles: const [],
                seasons: [
                  AdminSeasonItem(
                    id: 's',
                    name: '2026-2027',
                    status: ouverte ? 'open' : 'archived',
                  ),
                ],
                openSeasonId: ouverte ? 's' : null,
              ),
            ),
          ],
        ),
      );
      await attends(t);
      await photo(t, nom);
      if (ouverte) {
        await t.ensureVisible(find.text('Joueur de l’année'));
        await attends(t);
        await t.tap(find.text('Joueur de l’année'));
        await attends(t);
        await photo(t, 'saison-categorie');
        if (nouveau) {
          await t.tap(find.byTooltip('Retour').last);
          await attends(t);
          await t.ensureVisible(find.text('Statistiques affichées'));
          await attends(t);
          await t.tap(find.text('Statistiques affichées'));
          await attends(t);
          await photo(t, 'saison-stats');
        }
      }
    }
  });
  // Le badge du vainqueur, dessiné par l'appli : la maquette le reprend tel quel.
  photographie('embleme', (t) async {
    telephone(t, 900);
    const cle = Key('embleme');
    for (final (nom, titre) in const [
      ('but', 'BUT DE L’ANNÉE'),
      ('revelation', 'RÉVÉLATION'),
      ('joueur', 'JOUEUR DE L’ANNÉE'),
    ]) {
      await t.pumpWidget(
        appli(
          Builder(
            builder: (c) => Theme(
              data: Theme.of(c).copyWith(
                textTheme: Theme.of(c)
                    .textTheme
                    .apply(fontFamilyFallback: const ['Emoji']),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Center(
                  child: RepaintBoundary(
                    key: cle,
                    child: BadgeEmblem(
                      emoji: '🏆',
                      color: kBallonDorBadgeColorHex,
                      descriptor: BadgeDescriptor(titre, '2026', true),
                      size: 150,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await attends(t);
      final b = t.renderObject<RenderRepaintBoundary>(find.byKey(cle));
      await t.runAsync(() async {
        final o = await (await b.toImage(pixelRatio: 2))
            .toByteData(format: ui.ImageByteFormat.png);
        File('/tmp/refonte/avant/ballon-dor-$nom.png')
            .writeAsBytesSync(o!.buffer.asUint8List());
      });
    }
  });
}
