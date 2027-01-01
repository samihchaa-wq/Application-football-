/* Prépare les joueurs vus en petit (accueil) : des pièces web/avatars/equipe*.bin, tirées de l'avatar complet.
     node legers.mjs <dossier des outils> [dossier où garder les photos]
   Des centaines de photos de l'avatar complet, un choix à la fois, dans un navigateur ; puis on en tire des couches à remélanger.
   Compter un quart d'heure la première fois ; une photo déjà dans le dossier n'est pas reprise. À relancer après ranger.mjs. */
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import { createRequire } from 'node:module';
import { ICI, SORTIE, etagere, image, tableau } from './paquet.mjs';
import * as K from './cuisson/couches.mjs';
import * as V from './cuisson/volumes.mjs';
import { COUPES, NEUTRE, TEINTES, nomCoupe, prises } from './cuisson/prises.mjs';

const [OUTILS, PHOTOS = path.join(os.tmpdir(), 'avatars-photos')] = process.argv.slice(2),
  exige = createRequire(import.meta.url),
  outil = (n) => exige(path.resolve(OUTILS, 'node_modules', n)),
  { buildSync } = outil('esbuild'),
  M = outil('meshoptimizer'),
  manifeste = JSON.parse(fs.readFileSync(path.join(ICI, 'manifeste.json'), 'utf8'));
await Promise.all([M.MeshoptSimplifier.ready, M.MeshoptEncoder.ready]);
M.MeshoptSimplifier.useExperimentalFeatures = true;
const VOL = { S: M.MeshoptSimplifier, E: M.MeshoptEncoder };

/* ---------- les photos */
const place = (n) => path.join(PHOTOS, n + '.raw'),
  /* le dernier fichier d'une prise : s'il est là, elle est complète */
  temoin = (j) =>
    j.s.length && !j.brins && !j.couleurs
      ? j.n + (j.s.at(-1)[0] && '~' + j.s.at(-1)[0])
      : j.nez
        ? j.n + '.n'
        : j.barbe
          ? j.n
          : j.n + '.j';
async function photographie() {
  fs.mkdirSync(PHOTOS, { recursive: true });
  const file = prises().filter((j) => !fs.existsSync(place(temoin(j))));
  if (!file.length) return;
  console.log(file.length, 'prises de vue');
  const code = buildSync({
      entryPoints: [path.join(ICI, 'cuisson/atelier.js')],
      bundle: true,
      write: false,
      format: 'iife',
      globalName: 'Atelier',
      nodePaths: [path.resolve(OUTILS, 'node_modules')],
      target: 'es2022',
    }).outputFiles[0].text,
    serveur = http.createServer((q, r) => {
      if (q.url === '/')
        return r.writeHead(200, { 'content-type': 'text/html' }).end('<!doctype html><script src="/a.js"></script>');
      if (q.url === '/a.js') return r.writeHead(200, { 'content-type': 'text/javascript' }).end(code);
      fs.readFile(path.join(SORTIE, path.basename(q.url)), (e, b) => (e ? r.writeHead(404).end() : r.end(b)));
    });
  await new Promise((r) => serveur.listen(0, '127.0.0.1', r));
  const nav = await exige('playwright').chromium.launch({
      args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
    }),
    total = file.length;
  let fait = 0;
  await Promise.all(
    [1, 2, 3].map(async () => {
      const p = await nav.newPage();
      await p.goto(`http://127.0.0.1:${serveur.address().port}/`);
      await p.evaluate((m) => Atelier.demarre(m), manifeste);
      while (file.length) {
        const j = file.shift(),
          r = await p.evaluate((j) => Atelier.prends(j), j);
        for (const n in r) fs.writeFileSync(place(n), Buffer.from(r[n], 'base64'));
        if (++fait % 20 === 0) console.log(fait, '/', total);
      }
    }),
  );
  await nav.close();
  serveur.close();
}
await photographie();

/* ---------- les lire */
const lis = (n, Type) => {
    const b = fs.readFileSync(place(n));
    return new Type(b.buffer.slice(b.byteOffset, b.byteOffset + b.length));
  },
  json = (n) => JSON.parse(fs.readFileSync(place(n), 'utf8')),
  memo = new Map(),
  photo = (n) => {
    if (!memo.has(n)) memo.set(n, K.lis(fs.readFileSync(place(n))));
    return memo.get(n);
  },
  nu = photo('nez_droit_' + NEUTRE.peau),
  crane = (c) => {
    const n = nomCoupe(c);
    return K.chevelure(...['~n', '~r', '~b'].map((s) => K.lis(fs.readFileSync(place(n + s)))), nu);
  };

/* ---------- les pièces complètes, relues comme sur un téléphone */
const relit = await (async () => {
    const f = path.join(os.tmpdir(), `reserve-${process.pid}.mjs`);
    fs.writeFileSync(
      f,
      buildSync({
        entryPoints: [path.join(ICI, 'moteur/reserve.js')],
        bundle: true,
        write: false,
        format: 'esm',
        platform: 'node',
        nodePaths: [path.resolve(OUTILS, 'node_modules')],
      }).outputFiles[0].text,
    );
    const { deplie } = await import(f);
    fs.unlinkSync(f);
    return (n) => deplie(new Uint8Array(zlib.gunzipSync(fs.readFileSync(path.join(SORTIE, manifeste[n][0])))));
  })(),
  { ecris, fini } = etagere((f) => f.startsWith('equipe'));

/* ---------- la base, commune à tous */
{
  const racine = (n) => json(n).levre.map(Math.sqrt),
    F = K.visage(photo, [racine('levre_0.j'), racine('levre_7.j')]),
    T = { brins: [], ras: [], barbe: [] },
    poids = Object.fromEntries(K.BARBE.map((b) => [b, K.barbu(photo, b)])),
    grille = (n, k, r = 1) => image(F[n], F.boites[n][2] / r, F.boites[n][3] / r, k),
    coupes = Object.fromEntries(TEINTES.map(([c]) => [c, crane({ coupe: c, cotes: 'naturels' })]));
  /* la barbe suit les cheveux (t), ou sa couleur est choisie (u) */
  for (const g of ['t', 'u'])
    for (let k = 0; k < 9; k++) {
      const o = K.teintes(
        TEINTES.map(([coupe, barbe]) => ({
          photo: photo(`${g}_${coupe}_${k}`),
          ...json(`${g}_${coupe}_${k}.j`),
          T: coupes[coupe],
          w: barbe === 'dixJours' ? () => 0 : poids[barbe],
        })),
        nu,
      );
      if (g === 't') {
        T.brins.push(o.brins);
        T.ras.push(o.ras);
      }
      T.barbe.push(o.barbe);
    }
  const complet = relit('tete'),
    L = { chev: complet.lumieres.chev };
  for (const k of ['clair', 'fonce', 'ombre', 'chevD', 'chevR']) L[k] = tableau(complet.lumieres[k], 'u8', 4, 1);
  ecris('equipe', {
    D: {
      os: complet.os,
      lumieres: L,
      corps: V.corps(VOL, relit('corps').corps),
      tete: V.tete(VOL, lis, K.NEZ, K.BARBE),
      visage: {
        ...F,
        peau: { ...F.peau, c: image(F.peau.c, 128, 128, 4) },
        nez: grille('nez', K.NEZ.length),
        yeux: grille('yeux', K.YEUX.length * 6),
        bouche: grille('bouche', K.BOUCHE.length * K.LEVRES.length * 3),
        barbe: grille('barbe', K.BARBE.length, 2),
        sourcils: grille('sourcils', K.SOURCILS.length),
        marques: grille('marques', K.MARQUES.length),
      },
      teintes: T,
      /* l'ordre des choix dans les couches */
      ordre: {
        nez: K.NEZ,
        yeux: K.YEUX,
        bouche: K.BOUCHE,
        levres: K.LEVRES,
        barbe: K.BARBE,
        sourcils: K.SOURCILS,
        marques: K.MARQUES,
      },
    },
  });
}

/* ---------- une pièce par coupe, et par longueur de côtés */
for (const c of COUPES) {
  const n = nomCoupe(c),
    e = json(n + '.j'),
    nom = `equipe-${c.coupe}${c.cotes === 'naturels' ? '' : '-' + c.cotes}`,
    peint = crane(c),
    D = { fond: e.fond, branches: e.branches, peint: image(Buffer.concat(peint), 128, 128, 3) };
  if (e.n) D.brins = V.cheveux(lis, n, e);
  if (c.coupe === 'afro') {
    const k = relit('coupe-afro');
    D.masse = V.masse(VOL, k.base[0], k.brins.garde || 1);
  }
  ecris(nom, { D });
}
fini('equipe.json');
