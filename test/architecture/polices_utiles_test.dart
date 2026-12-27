import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Le navigateur télécharge toutes les polices déclarées avant d'afficher
/// l'appli pour la première fois, même celles qu'aucun écran n'utilise.
void main() {
  test('chaque police téléchargée à l’ouverture sert à un écran', () {
    final declared = RegExp(r'^\s*- family: (\S+)$', multiLine: true)
        .allMatches(File('pubspec.yaml').readAsStringSync())
        .map((m) => m.group(1)!)
        .toList();
    expect(declared, isNotEmpty);

    final code = StringBuffer();
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is File && file.path.endsWith('.dart')) {
        code.write(file.readAsStringSync());
      }
    }
    final used = '$code';
    expect(declared.where((family) => !used.contains("'$family'")), isEmpty);
  });
}
