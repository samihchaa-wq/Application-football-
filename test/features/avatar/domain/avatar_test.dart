import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';

void main() {
  test('sans choix gardé : l’avatar de base', () {
    expect(Avatar.fromJson(null), Avatar.base);
    expect(Avatar.fromJson(const {'peau': 5}), Avatar.base);
    expect(Avatar.base.rangs, hasLength(TraitAvatar.values.length));
    expect(Avatar.fromJson({'look': Avatar.base.rangs}), Avatar.base);
  });

  test('un choix gardé est relu, un choix inconnu devient celui de base', () {
    final afro = Avatar.base.avec(TraitAvatar.coupe, 13);
    expect(Avatar.fromJson({'look': afro.rangs}), afro);
    expect(afro.valeur(TraitAvatar.coupe).nom, 'Afro');

    final rangs = [...afro.rangs];
    rangs[TraitAvatar.peau.index] = 63;
    rangs[TraitAvatar.nez.index] = -1;
    expect(Avatar.fromJson({'look': rangs}), afro);
    expect(
      Avatar.fromJson({
        'look': <Object?>[null, '2', ...rangs.skip(2)],
      }),
      afro,
    );
  });

  test('un avatar enregistré avant l’ajout d’un trait se lit encore', () {
    final a = Avatar.base.avec(TraitAvatar.yeux, 3);
    expect(Avatar.fromJson({'look': a.rangs.take(5).toList()}), a);
    expect(
        Avatar.fromJson({
          'look': [...a.rangs, 4, 7]
        }),
        a);
  });

  test('changer un trait ne touche pas aux autres', () {
    var a = Avatar.base;
    for (final t in TraitAvatar.values) {
      final avant = a;
      a = a.avec(t, t.valeurs.length - 1);
      expect(a[t], t.valeurs.length - 1);
      for (final autre in TraitAvatar.values) {
        if (autre != t) expect(a[autre], avant[autre]);
      }
      expect(a.avec(t, t.base), avant);
    }
    expect(Avatar.fromJson({'look': a.rangs}), a);
  });

  test('le dessin reçoit la valeur choisie', () {
    final dessin = Avatar.base
        .avec(TraitAvatar.taille, 0)
        .avec(TraitAvatar.bandeau, 1)
        .avec(TraitAvatar.barbeCouleur, 3)
        .versDessin();
    expect(dessin['taille'], -2);
    expect(dessin['bandeau'], '#f4f4f0');
    expect(dessin['barbeC'], 2);
    expect(Avatar.base.versDessin()['barbeC'], isNull);
  });

  // La base garde des rangs : les déplacer changerait l'avatar de tout le
  // monde. On ajoute à la fin, c'est tout.
  test('les rangs déjà enregistrés gardent leur sens', () {
    const connus = {
      'peau': [0, 1, 2, 3, 4, 5, 6, 7],
      'visage': ['ovale', 'rond', 'carre', 'long', 'coeur', 'fin'],
      'yeux': ['amande', 'ronds', 'grands', 'rieurs', 'doux', 'vifs'],
      'iris': ['marron', 'noir', 'noisette', 'vert', 'bleu', 'gris'],
      'ecart': [-2, -1, 0, 1, 2],
      'longs': [0, 1],
      'sourcils': ['epais', 'fins', 'droits', 'arques', 'fournis', 'aucun'],
      'nez': ['droit', 'petit', 'rond', 'large', 'retrousse', 'long', 'busque'],
      'bouche': ['sourire', 'franc', 'malin', 'neutre', 'serieux'],
      'levres': ['aucune', 'fines', 'pulpeuses'],
      'oreilles': ['normales', 'petites', 'grandes', 'collees', 'decollees'],
      'marques': [
        '',
        'rousseur',
        'rousseurDense',
        'grainGauche',
        'grainDroite',
      ],
      'coupe': [
        'aucune',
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
        'afro',
        'bouclesCourt',
        'boucles',
        'twists',
        'tresses',
        'miLong',
        'carre',
        'long',
        'mulet',
        'queue',
        'chignon',
        'locks',
        'crete',
      ],
      'cotes': ['naturels', 'bas', 'haut', 'blanc'],
      'cheveuxC': [0, 1, 2, 3, 4, 5, 6, 7, 8],
      'bandeau': [
        '',
        '#f4f4f0',
        '#20262e',
        '#d02a30',
        '#1f4f8f',
        '#f5c62e',
        '#2b7f3f',
      ],
      'barbe': [
        'aucune',
        'jours',
        'dixJours',
        'courte',
        'degradee',
        'moyenne',
        'pleine',
        'cercle',
        'bouc',
        'moustache',
      ],
      'barbeC': [null, 0, 1, 2, 3, 4, 5, 6, 7, 8],
      'lunettes': [
        'aucune',
        'rondes',
        'carrees',
        'aviateur',
        'ecaille',
        'sport',
        'soleil',
      ],
      'lunettesC': [
        '#1c1d22',
        '#6b3f22',
        '#c79a3f',
        '#aeb4bb',
        '#1f4f8f',
        '#c4262e',
      ],
      'taille': [-2, -1, 0, 1, 2],
      'corpulence': [-2, -1, 0, 1, 2],
      'epaules': [-1, 0, 1],
    };
    expect(
      [for (final t in TraitAvatar.values.take(connus.length)) t.cle],
      connus.keys,
    );
    for (final t in TraitAvatar.values.take(connus.length)) {
      final dit = connus[t.cle]!;
      expect(
        [for (final v in t.valeurs.take(dit.length)) v.dessin],
        dit,
        reason: t.cle,
      );
      // La base refuse un rang au-delà de 63.
      expect(t.valeurs.length, lessThanOrEqualTo(64), reason: t.cle);
      expect(t.base, inInclusiveRange(0, t.valeurs.length - 1));
    }
  });
}
