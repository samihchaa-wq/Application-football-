import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/app_formats.dart';

void main() {
  test('points de prono : base 100, entiers (comme les cotes)', () {
    expect(AppFormats.points(8.04), '804');
    expect(AppFormats.points(19.39), '1939');
    expect(AppFormats.points(26.24), '2624');
    expect(AppFormats.points(0), '0');
  });
}
