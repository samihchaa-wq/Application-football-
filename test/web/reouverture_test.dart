import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Exécute `web/sw.js` dans Node, avec un faux téléphone : ce qu'il garde, et
/// ce qu'il redemande au réseau quand l'appli est rouverte.
const _harness = r'''
const fs = require('fs');
const vm = require('vm');
const source = fs.readFileSync('web/sw.js', 'utf8');
const SITE = 'https://exemple.fr/';

function phone(kept, online = {}) {
  const network = [];
  const listeners = {};
  const stores = new Map();
  const href = (r) => new URL(typeof r === 'string' ? r : r.url, SITE).href;
  const open = async (name) => {
    if (!stores.has(name)) stores.set(name, new Map());
    const store = stores.get(name);
    return {
      match: async (r) => store.get(href(r))?.clone(),
      put: async (r, response) => { store.set(href(r), response); },
      add: async (r) => { store.set(href(r), await world.fetch(r)); },
      addAll: async (all) => {
        for (const r of all) store.set(href(r), await world.fetch(r));
      },
      keys: async () => [...store.keys()].map((url) => ({ url })),
      delete: async (r) => store.delete(href(r)),
    };
  };
  const world = {
    URL, Promise, Response, Set, console, setTimeout, clearTimeout,
    fetch: async (r) => {
      const path = href(r).slice(SITE.length);
      network.push(path);
      // L'hébergeur rend la page d'accueil pour une adresse inconnue.
      const type = path.includes('perdu') ? 'text/html' : 'text/plain';
      return new Response(online[path] || 'du réseau', {
        status: 200, headers: { 'content-type': type },
      });
    },
    clients: { claim: async () => {} },
    caches: {
      open,
      keys: async () => [...stores.keys()],
      delete: async (name) => stores.delete(name),
      match: async (r) => {
        for (const store of stores.values()) {
          if (store.has(href(r))) return store.get(href(r)).clone();
        }
        return undefined;
      },
    },
    location: { href: SITE + 'sw.js?v=2', origin: 'https://exemple.fr' },
    registration: { scope: SITE },
    addEventListener: (type, listener) => { listeners[type] = listener; },
  };
  world.self = world;
  vm.createContext(world);
  vm.runInContext(source, world);
  for (const [name, path] of kept) {
    if (!stores.has(name)) stores.set(name, new Map());
    stores.get(name).set(SITE + path, new Response('du téléphone'));
  }
  return {
    network,
    async live(type) {
      let done;
      listeners[type]({ waitUntil: (work) => { done = work; } });
      await done;
    },
    async ask(path) {
      let answer;
      listeners.fetch({
        request: {
          url: SITE + path, method: 'GET', mode: 'cors', destination: '',
          headers: new Headers(),
        },
        respondWith: (response) => { answer = response; },
        waitUntil() {},
      });
      return (await answer).text();
    },
  };
}

(async () => {
  const icons = 'assets/fonts/MaterialIcons-Regular.otf';
  const old = phone([
    ['as-grinta-1', icons + '?v=aaa'],
    ['as-grinta-2', 'build_version.js?v=2'],
    ['as-grinta-3', 'main.dart.js?v=3'],
    ['as-grinta-2', icons],
  ]);
  const result = {
    kept: await old.ask(icons + '?v=aaa'),
    version: await old.ask('build_version.js?v=2'),
    program: await old.ask('main.dart.js?v=3'),
    networkForKept: [...old.network],
    changed: await old.ask(icons + '?v=bbb'),
    changedAgain: await old.ask(icons + '?v=bbb'),
    noVersion: await old.ask(icons),
    check: await old.ask('build_version.js?version-check=5'),
    otherVersion: await old.ask('build_version.js?v=3'),
  };
  result.network = old.network;

  // Une nouvelle version s'installe, puis prend la place de l'ancienne.
  const other = 'assets/assets/fonts/NuitIcones.ttf';
  const updated = phone([['as-grinta-1', icons + '?v=aaa']], {
    'assets/FontManifest.json': JSON.stringify([
      { family: 'A', fonts: [{ asset: icons.slice(7) + '?v=aaa' }] },
      { family: 'B', fonts: [{ asset: other.slice(7) + '?v=ccc' }] },
    ]),
  });
  await updated.live('install');
  await updated.live('activate');
  const during = [...updated.network];
  result.afterUpdate = {
    during: during.filter((path) => path.includes('fonts/')),
    same: await updated.ask(icons + '?v=aaa'),
    changed: await updated.ask(other + '?v=ccc'),
    asked: updated.network.slice(during.length),
  };

  // Les pièces des avatars, de la version 1 à la version 2.
  const avatars = phone([
    ['petit-filet-avatars', 'avatars/tete.aaaaaaaa.bin'],
    ['petit-filet-avatars', 'avatars/coupe-long.bbbbbbbb.bin'],
  ]);
  await avatars.live('activate');
  result.avatars = {
    kept: await avatars.ask('avatars/tete.aaaaaaaa.bin'),
    changed: await avatars.ask('avatars/tete.cccccccc.bin'),
    changedAgain: await avatars.ask('avatars/tete.cccccccc.bin'),
    old: await avatars.ask('avatars/tete.aaaaaaaa.bin'),
    other: await avatars.ask('avatars/coupe-long.bbbbbbbb.bin'),
    lost: await avatars.ask('avatars/perdu.dddddddd.bin'),
    lostAgain: await avatars.ask('avatars/perdu.dddddddd.bin'),
    asked: avatars.network,
  };
  console.log('RESULT ' + JSON.stringify(result));
})().catch((error) => { console.error(error); process.exit(1); });
''';

const _icons = 'assets/fonts/MaterialIcons-Regular.otf';

void main() {
  late final Map<String, dynamic> result;

  setUpAll(() async {
    final run = await Process.run('node', ['-e', _harness]);
    expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
    final line =
        '${run.stdout}'.split('\n').lastWhere((l) => l.startsWith('RESULT '));
    result = jsonDecode(line.substring(7)) as Map<String, dynamic>;
  });

  // Toutes les polices étaient redemandées au réseau à chaque ouverture, avant
  // que l'appli s'affiche : trois quarts de seconde en 4G.
  test('une police ou un programme déjà gardé ne passe plus par le réseau', () {
    expect(result['kept'], 'du téléphone');
    expect(result['version'], 'du téléphone');
    expect(result['program'], 'du téléphone');
    expect(result['networkForKept'], isEmpty);
  });

  test('une police qui a changé est téléchargée une fois, puis gardée', () {
    expect(result['changed'], 'du réseau');
    expect(result['changedAgain'], 'du réseau');
    expect(
      (result['network'] as List).where((a) => a == '$_icons?v=bbb'),
      hasLength(1),
    );
  });

  // L'ancien cache est effacé quand la nouvelle version prend sa place : toutes
  // les polices repassaient par le réseau à l'ouverture suivante.
  test('après une mise à jour, seules les polices changées sont prises', () {
    final after = result['afterUpdate'] as Map;
    expect(after['during'], ['assets/assets/fonts/NuitIcones.ttf?v=ccc']);
    expect(after['same'], 'du téléphone');
    expect(after['changed'], 'du réseau');
    expect(after['asked'], isEmpty);
  });

  // Deux mégaoctets : ils ne doivent pas repartir à chaque mise à jour.
  test('une pièce d’avatar reste dans le téléphone tant qu’elle ne change pas',
      () {
    final avatars = result['avatars'] as Map;
    expect(avatars['kept'], 'du téléphone');
    expect(avatars['other'], 'du téléphone');
    expect(avatars['changed'], 'du réseau');
    expect(avatars['changedAgain'], 'du réseau');
    expect(avatars['asked'], [
      'avatars/tete.cccccccc.bin',
      // L'ancienne est partie, et la page d'accueil n'est jamais gardée.
      'avatars/tete.aaaaaaaa.bin',
      'avatars/perdu.dddddddd.bin',
      'avatars/perdu.dddddddd.bin',
    ]);
  });

  test('sans empreinte dans l’adresse, le réseau reste demandé d’abord', () {
    // Sinon une nouvelle icône manque après une mise à jour.
    expect(result['noVersion'], 'du réseau');
  });

  test('la recherche d’une nouvelle version va toujours au réseau', () {
    expect(result['check'], 'du réseau');
    expect(result['otherVersion'], 'du réseau');
  });
}
