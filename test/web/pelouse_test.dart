import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les joueurs de l'accueil viennent de la maquette validée. Ces essais
/// rejouent ses preuves (règle du jonglage, mouvements, dessin sans 3D) et
/// vérifient que l'appli porte bien les mêmes scripts.
const _maquette = 'docs/refonte/sources/1-accueil';

void main() {
  for (final (essai, quoi) in [
    ('bresilienne', 'Le jonglage suit la règle des niveaux'),
    ('mouvement', 'Les gestes ne plient aucun membre à l\'envers'),
    ('face', 'Le joueur local reste de face dans le cercle'),
    ('appuis', 'Les appuis restent stables de 30 à 120 Hz'),
    ('allege', 'Un appareil qui peine dessine moins de facettes, sans trou'),
    ('sans3d', 'Sans 3D, les joueurs gardent leurs cheveux et leur visage'),
  ]) {
    test(quoi, () async {
      final r = await Process.run('node', ['$_maquette/essais/$essai.cjs']);
      expect(r.exitCode, 0, reason: '${r.stderr}');
    });
  }

  test('Les 75 silhouettes du profil sont distinctes', () async {
    final r = await Process.run('node', ['test/web/silhouettes.cjs']);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  });

  test('Vers la fiche du match, la date peinte est rendue mot par mot',
      () async {
    final r = await Process.run('node', ['test/web/passage.cjs']);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  });

  test('Le traceur ne repart pas de zéro, et la date peinte redevient nette',
      () async {
    final r = await Process.run('node', ['test/web/pelouse_reste.cjs']);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  });

  test('Dans Mon avatar, il jongle seul puis rend la pelouse à l\'accueil',
      () async {
    final r = await Process.run('node', ['test/web/jongleur_seul.cjs']);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  });

  test('L\'appli dessine les joueurs comme la maquette', () {
    String lis(String f) => File(f).readAsStringSync();
    expect(lis('web/pelouse/scene3d.js'), lis('$_maquette/scene3d.js'));
    // Dans la maquette, les prénoms et l'avatar « toi » sont inventés.
    final jonglage = RegExp(r'const PALIERS=[\s\S]*?const REPOS=');
    expect(
      jonglage.stringMatch(lis('web/pelouse/terrain.js')),
      jonglage.stringMatch(lis('$_maquette/terrain.js')),
    );
  });
}
