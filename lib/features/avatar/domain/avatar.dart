import 'package:flutter/foundation.dart';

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
  }) =>
      Avatar(
        peau: peau ?? this.peau,
        coupe: coupe ?? this.coupe,
        cheveux: cheveux ?? this.cheveux,
        barbe: barbe ?? this.barbe,
        taille: taille ?? this.taille,
        corpulence: corpulence ?? this.corpulence,
        epaules: epaules ?? this.epaules,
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
      other.epaules == epaules;

  @override
  int get hashCode =>
      Object.hash(peau, coupe, cheveux, barbe, taille, corpulence, epaules);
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
