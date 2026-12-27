import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Exécute `web/app_shell.js` dans Node, avec un faux navigateur : on note
/// quand le service worker (la partie de l'appli qui garde les fichiers sur le
/// téléphone et reçoit les notifications) est installé.
const _harness = r'''
const fs = require('fs');
const vm = require('vm');
const source = fs.readFileSync('web/app_shell.js', 'utf8');
const wait = () => new Promise((resolve) => setTimeout(resolve, 5));

function open(controller) {
  const installs = [];
  const timers = [];
  const listeners = { window: {}, document: {}, worker: {} };
  const on = (where) => (type, listener) => {
    (listeners[where][type] ||= []).push(listener);
  };
  const element = () => ({
    style: {}, classList: { add() {} }, setAttribute() {}, appendChild() {},
    addEventListener() {}, remove() {},
  });
  const page = {
    URL, Promise, console, encodeURIComponent, clearTimeout() {},
    setTimeout: (run, delay) => timers.push({ run, delay }),
    setInterval: () => 0,
    AS_GRINTA_WEB_VERSION: '1.0.0+7-abc',
    addEventListener: on('window'),
    history: { replaceState() {} },
    location: { href: 'https://exemple.fr/', replace() {}, reload() {} },
    fetch: async () => ({ ok: false, text: async () => '' }),
    document: {
      visibilityState: 'visible', activeElement: null,
      baseURI: 'https://exemple.fr/', body: element(),
      addEventListener: on('document'), createElement: element,
      getElementById: () => null, querySelector: () => null,
    },
    navigator: {
      onLine: true,
      serviceWorker: {
        controller, ready: new Promise(() => {}),
        register: (address) => {
          installs.push(address);
          return new Promise(() => {});
        },
        addEventListener: on('worker'),
      },
    },
  };
  page.window = page;
  vm.createContext(page);
  vm.runInContext(source, page);
  return {
    installs,
    firstImage() {
      timers.length = 0;
      (listeners.window['flutter-first-frame'] || []).forEach((l) => l({}));
    },
    // Laisse passer les minuteries posées depuis la première image.
    later(limit) {
      timers.splice(0).filter((t) => t.delay <= limit).forEach((t) => t.run());
    },
  };
}

(async () => {
  const result = {};
  const visitor = open(null);
  await wait();
  result.visitorDuringBoot = [...visitor.installs];
  visitor.firstImage();
  result.visitorAtFirstImage = [...visitor.installs];
  visitor.later(5000);
  result.visitorSoonAfter = [...visitor.installs];

  const member = open({});
  await wait();
  result.memberDuringBoot = [...member.installs];
  member.firstImage();
  member.later(60000);
  result.memberInTotal = member.installs.length;
  console.log('RESULT ' + JSON.stringify(result));
  process.exit(0);
})().catch((error) => { console.error(error); process.exit(1); });
''';

const _worker = 'sw.js?v=1.0.0%2B7-abc';

void main() {
  late final Map<String, dynamic> result;

  setUpAll(() async {
    final run = await Process.run('node', ['-e', _harness]);
    expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
    final line =
        '${run.stdout}'.split('\n').lastWhere((l) => l.startsWith('RESULT '));
    result = jsonDecode(line.substring(7)) as Map<String, dynamic>;
  });

  group('toute première ouverture', () {
    // Son installation télécharge les icônes et, sur certains téléphones, une
    // seconde fois tout le programme : pendant l'ouverture, elle prenait la
    // place des fichiers que la personne attend.
    test('rien d’autre que l’appli ne se télécharge avant la première image',
        () {
      expect(result['visitorDuringBoot'], isEmpty);
      expect(result['visitorAtFirstImage'], isEmpty);
    });

    test('le service worker s’installe juste après, une seule fois', () {
      expect(result['visitorSoonAfter'], [_worker]);
    });
  });

  group('ouvertures suivantes', () {
    test('il est vérifié tout de suite, comme avant', () {
      expect(result['memberDuringBoot'], [_worker]);
      expect(result['memberInTotal'], 1);
    });
  });
}
