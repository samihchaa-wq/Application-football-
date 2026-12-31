import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/choix_avatar.dart';

/// Le personnage en 3D est fabriqué dans `docs/refonte/sources/avatars` : ce
/// que l'appli livre doit en venir, et proposer les mêmes choix.
const _sources = 'docs/refonte/sources/avatars';

void main() {
  test('Le personnage livré vient bien de ses sources', () async {
    final r =
        await Process.run('node', ['$_sources/construire.mjs', '--verifie']);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  });

  test('Sans choix, l’appli et le dessin montrent le même avatar', () async {
    final r = await Process.run('node', [
      '--input-type=module',
      '-e',
      "import {DEPART} from './$_sources/moteur/depart.js';"
          'console.log(JSON.stringify(DEPART))',
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect(jsonDecode('${r.stdout}'), Avatar.base.versDessin());
  });

  test('Chaque choix a son image, et aucune image ne traîne', () {
    final attendues = {
      for (final t in TraitAvatar.values)
        if (ChoixAvatar.enImages(t))
          for (final v in t.valeurs) ChoixAvatar.image(t, v),
    };
    final presentes = {
      for (final f in Directory('assets/images/avatar').listSync()) f.path,
    };
    expect(presentes, attendues);
  });

  test('Chaque coupe proposée a ses cheveux', () {
    final pieces = (jsonDecode(
      File('$_sources/manifeste.json').readAsStringSync(),
    ) as Map<String, dynamic>)
        .keys
        .where((n) => n.startsWith('coupe-'))
        .toSet();
    expect(
      pieces,
      {
        for (final v in TraitAvatar.coupe.valeurs)
          if (v.dessin != 'aucune') 'coupe-${v.dessin}',
      },
    );
  });
}
