import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:flutter_test/flutter_test.dart';

AdminSeasonItem _season(String name) =>
    AdminSeasonItem(id: name, name: name, status: 'archived');

void main() {
  test('saison finie en novembre : la suivante, pas la même', () {
    expect(
      suggestedNewSeasonName([
        _season('2025-2026'),
        _season('2026-2027'),
      ], DateTime(2026, 11, 24)),
      '2027-2028',
    );
  });

  test('fin de saison en juin : l’année en cours, comme avant', () {
    expect(
      suggestedNewSeasonName([_season('2026-2027')], DateTime(2027, 6, 20)),
      '2027-2028',
    );
  });

  test('premier club sans saison : l’année en cours', () {
    expect(suggestedNewSeasonName(const [], DateTime(2026, 9, 1)), '2026-2027');
  });

  test('un nom hors format est ignoré', () {
    expect(
      suggestedNewSeasonName([_season('Saison test')], DateTime(2026, 9, 1)),
      '2026-2027',
    );
  });

  test('club neuf en janvier : la saison commencée en juillet', () {
    expect(
      suggestedNewSeasonName(const [], DateTime(2027, 1, 15)),
      '2026-2027',
    );
  });

  test('club neuf le 30 juin puis le 1er juillet', () {
    expect(
      suggestedNewSeasonName(const [], DateTime(2027, 6, 30)),
      '2026-2027',
    );
    expect(suggestedNewSeasonName(const [], DateTime(2027, 7, 1)), '2027-2028');
  });

  group('seasonEndNotice', () {
    final season = _season('2026-2027');

    test('loin de la fin : date prévue, pas urgent', () {
      final notice = seasonEndNotice(season, DateTime(2026, 12, 15))!;
      expect(notice.urgent, isFalse);
      expect(notice.text, contains('30 juin 2027'));
    });

    test('à moins de 15 jours : rappel urgent', () {
      final notice = seasonEndNotice(season, DateTime(2027, 6, 20))!;
      expect(notice.urgent, isTrue);
      expect(notice.text, contains('10 jours'));
    });

    test('le dernier jour', () {
      final notice = seasonEndNotice(season, DateTime(2027, 6, 30))!;
      expect(notice.urgent, isTrue);
      expect(notice.text, contains('aujourd’hui'));
    });

    test('après le 30 juin : terminée', () {
      final notice = seasonEndNotice(season, DateTime(2027, 7, 1))!;
      expect(notice.urgent, isTrue);
      expect(notice.text, contains('terminée'));
      expect(notice.text, contains('14 jours'));
    });

    test('nom hors format : rien', () {
      expect(seasonEndNotice(_season('Saison test'), DateTime(2027, 1, 1)),
          isNull);
    });
  });
}
