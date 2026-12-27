import 'package:flutter/foundation.dart';

/// L'avatar d'un joueur : celui qui jongle sur l'accueil. Quatre choix, gardés
/// sous forme de numéros ; les couleurs sont ici.
@immutable
class Avatar {
  const Avatar({
    this.peau = 2,
    this.coupe = 2,
    this.cheveux = 1,
    this.barbe = 0,
  });

  /// Celui de tous ceux qui ne l'ont pas personnalisé.
  static const base = Avatar();

  final int peau;
  final int coupe;
  final int cheveux;
  final int barbe;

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

  Avatar copyWith({int? peau, int? coupe, int? cheveux, int? barbe}) => Avatar(
        peau: peau ?? this.peau,
        coupe: coupe ?? this.coupe,
        cheveux: cheveux ?? this.cheveux,
        barbe: barbe ?? this.barbe,
      );

  /// Un choix inconnu (serveur plus récent que l'appli) devient celui de base.
  factory Avatar.fromJson(Object? raw) {
    if (raw is! Map) return base;
    int lis(String cle, int combien, int sinon) {
      final v = (raw[cle] as num?)?.toInt();
      return v == null || v < 0 || v >= combien ? sinon : v;
    }

    return Avatar(
      peau: lis('peau', peaux.length, base.peau),
      coupe: lis('coupe', coupes.length, base.coupe),
      cheveux: lis('cheveux', teintes.length, base.cheveux),
      barbe: lis('barbe', barbes.length, base.barbe),
    );
  }

  /// Ce qu'attend le dessin.
  Map<String, Object> versDessin() => {
        'peau': peaux[peau].$1,
        'cf': coupes[coupe].$1,
        'ch': teintes[cheveux].$1,
        'ba': barbe,
      };

  @override
  bool operator ==(Object other) =>
      other is Avatar &&
      other.peau == peau &&
      other.coupe == coupe &&
      other.cheveux == cheveux &&
      other.barbe == barbe;

  @override
  int get hashCode => Object.hash(peau, coupe, cheveux, barbe);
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
