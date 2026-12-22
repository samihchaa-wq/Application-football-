import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/app_formats.dart';

void main() {
  test('le premier du mois s’écrit « 1er », les autres jours en chiffres', () {
    expect(AppFormats.dayOfMonth(1), '1er');
    expect(AppFormats.dayOfMonth(2), '2');
    expect(AppFormats.dayOfMonth(31), '31');
  });
}
