import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/transparent_background_check.dart';

Uint8List _image(int side, int Function(int x, int y) alpha) {
  final data = Uint8List(side * side * 4);
  for (var y = 0; y < side; y++) {
    for (var x = 0; x < side; x++) {
      final i = (y * side + x) * 4;
      data[i] = 200;
      data[i + 1] = 40;
      data[i + 2] = 40;
      data[i + 3] = alpha(x, y);
    }
  }
  return data;
}

void main() {
  const side = 64;

  test('un disque détouré sur fond transparent est accepté', () {
    final data = _image(side, (x, y) {
      final dx = x - side / 2;
      final dy = y - side / 2;
      return dx * dx + dy * dy < (side / 3) * (side / 3) ? 255 : 0;
    });
    expect(hasTransparentBackground(data, side, side), isTrue);
  });

  test('une photo opaque est refusée', () {
    expect(hasTransparentBackground(_image(side, (_, __) => 255), side, side),
        isFalse);
  });

  test('un seul pixel transparent ne suffit plus', () {
    final data = _image(side, (x, y) => x == 0 && y == 0 ? 0 : 255);
    expect(hasTransparentBackground(data, side, side), isFalse);
  });

  test('un petit coin transparent ne suffit pas', () {
    final data = _image(side, (x, y) => x < 8 && y < 8 ? 0 : 255);
    expect(hasTransparentBackground(data, side, side), isFalse);
  });

  test('un trou transparent au centre (coins opaques) est refusé', () {
    final data = _image(side, (x, y) {
      final inside = x > 12 && x < 52 && y > 12 && y < 52;
      return inside ? 0 : 255;
    });
    expect(hasTransparentBackground(data, side, side), isFalse);
  });

  test('des données trop courtes sont refusées sans erreur', () {
    expect(hasTransparentBackground(Uint8List(10), side, side), isFalse);
  });
}
