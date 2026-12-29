import 'package:flutter/foundation.dart';

/// Ordre des sept réglages partagé avec le dessin et la sauvegarde.
/// Le premier choix de chaque ligne garde le dessin d'origine.
enum TraitVisage {
  yeux('Yeux', ['Classiques', 'Ronds', 'Fins', 'En amande', 'Rieurs']),
  ecart('Écart', ['Normal', 'Très serré', 'Serré', 'Large', 'Très large']),
  sourcils('Sourcils', ['Classiques', 'Épais', 'Inclinés', 'Arqués', 'Fins']),
  nez('Nez', ['Classique', 'Petit', 'Rond', 'Long', 'Large']),
  bouche('Bouche', ['Classique', 'Sourire', 'Droite', 'En coin', 'Dents']),
  marques('Marques', [
    'Sans',
    'Rousseur',
    'Rousseur dense',
    'Grain à gauche',
    'Grain à droite',
  ]),
  lunettes('Lunettes', ['Sans', 'Rondes', 'Carrées', 'Rouges', 'Dorées']);

  const TraitVisage(this.nom, this.choix);

  final String nom;
  final List<String> choix;
}

@immutable
class TraitsVisage {
  const TraitsVisage._(this.valeurs);

  static const base = TraitsVisage._([0, 0, 0, 0, 0, 0, 0]);

  final List<int> valeurs;

  factory TraitsVisage.fromJson(Object? raw) {
    if (raw is! List) return base;
    int lis(TraitVisage trait) {
      final i = trait.index;
      final v = i < raw.length ? raw[i] : null;
      return v is int && v >= 0 && v < trait.choix.length ? v : 0;
    }

    return TraitsVisage._(List.unmodifiable(TraitVisage.values.map(lis)));
  }

  int operator [](TraitVisage trait) => valeurs[trait.index];

  TraitsVisage avec(TraitVisage trait, int choix) =>
      TraitsVisage.fromJson([...valeurs]..[trait.index] = choix);

  @override
  bool operator ==(Object other) =>
      other is TraitsVisage && listEquals(valeurs, other.valeurs);

  @override
  int get hashCode => Object.hashAll(valeurs);
}

/// L'avatar d'un joueur sur l'accueil. Les choix sont des indices de dessin,
/// sans mesure physique du joueur.
@immutable
class Avatar {
  const Avatar({
    this.peau = 2,
    this.coupe = 2,
    this.cheveux = 1,
    this.barbe = 0,
    this.taille = 2,
    this.corpulence = 2,
    this.epaules = 1,
    this.traits = TraitsVisage.base,
  });

  /// Repli si le serveur ne connaît pas encore le dessin.
  static const base = Avatar();

  final int peau;
  final int coupe;
  final int cheveux;
  final int barbe;
  final int taille;
  final int corpulence;
  final int epaules;
  final TraitsVisage traits;

  static const tailles = [
    'Très petite',
    'Petite',
    'Moyenne',
    'Grande',
    'Très grande',
  ];

  static const corpulences = [
    'Très fine',
    'Fine',
    'Moyenne',
    'Forte',
    'Très forte',
  ];

  static const largeurs = ['Étroites', 'Moyennes', 'Larges'];

  static const peaux = [
    ('#f8dcc4', 'Teinte 1 sur 8'),
    ('#f1c39c', 'Teinte 2 sur 8'),
    ('#dba278', 'Teinte 3 sur 8'),
    ('#c98c61', 'Teinte 4 sur 8'),
    ('#a8704a', 'Teinte 5 sur 8'),
    ('#875336', 'Teinte 6 sur 8'),
    ('#643b26', 'Teinte 7 sur 8'),
    ('#472a1c', 'Teinte 8 sur 8'),
  ];

  /// Le numéro de la coupe dans le dessin (`coiffure` de scene3d.js), son nom.
  static const coupes = [
    (2, 'Rasé'),
    (11, 'Très court'),
    (0, 'Court'),
    (10, 'Mèche'),
    (1, 'Bouclé'),
    (4, 'Afro'),
    (9, 'Locks'),
    (8, 'Crête'),
    (5, 'Long'),
    (3, 'Queue'),
    (7, 'Chignon'),
    (6, 'Bandeau'),
  ];

  static const teintes = [
    ('#1c1614', 'Noir'),
    ('#3a2417', 'Brun'),
    ('#6b4023', 'Châtain'),
    ('#c9963f', 'Blond'),
    ('#ecd08a', 'Blond clair'),
    ('#b04a22', 'Roux'),
    ('#8d8d8d', 'Gris'),
    ('#e9e6df', 'Blanc'),
  ];

  static const barbes = [
    'Sans',
    'Naissante',
    'Moustache',
    'Bouc',
    'Complète',
  ];

  Avatar copyWith({
    int? peau,
    int? coupe,
    int? cheveux,
    int? barbe,
    int? taille,
    int? corpulence,
    int? epaules,
    TraitsVisage? traits,
  }) =>
      Avatar(
        peau: peau ?? this.peau,
        coupe: coupe ?? this.coupe,
        cheveux: cheveux ?? this.cheveux,
        barbe: barbe ?? this.barbe,
        taille: taille ?? this.taille,
        corpulence: corpulence ?? this.corpulence,
        epaules: epaules ?? this.epaules,
        traits: traits ?? this.traits,
      );

  /// Un choix inconnu (serveur plus récent que l'appli) devient celui de base.
  factory Avatar.fromJson(Object? raw) {
    if (raw is! Map) return base;
    int lis(String cle, int combien, int sinon) {
      final v = raw[cle];
      return v is int && v >= 0 && v < combien ? v : sinon;
    }

    return Avatar(
      peau: lis('peau', peaux.length, base.peau),
      coupe: lis('coupe', coupes.length, base.coupe),
      cheveux: lis('cheveux', teintes.length, base.cheveux),
      barbe: lis('barbe', barbes.length, base.barbe),
      taille: lis('taille', tailles.length, base.taille),
      corpulence: lis('corpulence', corpulences.length, base.corpulence),
      epaules: lis('epaules', largeurs.length, base.epaules),
      traits: TraitsVisage.fromJson(raw['traits']),
    );
  }

  /// Ce qu'attend le dessin.
  Map<String, Object> versDessin() => {
        'peau': peaux[peau].$1,
        'cf': coupes[coupe].$1,
        'ch': teintes[cheveux].$1,
        'ba': barbe,
        'taille': taille,
        'corpulence': corpulence,
        'epaules': epaules,
        if (traits != TraitsVisage.base) 'traits': traits.valeurs,
      };

  @override
  bool operator ==(Object other) =>
      other is Avatar &&
      other.peau == peau &&
      other.coupe == coupe &&
      other.cheveux == cheveux &&
      other.barbe == barbe &&
      other.taille == taille &&
      other.corpulence == corpulence &&
      other.epaules == epaules &&
      other.traits == traits;

  @override
  int get hashCode => Object.hash(
        peau,
        coupe,
        cheveux,
        barbe,
        taille,
        corpulence,
        epaules,
        traits,
      );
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
