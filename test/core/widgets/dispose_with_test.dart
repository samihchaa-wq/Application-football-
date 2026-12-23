import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les champs d'une fenêtre servent encore pendant qu'elle disparaît : les
/// détruire dès sa réponse arrêtait l'écran sur « Une erreur est survenue ».
void main() {
  test('aucune fenêtre ne détruit ses champs dès sa réponse', () {
    // La ligne qui suit la fin de `await showDialog(…);`, éventuellement après
    // avoir lu les champs.
    final tooEarly = RegExp(
      r'^ +(?:\) \?\?\n +false;|\);)\n+(?: +\w+ = [^\n]+;\n)* +\w+\.dispose\(\);',
      multiLine: true,
    );
    final found = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final match in tooEarly.allMatches(file.readAsStringSync()))
            '${file.path} : ${match[0]!.trim().split('\n').last.trim()}',
    ];
    expect(found, isEmpty);
  });
}
