import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// La pelouse de l'accueil et le jongleur de « Mon avatar », rejoués sans
/// écran à partir de ce que l'appli livre.
void main() {
  for (final (essai, quoi) in [
    (
      'bresilienne.cjs',
      'Sur l\'accueil, chacun joue à son niveau, le ballon ne tombe jamais et '
          'rien ne saute',
    ),
    ('jongleur.mjs', 'Dans Mon avatar, il jongle seul, du niveau 1 au 5'),
    (
      'passage.cjs',
      'Vers la fiche du match, la date peinte est rendue mot par mot',
    ),
    (
      'pelouse_reste.cjs',
      'Le traceur ne repart pas de zéro, et la date peinte redevient nette',
    ),
  ]) {
    test(
      quoi,
      () async {
        final r = await Process.run('node', ['test/web/$essai']);
        expect(r.exitCode, 0, reason: '${r.stderr}');
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }
}
