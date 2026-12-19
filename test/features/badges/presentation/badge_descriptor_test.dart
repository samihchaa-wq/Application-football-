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

  test('badge du Ballon d’or : nom de la catégorie et année en dessous', () {
    final descriptor = badgeDescriptorFor(
      code: 'ballondor_meilleur_joueur',
      category: 'faits_de_jeu',
      name: 'Trophée Yashin',
    );

    expect(descriptor.label, 'TROPHÉE YASHIN');
    expect(descriptor.period, '${DateTime.now().year}');
    expect(descriptor.compactTitle, isTrue);
  });
}
