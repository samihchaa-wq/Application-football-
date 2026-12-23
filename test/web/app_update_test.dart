import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Exécute `web/app_shell.js` dans Node, avec un faux navigateur : une nouvelle
/// version est en ligne, et la personne quitte l'appli puis y revient.
const _harness = r'''
const fs = require('fs');
const vm = require('vm');
const source = fs.readFileSync('web/app_shell.js', 'utf8');
const wait = () => new Promise((resolve) => setTimeout(resolve, 5));

function open() {
  const calls = [];
  const listeners = { window: {}, document: {}, worker: {} };
  const on = (where) => (type, listener) => {
    (listeners[where][type] ||= []).push(listener);
  };
  const element = () => ({
    style: {}, classList: { add() {} }, setAttribute() {}, appendChild() {},
    addEventListener() {}, remove() {},
  });
  const page = {
    URL, Promise, console, setTimeout: () => 0, clearTimeout() {},
    setInterval: () => 0, encodeURIComponent,
    AS_GRINTA_WEB_VERSION: 'ancienne',
    addEventListener: on('window'),
    history: { replaceState() {} },
    location: {
      href: 'https://exemple.fr/#/matches',
      replace: () => calls.push('nouvelle version'),
      assign: () => calls.push('nouvelle version'),
      reload: () => calls.push('rechargée'),
    },
    fetch: async (url) => ({
      ok: true,
      text: async () => "AS_GRINTA_WEB_VERSION = 'nouvelle'",
    }),
    document: {
      visibilityState: 'visible', activeElement: null,
      baseURI: 'https://exemple.fr/', body: element(),
      addEventListener: on('document'), createElement: element,
      getElementById: () => null, querySelector: () => null,
    },
    navigator: {
      onLine: true,
      serviceWorker: {
        controller: {}, ready: new Promise(() => {}),
        register: () => new Promise(() => {}),
        addEventListener: on('worker'),
      },
    },
  };
  page.window = page;
  vm.createContext(page);
  vm.runInContext(source, page);
  const fire = (where, type, event = {}) =>
    (listeners[where][type] || []).forEach((listener) => listener(event));
  fire('window', 'flutter-first-frame');
  return {
    page, calls, fire,
    async leaves() {
      await wait();
      page.document.visibilityState = 'hidden';
      fire('document', 'visibilitychange');
      page.document.visibilityState = 'visible';
      fire('document', 'visibilitychange');
      await wait();
      return calls.splice(0);
    },
  };
}

(async () => {
  const result = {};
  result.idle = await open().leaves();
  const busy = {
    live: (page, value) => { page.asGrintaKeepOpen = value; },
    entry: (page, value) => { page.asGrintaUnsavedChanges = () => value; },
    keyboard: (page, value) => {
      page.document.activeElement = value ? { tagName: 'INPUT' } : null;
    },
  };
  for (const [name, set] of Object.entries(busy)) {
    const app = open();
    set(app.page, true);
    const during = await app.leaves();
    app.fire('worker', 'controllerchange');
    during.push(...app.calls.splice(0));
    set(app.page, false);
    result[name] = { during, after: await app.leaves() };
  }

  const closing = open();
  const asks = () => {
    let asked = false;
    closing.fire('window', 'beforeunload', {
      preventDefault() { asked = true; },
    });
    return asked;
  };
  const before = asks();
  busy.entry(closing.page, true);
  result.closing = [before, asks()];
  process.stdout.write(JSON.stringify(result));
  process.exit(0);
})().catch((error) => { console.error(error); process.exit(1); });
''';

void main() {
  test('une nouvelle version n’efface jamais un travail en cours', () async {
    final result = await Process.run('node', ['-e', _harness]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final output = jsonDecode(result.stdout as String) as Map<String, dynamic>;

    expect(output['idle'], ['nouvelle version']);
    // Le pilote du Live qui verrouille son téléphone, une saisie pas encore
    // enregistrée, un champ de texte ouvert : l'appli attend la fin.
    for (final busy in ['live', 'entry', 'keyboard']) {
      expect(
        output[busy],
        {
          'during': <String>[],
          'after': ['nouvelle version'],
        },
        reason: busy,
      );
    }
    // Fermer la page : le navigateur ne demande que s'il y a une saisie.
    expect(output['closing'], [false, true]);
  });
}
