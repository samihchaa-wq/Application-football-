import 'package:petit_filet/features/badges/presentation/badge_descriptor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('goalkeeper role badge has a dedicated descriptor', () {
    final descriptor = badgeDescriptorFor(code: 'role_goalkeeper');

    expect(descriptor.label, 'GARDIEN');
    expect(descriptor.period, isNull);
  });

  test('le nom d’un badge mystère est écrit en majuscules, accents compris',
      () {
    final descriptor = badgeDescriptorFor(
      code: 'custom_mal_chauff_1790198442991',
      category: 'faits_de_jeu',
      name: 'Mal échauffé',
    );

    expect(descriptor.label, 'MAL ÉCHAUFFÉ');
    expect(descriptor.period, isNull);
  });

  test('les titres de pronostics de fin de saison ont leur intitulé', () {
    final analyste = badgeDescriptorFor(metric: 'title_best_pred_player');
    expect(analyste.label, 'L’ANALYSTE');
    expect(analyste.period, 'SAISON');

    final cerveau = badgeDescriptorFor(metric: 'title_best_pred_overall');
    expect(cerveau.label, 'LE CERVEAU');
    expect(cerveau.period, 'SAISON');
  });

  test('les badges de fidélité comptent les jours sur l’appli', () {
    final descriptor = badgeDescriptorFor(
      code: 'app_days__20',
      metric: 'app_days',
      category: 'joueur_all_time',
      name: 'Jongle niveau 2',
    );

    expect(descriptor.label, 'JOURS');
    expect(descriptor.period, 'SUR L’APPLI');
  });

  test('badge du Ballon d’or : nom de la catégorie et année de la victoire',
      () {
    final descriptor = badgeDescriptorFor(
      code: 'ballondor_meilleur_joueur',
      category: 'faits_de_jeu',
      name: 'Trophée Yashin',
      year: 2024,
    );

    expect(descriptor.label, 'TROPHÉE YASHIN');
    expect(descriptor.period, '2024');
    expect(descriptor.compactTitle, isTrue);
  });
}
