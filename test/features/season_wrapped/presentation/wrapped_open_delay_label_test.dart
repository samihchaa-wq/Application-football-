import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_slides.dart';

void main() {
  test('le délai suit le réglage du club', () {
    expect(wrappedOpenDelayLabel(6), 'six jours');
    expect(wrappedOpenDelayLabel(1), 'un jour');
    expect(wrappedOpenDelayLabel(10), '10 jours');
  });
}
