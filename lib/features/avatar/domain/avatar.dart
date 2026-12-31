import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Une valeur qu'on peut choisir : ce que reçoit le dessin, et son nom à
/// l'écran. Une [teinte] se montre en rond de couleur, le reste en image.
@immutable
class ValeurAvatar {
  const ValeurAvatar(this.dessin, this.nom, [this.teinte]);

  final Object? dessin;
  final String nom;
  final Color? teinte;
}

typedef _V = ValeurAvatar;

/// Tout ce qu'on peut changer sur son avatar.
///
/// Le rang d'un trait et celui de ses valeurs sont enregistrés tels quels : on
/// ajoute à la fin, on ne déplace et on ne retire jamais rien.
enum TraitAvatar {
  peau('peau', 'Peau', 1, [
    _V(0, 'Teinte 1 sur 8', Color(0xFFF7D5B4)),
    _V(1, 'Teinte 2 sur 8', Color(0xFFF1BD88)),
    _V(2, 'Teinte 3 sur 8', Color(0xFFDD9D68)),
    _V(3, 'Teinte 4 sur 8', Color(0xFFC68250)),
    _V(4, 'Teinte 5 sur 8', Color(0xFFA5683F)),
    _V(5, 'Teinte 6 sur 8', Color(0xFF85502F)),
    _V(6, 'Teinte 7 sur 8', Color(0xFF633A22)),
    _V(7, 'Teinte 8 sur 8', Color(0xFF4A2B1B)),
  ]),
  visage('visage', 'Forme du visage', 0, [
    _V('ovale', 'Ovale'),
    _V('rond', 'Rond'),
    _V('carre', 'Carré'),
    _V('long', 'Long'),
    _V('coeur', 'Cœur'),
    _V('fin', 'Fin'),
  ]),
  yeux('yeux', 'Forme', 0, [
    _V('amande', 'Amande'),
    _V('ronds', 'Ronds'),
    _V('grands', 'Grands'),
    _V('rieurs', 'Rieurs'),
    _V('doux', 'Doux'),
    _V('vifs', 'Vifs'),
  ]),
  iris('iris', 'Couleur', 0, [
    _V('marron', 'Marron', Color(0xFF6A3E26)),
    _V('noir', 'Noir', Color(0xFF3A241C)),
    _V('noisette', 'Noisette', Color(0xFF8F6430)),
    _V('vert', 'Vert', Color(0xFF5B8450)),
    _V('bleu', 'Bleu', Color(0xFF4C82B4)),
    _V('gris', 'Gris', Color(0xFF7F8F98)),
  ]),
  ecart('ecart', 'Écart', 2, [
    _V(-2, 'Très serrés'),
    _V(-1, 'Serrés'),
    _V(0, 'Normal'),
    _V(1, 'Écartés'),
    _V(2, 'Très écartés'),
  ]),
  cils('longs', 'Cils', 0, [
    _V(0, 'Courts'),
    _V(1, 'Longs'),
  ]),
  sourcils('sourcils', 'Sourcils', 0, [
    _V('epais', 'Épais'),
    _V('fins', 'Fins'),
    _V('droits', 'Droits'),
    _V('arques', 'Arqués'),
    _V('fournis', 'Fournis'),
    _V('aucun', 'Sans'),
  ]),
  nez('nez', 'Nez', 0, [
    _V('droit', 'Droit'),
    _V('petit', 'Petit'),
    _V('rond', 'Rond'),
    _V('large', 'Large'),
    _V('retrousse', 'Retroussé'),
    _V('long', 'Long'),
    _V('busque', 'Busqué'),
  ]),
  bouche('bouche', 'Expression', 0, [
    _V('sourire', 'Sourire'),
    _V('franc', 'Grand sourire'),
    _V('malin', 'Malin'),
    _V('neutre', 'Calme'),
    _V('serieux', 'Sérieux'),
  ]),
  levres('levres', 'Lèvres', 0, [
    _V('aucune', 'Simples'),
    _V('fines', 'Fines'),
    _V('pulpeuses', 'Pulpeuses'),
  ]),
  oreilles('oreilles', 'Oreilles', 0, [
    _V('normales', 'Normales'),
    _V('petites', 'Petites'),
    _V('grandes', 'Grandes'),
    _V('collees', 'Collées'),
    _V('decollees', 'Décollées'),
  ]),
  marques('marques', 'Marques', 0, [
    _V('', 'Sans'),
    _V('rousseur', 'Rousseur'),
    _V('rousseurDense', 'Rousseur dense'),
    _V('grainGauche', 'Grain à gauche'),
    _V('grainDroite', 'Grain à droite'),
  ]),
  coupe('coupe', 'Coupe', 3, [
    _V('aucune', 'Chauve'),
    _V('rase', 'Rasé'),
    _V('tresCourt', 'Très court'),
    _V('court', 'Court'),
    _V('raie', 'Raie de côté'),
    _V('arriere', 'En arrière'),
    _V('brosse', 'Brosse'),
    _V('crop', 'Crop'),
    _V('ondule', 'Ondulé'),
    _V('quiff', 'Mèche haute'),
    _V('undercut', 'Undercut'),
    _V('waves', 'Waves'),
    _V('afroCourt', 'Afro court'),
    _V('afro', 'Afro'),
    _V('bouclesCourt', 'Bouclé court'),
    _V('boucles', 'Bouclé'),
    _V('twists', 'Twists'),
    _V('tresses', 'Tresses collées'),
    _V('miLong', 'Mi-long'),
    _V('carre', 'Carré'),
    _V('long', 'Long'),
    _V('mulet', 'Mulet'),
    _V('queue', 'Queue'),
    _V('chignon', 'Chignon'),
    _V('locks', 'Locks'),
    _V('crete', 'Crête'),
  ]),
  cotes('cotes', 'Côtés', 0, [
    _V('naturels', 'Naturels'),
    _V('bas', 'Dégradé bas'),
    _V('haut', 'Dégradé haut'),
    _V('blanc', 'À blanc'),
  ]),
  cheveux('cheveuxC', 'Couleur', 2, _poils),
  bandeau('bandeau', 'Bandeau', 0, [
    _V('', 'Sans'),
    _V('#f4f4f0', 'Blanc', Color(0xFFF4F4F0)),
    _V('#20262e', 'Noir', Color(0xFF20262E)),
    _V('#d02a30', 'Rouge', Color(0xFFD02A30)),
    _V('#1f4f8f', 'Bleu', Color(0xFF1F4F8F)),
    _V('#f5c62e', 'Jaune', Color(0xFFF5C62E)),
    _V('#2b7f3f', 'Vert', Color(0xFF2B7F3F)),
  ]),
  barbe('barbe', 'Forme', 0, [
    _V('aucune', 'Sans'),
    _V('jours', '3 jours'),
    _V('dixJours', '10 jours'),
    _V('courte', 'Courte nette'),
    _V('degradee', 'Dégradée'),
    _V('moyenne', 'Moyenne'),
    _V('pleine', 'Pleine'),
    _V('cercle', 'Bouc relié'),
    _V('bouc', 'Bouc séparé'),
    _V('moustache', 'Moustache'),
  ]),
  barbeCouleur('barbeC', 'Couleur', 0, [
    _V(null, 'Comme les cheveux'),
    ..._poils,
  ]),
  lunettes('lunettes', 'Forme', 0, [
    _V('aucune', 'Sans'),
    _V('rondes', 'Rondes'),
    _V('carrees', 'Carrées'),
    _V('aviateur', 'Aviateur'),
    _V('ecaille', 'Épaisses'),
    _V('sport', 'Sport'),
    _V('soleil', 'Soleil'),
  ]),
  monture('lunettesC', 'Couleur', 0, [
    _V('#1c1d22', 'Noir', Color(0xFF1C1D22)),
    _V('#6b3f22', 'Écaille', Color(0xFF6B3F22)),
    _V('#c79a3f', 'Doré', Color(0xFFC79A3F)),
    _V('#aeb4bb', 'Argent', Color(0xFFAEB4BB)),
    _V('#1f4f8f', 'Bleu', Color(0xFF1F4F8F)),
    _V('#c4262e', 'Rouge', Color(0xFFC4262E)),
  ]),
  taille('taille', 'Taille', 2, [
    _V(-2, 'Très petite'),
    _V(-1, 'Petite'),
    _V(0, 'Moyenne'),
    _V(1, 'Grande'),
    _V(2, 'Très grande'),
  ]),
  corpulence('corpulence', 'Corpulence', 2, [
    _V(-2, 'Très fine'),
    _V(-1, 'Fine'),
    _V(0, 'Moyenne'),
    _V(1, 'Forte'),
    _V(2, 'Très forte'),
  ]),
  epaules('epaules', 'Épaules', 1, [
    _V(-1, 'Étroites'),
    _V(0, 'Moyennes'),
    _V(1, 'Larges'),
  ]);

  const TraitAvatar(this.cle, this.nom, this.base, this.valeurs);

  /// Le nom du trait pour le dessin (`web/avatars/moteur.js`).
  final String cle;
  final String nom;

  /// Le rang de la valeur de départ.
  final int base;
  final List<ValeurAvatar> valeurs;
}

const _poils = [
  _V(0, 'Noir', Color(0xFF171716)),
  _V(1, 'Brun', Color(0xFF3A2820)),
  _V(2, 'Châtain', Color(0xFF53392C)),
  _V(3, 'Noisette', Color(0xFF7D5233)),
  _V(4, 'Blond foncé', Color(0xFFBD8A4E)),
  _V(5, 'Blond', Color(0xFFE4BD82)),
  _V(6, 'Roux', Color(0xFF8F4420)),
  _V(7, 'Gris', Color(0xFF8B8A88)),
  _V(8, 'Blanc', Color(0xFFD8D5CE)),
];

/// L'avatar que chacun se fait. Il remplace le personnage du jeu, jamais une
/// photo. Sans choix, tout le monde a le même : [Avatar.base].
@immutable
class Avatar {
  const Avatar([this._rangs = const []]);

  /// Un avatar enregistré plus tôt n'a pas les traits ajoutés depuis, et une
  /// version en retard ne connaît pas les nouveaux : le reste vient de la base.
  factory Avatar.fromJson(Object? json) {
    final rangs = json is Map ? json['look'] : null;
    if (rangs is! List) return base;
    return Avatar([
      for (final t in TraitAvatar.values)
        t.index < rangs.length ? t._connu(rangs[t.index]) : t.base,
    ]);
  }

  static const base = Avatar();

  final List<int> _rangs;

  /// Le rang de la valeur choisie.
  int operator [](TraitAvatar t) =>
      t.index < _rangs.length ? _rangs[t.index] : t.base;

  ValeurAvatar valeur(TraitAvatar t) => t.valeurs[this[t]];

  Avatar avec(TraitAvatar trait, int rang) => Avatar([
        for (final t in TraitAvatar.values)
          t == trait ? trait._connu(rang) : this[t],
      ]);

  /// Ce qui s'enregistre : un rang par trait, dans l'ordre.
  List<int> get rangs => [for (final t in TraitAvatar.values) this[t]];

  /// Les cheveux longs, attachés ou en volume gardent leurs côtés.
  bool get cotesAuChoix => const {
        'rase',
        'tresCourt',
        'court',
        'raie',
        'arriere',
        'brosse',
        'crop',
        'ondule',
        'quiff',
        'undercut',
        'waves',
        'afroCourt',
        'bouclesCourt',
        'twists',
        'crete',
      }.contains(valeur(TraitAvatar.coupe).dessin);

  Map<String, Object?> versDessin() =>
      {for (final t in TraitAvatar.values) t.cle: valeur(t).dessin};

  @override
  bool operator ==(Object other) =>
      other is Avatar && listEquals(other.rangs, rangs);

  @override
  int get hashCode => Object.hashAll(rangs);
}

extension on TraitAvatar {
  int _connu(Object? rang) =>
      rang is int && rang >= 0 && rang < valeurs.length ? rang : base;
}

/// Un joueur attendu à un match : son avatar, et son niveau de jonglage.
@immutable
class AvatarDuMatch {
  const AvatarDuMatch({required this.avatar, required this.niveau});

  final Avatar avatar;

  /// 0 au départ, puis 1 à 4 dès 10, 20, 50 et 100 jours d'ouverture de
  /// l'appli. Le compte se fait sur le serveur.
  final int niveau;
}
