import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';

void main() {
  test('sans choix gardé : l’avatar de base', () {
    expect(Avatar.fromJson(null), Avatar.base);
    expect(Avatar.base.versDessin(), {
      'peau': '#dba278',
      'cf': 0,
      'ch': '#3a2417',
      'ba': 0,
      'taille': 2,
      'corpulence': 2,
      'epaules': 1,
    });
  });

  test('un choix gardé est relu, un choix inconnu devient celui de base', () {
    expect(
      Avatar.fromJson(
        const {'peau': 7, 'coupe': 11, 'cheveux': 0, 'barbe': 4},
      ),
      const Avatar(peau: 7, coupe: 11, cheveux: 0, barbe: 4),
    );
    expect(
      Avatar.fromJson(
        const {'peau': 99, 'coupe': -1, 'cheveux': 3, 'barbe': null},
      ),
      const Avatar(cheveux: 3),
    );
  });

  test('les trois réglages sont indépendants et transmis au dessin', () {
    final avatar = Avatar.fromJson(
      const {'taille': 0, 'corpulence': 4, 'epaules': 2, 'coupe': 1},
    );
    expect(
      avatar,
      const Avatar(taille: 0, corpulence: 4, epaules: 2, coupe: 1),
    );
    expect(avatar.copyWith(taille: 1), isNot(avatar));
    expect(avatar.copyWith(corpulence: 0), isNot(avatar));
    expect(avatar.copyWith(epaules: 1), isNot(avatar));
    final dessin = avatar.copyWith(barbe: 3).versDessin();
    expect(dessin['taille'], 0);
    expect(dessin['corpulence'], 4);
    expect(dessin['epaules'], 2);
    expect(dessin['ba'], 3);
    expect(
      Avatar.fromJson(const {'taille': -1, 'corpulence': '4', 'epaules': 3}),
      Avatar.base,
    );
  });

  test('les traits du visage restent facultatifs et indépendants', () {
    final traits = TraitsVisage.base
        .avec(TraitVisage.yeux, 1)
        .avec(TraitVisage.lunettes, 3);
    final a = Avatar.base.copyWith(traits: traits);
    expect(a, isNot(Avatar.base));
    expect(a.versDessin()['traits'], [1, 0, 0, 0, 0, 0, 3]);
    expect(a.copyWith(coupe: 4).traits, traits);
    expect(Avatar.fromJson({'traits': traits.valeurs}), a);
    expect(TraitsVisage.base.valeurs, [0, 0, 0, 0, 0, 0, 0]);
    expect(
      TraitsVisage.fromJson([1, 8, '4', null, -1, 0, 3, 5]),
      traits,
    );
    expect(
        Avatar.fromJson(const {
          'traits': [0, 0]
        }),
        Avatar.base);
  });
}
