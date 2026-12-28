import 'package:petit_filet/core/widgets/calendar_scoreline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('balancedLines', () {
    // Largeur fictive : un caractère = 1.
    double width(String line) => line.length.toDouble();

    test('un nom qui tient reste sur une ligne', () {
      expect(CalendarTeamName.balancedLines('AS Grinta', width, 20), [
        'AS Grinta',
      ]);
    });

    test('un mot court final ne reste pas seul', () {
      expect(
        CalendarTeamName.balancedLines('TOAC Foot Loisir 2', width, 16),
        ['TOAC Foot', 'Loisir 2'],
      );
      expect(
        CalendarTeamName.balancedLines('Rouffiac Tolosan FC', width, 16),
        ['Rouffiac', 'Tolosan FC'],
      );
    });

    test('le plus petit nombre de lignes, le plus équilibré possible', () {
      expect(
        CalendarTeamName.balancedLines(
          'Amicale Olympique Cornebarrieu',
          width,
          13,
        ),
        ['Amicale', 'Olympique', 'Cornebarrieu'],
      );
    });

    test('un nom composé trop large se coupe après son trait d’union', () {
      expect(
        CalendarTeamName.balancedLines('Union de Saint-Orens-Nord', width, 10),
        ['Union', 'de Saint-', 'Orens-Nord'],
      );
      // Il reste entier dès qu'il tient sur une ligne.
      expect(
        CalendarTeamName.balancedLines('ES Lombez-Samatan', width, 14),
        ['ES', 'Lombez-Samatan'],
      );
    });

    test('un mot trop long à lui seul est laissé au retour automatique', () {
      expect(CalendarTeamName.balancedLines('Supercalifragilistic', width, 8), [
        'Supercalifragilistic',
      ]);
      // Avec d'autres mots, la coupure reste la plus équilibrée possible.
      expect(
        CalendarTeamName.balancedLines('FC Supercalifragilistic', width, 8),
        ['FC', 'Supercalifragilistic'],
      );
    });
  });
}
