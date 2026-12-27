// Les photos d'aujourd'hui : la gestion des badges par l'administrateur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/badges/data/badge_admin_repository.dart';
import 'package:petit_filet/features/badges/data/badge_repository.dart';
import 'package:petit_filet/features/badges/presentation/badge_admin_page.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem.dart';

import 'photo_outils.dart';

BadgeDef _b(String code, String nom, String dit, String emoji, String? couleur,
        {String cat = 'saison',
        String? metric,
        int? seuil,
        bool star = false,
        bool secret = false,
        String? regle,
        bool auto = false,
        String kind = 'tier'}) =>
    BadgeDef(
      code: code,
      name: nom,
      description: dit,
      emoji: emoji,
      imageUrl: null,
      color: couleur,
      family: 'joueur',
      kind: kind,
      category: cat,
      metric: metric,
      threshold: seuil,
      sortOrder: 1,
      hasStar: star,
      secret: secret,
      auto: auto,
      autoRule: regle,
    );

const _faits = 'faits_de_jeu';
final _mysteres = [
  _b(
      'custom_boulette',
      'La Boulette',
      'Envoyer involontairement le ballon dans les cages de sa propre équipe.',
      '🫣',
      '#D7263D',
      cat: _faits,
      kind: 'custom'),
  _b(
      'custom_boucher',
      'Le Boucher',
      'Commettre une faute entraînant un penalty pour l’équipe adverse.',
      '🔪',
      '#D7263D',
      cat: _faits,
      kind: 'custom'),
  _b(
      'custom_plongeur',
      'Le Plongeur',
      'Subir une faute dans la surface permettant à son équipe d’obtenir un penalty.',
      '🤿',
      '#D7263D',
      cat: _faits,
      kind: 'custom'),
  _b(
      'custom_clutch',
      'Clutch',
      'Marquer dans les dernières minutes le but qui offre définitivement la victoire à son équipe.',
      '🥵',
      '#D7263D',
      cat: _faits,
      kind: 'custom',
      regle: 'clutch'),
];
final _communs = [
  _b('role_goalkeeper', 'Gardien',
      'Exercer officiellement la fonction de gardien du club.', '🧤', '#4FA9E8',
      cat: 'all_time', kind: 'custom'),
  _b('goals_season__5', 'Première gâchette',
      'Marquer 5 buts au cours d’une même saison.', '⚽', '#6E7A86',
      metric: 'goals_season', seuil: 5, auto: true),
  _b('goals_season__10', 'Finisseur',
      'Marquer 10 buts au cours d’une même saison.', '⚽', '#B87333',
      metric: 'goals_season', seuil: 10, auto: true),
  _b('goals_season__20', 'Artilleur',
      'Marquer 20 buts au cours d’une même saison.', '⚽', '#C4CBD4',
      metric: 'goals_season', seuil: 20, auto: true),
  _b('goals_season__30', 'Goleador',
      'Marquer 30 buts au cours d’une même saison.', '⚽', '#E3B23C',
      metric: 'goals_season', seuil: 30, auto: true, star: true),
];

class _Depot implements BadgeAdminRepository {
  @override
  Future<Set<String>> fetchAwardees(String badgeCode) async =>
      switch (badgeCode) {
        'custom_boulette' => {'p4', 'p8'},
        'role_goalkeeper' => {'p5'},
        _ => {'p1'},
      };
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _r = <Override>[
  badgeCatalogProvider.overrideWith((ref) async => [..._communs, ..._mysteres]),
  badgeAdminRepositoryProvider.overrideWithValue(_Depot()),
  adminPeopleProvider.overrideWith((ref) async => const [
        AdminPerson(id: 'p2', name: 'Adam Keller'),
        AdminPerson(id: 'p3', name: 'Driss Amrani'),
        AdminPerson(id: 'p4', name: 'Hugo Lefort'),
        AdminPerson(id: 'p1', name: 'Karim Benali'),
        AdminPerson(id: 'p5', name: 'Lucas Perrin', isGoalkeeper: true),
        AdminPerson(id: 'p6', name: 'Maximilien de la Roche-Vauvert'),
        AdminPerson(id: 'p7', name: 'Théo Marchand'),
        AdminPerson(id: 'p8', name: 'Yanis Costa'),
      ]),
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
  photographie('badges', (t) async {
    telephone(t);
    await t
        .pumpWidget(appli(_e(const BadgeAdminPage()), onglet: 0, reglages: _r));
    await attends(t);
    await photo(t, 'badges-mysteres');
    await t.tap(find.text('Communs'));
    await attends(t);
    await photo(t, 'badges-communs');
    await t.tap(find.text('Finisseur').first);
    await attends(t);
    await photo(t, 'badges-fiche');
    if (nouveau) {
      Future<void> touche(Finder f) async {
        await t.ensureVisible(f);
        await t.tap(f);
        await attends(t);
      }

      Future<void> retour() async {
        await t.tap(find.byTooltip('Retour').last);
        await attends(t);
      }

      await touche(find.text('Nom et descriptif'));
      await photo(t, 'badges-texte');
      feuilleBoutons(t, 326);
      await touche(find.text('Annuler'));
      await touche(find.text('Nombre à atteindre'));
      await photo(t, 'badges-seuil');
      feuilleBoutons(t, 308);
      // Hors des paliers voisins : la feuille reste, et dit pourquoi.
      await t.enterText(find.byKey(const Key('badge-threshold-field')), '40');
      await touche(find.text('Enregistrer'));
      await photo(t, 'badges-seuil-refus');
      expect(find.text('Choisis un nombre entre 6 et 19.'), findsOneWidget);
      await touche(find.text('Annuler'));
      await retour();
      await touche(find.text('Gardien').first);
      await touche(find.text('Décerner ce badge'));
      expect(
        find.text('Tous les gardiens ont déjà ce badge'),
        findsOneWidget,
      );
      await photo(t, 'badges-decerne-a-tous');
      await retour();
      await retour();
      await touche(find.text('Mystères'));
      await touche(find.text('La Boulette'));
      await touche(find.text('Décerner ce badge'));
      await photo(t, 'badges-decerner');
      await touche(find.text('Décerner').first);
      await photo(t, 'badges-donne');
      question(t, 188);
      await touche(find.text('Annuler'));
      await retour();
      await retour();
      await touche(find.text('Créer'));
      await photo(t, 'badges-creer');
      await touche(find.text('Créer le badge'));
      expect(find.text('Donne un nom au badge.'), findsOneWidget);
      expect(find.text('Choisis d’abord une image.'), findsOneWidget);
      await photo(t, 'badges-refus');
      return;
    }
    await t.tap(find.text('Seuil : 10'));
    await attends(t);
    await photo(t, 'badges-seuil');
    await t.tap(find.text('Annuler'));
    await attends(t);
    await t.ensureVisible(find.text('Décerner ce badge'));
    await t.tap(find.text('Décerner ce badge'));
    await attends(t);
    await photo(t, 'badges-decerner');
    await t.tapAt(const Offset(200, 60));
    await attends(t);
    await t.tap(find.text('Créer'));
    await attends(t);
    await photo(t, 'badges-creer');
  });
  // Les badges eux-mêmes, dessinés par l'appli : la maquette les reprend tels quels.
  photographie('emblemes', (t) async {
    telephone(t, 900);
    final tous = <String, BadgeDef>{
      'boulette': _mysteres[0],
      'boucher': _mysteres[1],
      'plongeur': _mysteres[2],
      'gardien': _communs[0],
      'neuf': _b('custom_neuf', 'Nom du badge', '', '🏅', kCustomBadgeColorHex),
    };
    for (final e in tous.entries) {
      final d = e.value;
      const cle = Key('embleme');
      await t.pumpWidget(appli(_e(Material(
          type: MaterialType.transparency,
          child: Center(
              child: RepaintBoundary(
                  key: cle,
                  child: BadgeEmblem(
                    emoji: d.emoji,
                    color: d.color,
                    baremeLabel: baremeLabelFor(d.metric, d.threshold),
                    descriptor: badgeDescriptorFor(
                        code: d.code,
                        metric: d.metric,
                        category: d.category,
                        name: d.name),
                    showStar: d.hasStar,
                    size: 124,
                  )))))));
      await attends(t);
      await photo(t, 'admin-embleme-${e.key}');
    }
  });
}
