import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';

/// Provisoire : le nouvel avatar, dit à l'ancien dessin (l'accueil et le
/// profil), le temps qu'ils passent au nouveau personnage.
Map<String, Object> ancienDessin(Avatar a) {
  final coupe = a[TraitAvatar.bandeau] > 0
      ? 'Bandeau'
      : switch (a.valeur(TraitAvatar.coupe).dessin) {
          'aucune' || 'rase' => 'Rasé',
          'tresCourt' || 'waves' => 'Très court',
          'raie' || 'arriere' || 'ondule' || 'quiff' => 'Mèche',
          'bouclesCourt' || 'boucles' || 'twists' => 'Bouclé',
          'afroCourt' || 'afro' => 'Afro',
          'tresses' || 'locks' => 'Locks',
          'miLong' || 'carre' || 'long' || 'mulet' => 'Long',
          'queue' => 'Queue',
          'chignon' => 'Chignon',
          'crete' => 'Crête',
          _ => 'Court',
        };
  return {
    'peau': colorToHex(a.valeur(TraitAvatar.peau).teinte!).toLowerCase(),
    'cf': _coupes[coupe]!,
    'ch': colorToHex(a.valeur(TraitAvatar.cheveux).teinte!).toLowerCase(),
    'ba': const [0, 1, 1, 4, 4, 4, 4, 3, 3, 2][a[TraitAvatar.barbe]],
    'taille': a[TraitAvatar.taille],
    'corpulence': a[TraitAvatar.corpulence],
    'epaules': a[TraitAvatar.epaules],
  };
}

const _coupes = {
  'Rasé': 2,
  'Très court': 11,
  'Court': 0,
  'Mèche': 10,
  'Bouclé': 1,
  'Afro': 4,
  'Locks': 9,
  'Crête': 8,
  'Long': 5,
  'Queue': 3,
  'Chignon': 7,
  'Bandeau': 6,
};
