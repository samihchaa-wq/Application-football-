import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/app_formats.dart';

void main() {
  test('points de prono : deux décimales, virgule française', () {
    expect(AppFormats.points(8.04), '8,04');
    expect(AppFormats.points(26.24), '26,24');
    expect(AppFormats.points(0), '0,00');
  });
}
