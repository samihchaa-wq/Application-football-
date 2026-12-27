import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(ClubKits.reset);

  test('la tenue sans réglage conserve sa couleur historique', () {
    ClubKits.reset();
    expect(ClubKits.of(JerseyOption.france).body, const Color(0xFF1A4AC0));
  });

  List<Map<String, Object>> savedJson({bool thirdEnabled = false}) => [
        {
          'slot': 'blue',
          'label': 'Troisième',
          'body': '#111111',
          'trim': '#AA0000',
          'enabled': thirdEnabled,
        },
        {
          'slot': 'france',
          'label': 'Rouge',
          'body': '#AA0000',
          'trim': '#FFFFFF',
          'enabled': true,
        },
        {
          'slot': 'orange',
          'label': 'Blanc',
          'body': '#FFFFFF',
          'trim': '#AA0000',
          'enabled': true,
        },
      ];

  test(
    'sans réglage, les maillots par défaut suivent les couleurs du club',
    () {
      ClubKits.setClubColors(
        primary: const Color(0xFFAA0000),
        secondary: const Color(0xFF00AA00),
      );
      expect(ClubKits.usesDefaults, isTrue);
      expect(ClubKits.all, hasLength(1));
      expect(ClubKits.all.single.slot, JerseyOption.france);
      expect(ClubKits.of(JerseyOption.france).body, const Color(0xFFAA0000));
      expect(ClubKits.of(JerseyOption.france).trim, const Color(0xFF00AA00));
      expect(JerseyOption.france.label, 'Maillot 1');
      expect(ClubKits.enabled, hasLength(1));
    },
  );

  test('un maillot sans nom choisi porte un numéro, jamais un lieu', () {
    expect(
      [
        JerseyOption.france,
        JerseyOption.orange,
        JerseyOption.blue,
      ].map((slot) => slot.label),
      ['Maillot 1', 'Maillot 2', 'Maillot 3'],
    );
    // Un match entre nous a besoin de deux tenues.
    expect(
      ClubKits.forInternalMatch.map((kit) => kit.label),
      ['Maillot 1', 'Maillot 2'],
    );
  });

  test('les maillots enregistrés remplacent les maillots par défaut', () {
    ClubKits.setFromJson(savedJson());
    expect(ClubKits.usesDefaults, isFalse);
    // Rangés dans l'ordre des emplacements, quel que soit l'ordre reçu.
    expect(ClubKits.all.map((kit) => kit.slot), JerseyOption.values);
    expect(JerseyOption.france.label, 'Rouge');
    expect(JerseyOption.orange.kit.body, const Color(0xFFFFFFFF));
    expect(ClubKits.enabled.map((kit) => kit.slot), [
      JerseyOption.france,
      JerseyOption.orange,
    ]);
  });

  test('un match entre nous garde au moins deux maillots au choix', () {
    final json = savedJson();
    json[2]['enabled'] = false;
    ClubKits.setFromJson(json);
    expect(ClubKits.enabled, hasLength(1));
    expect(ClubKits.forInternalMatch, hasLength(2));
  });

  test('une valeur illisible ramène aux maillots par défaut', () {
    expect(ClubKits.parse(null), isNull);
    expect(ClubKits.parse('x'), isNull);
    expect(ClubKits.parse(savedJson().sublist(0, 2)), isNotNull);
    final badColor = savedJson();
    badColor[0]['body'] = 'rouge';
    expect(ClubKits.parse(badColor), isNull);
    final duplicate = savedJson();
    duplicate[0]['slot'] = 'france';
    expect(ClubKits.parse(duplicate), isNull);
  });

  test('changement de compte : aucun maillot de l’ancien club ne persiste', () {
    ClubKits.setClubColors(primary: const Color(0xFFAA0000));
    ClubKits.setFromJson(savedJson());
    expect(ClubKits.of(JerseyOption.france).label, 'Rouge');
    expect(ClubKits.of(JerseyOption.france).body, const Color(0xFFAA0000));

    // La couche de synchronisation appelle reset dès que l'identité change,
    // avant de charger le club suivant. Même en cas d'échec réseau, les
    // maillots mémorisés du club A ne doivent pas apparaître sur B.
    ClubKits.reset();
    expect(ClubKits.usesDefaults, isTrue);
    expect(ClubKits.of(JerseyOption.france).label, 'Maillot 1');

    ClubKits.setClubColors(primary: const Color(0xFF0055CC));
    expect(ClubKits.of(JerseyOption.france).body, const Color(0xFF0055CC));
    expect(ClubKits.of(JerseyOption.france).label, 'Maillot 1');
  });

  test('couleurs gardien distinctes, sérialisation et relecture', () {
    final oldKit = ClubKits.parse(savedJson())!.first;
    expect(oldKit.goalkeeperBody, const Color(0xFF168A52));
    expect(oldKit.goalkeeperTrim, const Color(0xFFFFFFFF));

    final configured = oldKit.copyWith(
      goalkeeperBody: const Color(0xFF111111),
      goalkeeperTrim: const Color(0xFFFFCC00),
    );
    expect(configured.body, oldKit.body);
    final restored = ClubKits.parse([
      configured.toJson(),
      ClubKits.parse(savedJson())![1].toJson(),
      ClubKits.parse(savedJson())![2].toJson(),
    ])!;
    expect(restored.first.goalkeeperBody, const Color(0xFF111111));
    expect(restored.first.goalkeeperTrim, const Color(0xFFFFCC00));
    expect(restored.first.body, const Color(0xFFAA0000));

    final invalid = savedJson();
    invalid[1]['goalkeeper_body'] = 'sans couleur';
    expect(ClubKits.parse(invalid), isNull);
  });

  test('toJson produit ce que le serveur attend', () {
    final kit = ClubKits.parse(savedJson())!.first;
    expect(kit.toJson(), {
      'slot': 'france',
      'label': 'Rouge',
      'body': '#AA0000',
      'trim': '#FFFFFF',
      'goalkeeper_body': '#168A52',
      'goalkeeper_trim': '#FFFFFF',
      'pattern': 'plain',
      'goalkeeper_pattern': 'plain',
      'dress_players': false,
      'archived': false,
      'enabled': true,
    });
  });
  test('un club peut avoir 1, 4 ou davantage de maillots', () {
    final one = [ClubKits.defaultsFor().single.toJson()];
    expect(ClubKits.parse(one), hasLength(1));
    for (var i = 1; i <= 6; i++) {
      one.add({
        ...ClubKits.defaultsFor().single.toJson(),
        'slot': 'kit_$i',
        'label': 'Tenue $i',
      });
    }
    final all = ClubKits.parse(one);
    expect(all, hasLength(7));
    expect(all!.last.slot.id, 'kit_6');
    ClubKits.setFromJson(one);
    expect(ClubKits.enabled, hasLength(7));
    expect(JerseyOption.fromId('kit_6')!.kit.label, 'Tenue 6');
  });

  test('archive sans supprimer les références d’un match ancien', () {
    final saved = savedJson();
    saved[2]['archived'] = true;
    saved[2]['enabled'] = false;
    ClubKits.setFromJson(saved);
    expect(ClubKits.all, hasLength(3));
    expect(ClubKits.enabled.map((k) => k.slot), [JerseyOption.france]);
    expect(JerseyOption.orange.kit.archived, isTrue);
    expect(JerseyOption.fromId('kit_1'), isNotNull);
    expect(JerseyOption.fromId('invalide'), isNull);
  });
}
