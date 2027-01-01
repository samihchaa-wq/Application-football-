// « Mon avatar » : il jongle seul, à son niveau, avec un ami hors de l'image.
// Rejoue le vrai jongleur (docs/refonte/sources/avatars/moteur), sans dessin.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { register } from 'node:module';
import { gunzipSync } from 'node:zlib';

const racine = new URL('../../', import.meta.url),
  lis = (f) => fs.readFileSync(new URL(f, racine));
// Les deux bibliothèques du moteur : celle que l'appli livre, et Node.
globalThis.window = globalThis;
new Function(`${lis('web/pelouse/trois.js')}`)();
globalThis.fflate = { gunzipSync };
register(
  'data:text/javascript,' +
    encodeURIComponent(`const M=${JSON.stringify({ three: ['TROIS', Object.keys(TROIS)], fflate: ['fflate', ['gunzipSync']] })};
      export async function resolve(s,c,n){return s in M?{url:'data:text/javascript,'+M[s][1].map(k=>'export const '+k+'=globalThis.'+M[s][0]+'.'+k).join(';'),shortCircuit:true}:n(s,c)}`),
);
const moteur = new URL('docs/refonte/sources/avatars/', racine),
  [T, { monteOs }, { Squelette }, { Jeu, GESTES }, { Reserve }] = await Promise.all(
    ['three', ...['ossature', 'poses', 'jeu', 'reserve'].map((f) => `${new URL(`moteur/${f}.js`, moteur)}`)].map(
      (f) => import(f),
    ),
  );

const R = new Reserve(JSON.parse(lis('docs/refonte/sources/avatars/manifeste.json')), async (f) =>
    lis(`web/avatars/${f}`),
  ),
  [tete, ...gestes] = await R.prends('tete', ...[1, 2, 3, 4, 5].map((n) => `gestes-${n}`));

const vus = new Set();
for (const niveau of [1, 2, 3, 4, 5]) {
  const o = { g: new T.Group(), os: {}, repos: {}, pere: {}, pieces: [] };
  monteOs(o, tete);
  const S = new Squelette(o),
    J = new Jeu(S, gestes[0], { niveau, graine: 7 + niveau });
  for (const D of gestes.slice(1, niveau)) J.B.plus(D);
  J.recommence({ niveau, montre: true });
  let avant = null,
    ballon = null,
    jongles = 0,
    passes = 0,
    derniere = null;
  for (let i = 0; i < 60 * 60; i++) {
    J.avance(1 / 60);
    const quand = `niveau ${niveau}, ${(i / 60).toFixed(2)} s`,
      P = S.places(),
      b = J.bal.p;
    assert(b.y > 0.2, `le ballon touche l’herbe : ${quand}`);
    // De la main au pied, rien ne saute d'une image à l'autre.
    for (const n of ['tete', 'bassin', 'mainG', 'mainD', 'piedG', 'piedD']) {
      assert(P[n].toArray().every(Number.isFinite), quand);
      if (avant) assert(P[n].distanceTo(avant[n]) < 0.14, `${n} saute : ${quand}`);
    }
    if (ballon) assert(b.distanceTo(ballon) < 0.2, `le ballon saute : ${quand}`);
    assert(Math.min(P.piedG.y, P.piedD.y) > 0.1, `un pied s’enfonce : ${quand}`);
    avant = Object.fromEntries(Object.entries(P).map(([n, p]) => [n, p.clone()]));
    ballon = b.clone();
    // Du ballon reçu au ballon rendu : pas plus de jongles que son niveau.
    const e = J.E[J.bal.i];
    if (e === derniere) continue;
    derniere = e;
    if (e.ami) {
      assert(jongles <= niveau, `${jongles} jongles : ${quand}`);
      if (jongles) passes++;
      jongles = 0;
    } else if (!e.i) {
      const k = e.x.fig || e.x.k;
      jongles++;
      vus.add(k);
      assert(GESTES[k].niv <= niveau, `${GESTES[k].nom} : ${quand}`);
    }
  }
  assert(passes > 6, `${passes} passes au niveau ${niveau}`);
}
assert(vus.size > 15, `il montre ce qu’il sait faire : ${[...vus]}`);
console.log(`Il jongle seul aux cinq niveaux : ${vus.size} gestes, le ballon ne tombe jamais`);
