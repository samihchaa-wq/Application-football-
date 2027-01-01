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

  Set<String> pieces(String liste, String debut) => {
        for (final n in (jsonDecode(File('$_sources/$liste').readAsStringSync())
                as Map<String, dynamic>)
            .keys)
          if (n.startsWith(debut)) n,
      };

  test('Chaque coupe proposée a ses cheveux', () {
    expect(pieces('manifeste.json', 'coupe-'), {
      for (final v in TraitAvatar.coupe.valeurs)
        if (v.dessin != 'aucune') 'coupe-${v.dessin}',
    });
  });

  test('Sur l’accueil aussi, chaque coupe et chaque longueur de côtés',
      () async {
    final r = await Process.run('node', [
      '--input-type=module',
      '-e',
      "import {COUPES,nomCoupe} from './$_sources/cuisson/prises.mjs';"
          "import fs from 'fs';"
          "const t=fs.readFileSync('$_sources/moteur/choix.js','utf8');"
          "const a=t.slice(t.indexOf('AVEC_COTES = [')).split(']')[0];"
          "console.log(JSON.stringify([...a.matchAll(/'(\\w+)'/g)].map(m=>m[1])))",
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    final avecCotes = (jsonDecode('${r.stdout}') as List).cast<String>();
    expect(pieces('equipe.json', 'equipe-'), {
      for (final v in TraitAvatar.coupe.valeurs)
        if (v.dessin != 'aucune')
          for (final c in TraitAvatar.cotes.valeurs)
            if (c.dessin == 'naturels' || avecCotes.contains(v.dessin))
              'equipe-${v.dessin}${c.dessin == 'naturels' ? '' : '-${c.dessin}'}',
    });
  });
}
