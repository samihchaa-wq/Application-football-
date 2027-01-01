// Les photos d'aujourd'hui : la saison, le récap de l'année et le Ballon d'or.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/admin_page.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/season_wrapped/data/ceremony_repository.dart';

import 'accueil_outils.dart' show onEst;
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
        'Activé : le récap de l’année est visible par tous les joueurs. Désactivé : il s’ouvre tout seul du 20 décembre à 12 h au 31 décembre à 23 h 59.',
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
  _Club({this.ballon = true});
  final bool ballon;
  @override
  Future<List<ClubRule>> fetchRules() async => [
        for (final r in _regles)
          if (r.key == 'year_ceremony_enabled' && !ballon)
            ClubRule(
              key: r.key,
              label: r.label,
              description: r.description,
              unit: r.unit,
              group: r.group,
              defaultValue: r.defaultValue,
              min: r.min,
              max: r.max,
              value: 0,
            )
          else
            r,
      ];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _joueurs = [
  'Adam Keller',
  'Driss Amrani',
  'Hugo Lefort',
  'Karim Benali',
  'Lucas Perrin',
  'Maximilien de la Roche-Vauvert',
  'Théo Marchand',
  'Yanis Costa',
];

const _nomines = {
  'g': ['Hugo Lefort', 'Karim Benali', 'Yanis Costa'],
  'e': ['Adam Keller', 'Driss Amrani'],
  'm': ['Hugo Lefort', 'Karim Benali', 'Théo Marchand', 'Lucas Perrin'],
};

class _Ceremonie implements CeremonyRepository {
  _Ceremonie({this.clos = false});
  final bool clos;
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
          for (final n in _joueurs)
            CeremonyPlayerChoice(
              id: n,
              name: n,
              nominated: _nomines[c]!.contains(n),
            ),
        ],
      );
  @override
  Future<CeremonyState> fetchState() async => clos
      ? const CeremonyState(enabled: true, year: 2026, phase: 'closed')
      : const CeremonyState.off();
  @override
  Future<int> adminCategoryVoteCount(String c) async => 14;
  @override
  Future<Map<String, CeremonyBadge>> adminBadges() async => const {};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  Future<void> ouvre(
    WidgetTester t, {
    double haut = 1700,
    bool ouverte = true,
    bool ballon = true,
    bool clos = false,
    String? bloque,
  }) async {
    telephone(t, haut);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      appli(
        const AdminSeasonPage(),
        onglet: 0,
        reglages: [
          clubRepositoryProvider.overrideWithValue(_Club(ballon: ballon)),
          ceremonyRepositoryProvider.overrideWithValue(_Ceremonie(clos: clos)),
          seasonArchiveBlockerProvider('s').overrideWith((ref) async => bloque),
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
  }

  Future<void> touche(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await attends(t, 3);
    await t.tap(f);
    await attends(t);
  }

  photographie('saison', (t) async {
    onEst(DateTime(2026, 12, 28, 12));
    await ouvre(t);
    await photo(t, 'saison');
    await touche(t, find.text('Catégories et nominés'));
    await photo(t, 'saison-categories');
    await touche(t, find.text('Joueur de l’année'));
    await photo(t, 'saison-categorie');
    await touche(t, find.text('Supprimer cette catégorie'));
    await photo(t, 'saison-supprime');
    question(t, 190);
    await touche(t, find.text('Annuler'));
    await t.tap(find.byTooltip('Retour').last);
    await attends(t);
    await touche(t, find.text('Changer l’ordre'));
    await photo(t, 'saison-ordre');
    await t.tap(find.byTooltip('Retour').last);
    await attends(t);
    await touche(t, find.text('Statistiques affichées'));
    await photo(t, 'saison-stats');
    await t.tap(find.byTooltip('Retour').last);
    await attends(t);
    await touche(t, find.text('Finir la saison'));
    await photo(t, 'saison-finir');
    question(t, 209);
    // Le rouge de la maquette, écrit en blanc.
    final mot = find.text('Finir la saison').last;
    expect(
      DefaultTextStyle.of(t.element(mot)).style.color,
      const Color(0xFFFFFFFF),
    );
    await touche(t, find.text('Annuler'));
    await touche(t, find.text('Vote'));
    await photo(t, 'saison-vote');
    await touche(t, find.text('Clôturer le vote maintenant'));
    await photo(t, 'saison-clot');
    question(t, 188);
    await touche(t, find.text('Annuler'));
    await ouvre(t, haut: 852, ouverte: false, ballon: false);
    await photo(t, 'saison-aucune');
    await touche(t, find.text('Créer une saison'));
    await photo(t, 'saison-nouvelle');
    feuilleBoutons(t, 233);
  });

  photographie('saison, le reste', (t) async {
    onEst(DateTime(2027, 6, 21, 12));
    await ouvre(t);
    await photo(t, 'saison-bientot-finie');
    onEst(DateTime(2026, 12, 28, 12));
    await ouvre(
      t,
      bloque: 'Impossible pour l’instant : 2 matchs ne sont pas terminés.',
    );
    await photo(t, 'saison-bloquee');
    await ouvre(t, ballon: false);
    await photo(t, 'saison-sans-ballon');
    // Les nominés se préparent avant d'ouvrir le vote ; rien à clôturer.
    expect(find.text('Catégories et nominés'), findsOneWidget);
    await touche(t, find.text('Vote'));
    expect(find.text('Durée du vote'), findsOneWidget);
    expect(find.text('Clôturer le vote maintenant'), findsNothing);
    await ouvre(t, clos: true);
    await touche(t, find.text('Catégories et nominés'));
    await touche(t, find.text('Joueur de l’année'));
    await photo(t, 'saison-vote-termine');
    expect(find.text('Adam Keller'), findsNothing);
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
      await photo(t, 'ballon-dor-$nom');
    }
  });
}
