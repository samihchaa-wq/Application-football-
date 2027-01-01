/* Range les volumes, les cheveux et les gestes en petits fichiers compressés, un par besoin.
     node docs/refonte/sources/avatars/ranger.mjs <matières premières> <dossier des outils>
   Matières premières et outils : voir LISEZ-MOI.md. Sorties : web/avatars/*.bin, et leur liste, manifeste.json, ici. */
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { bloc, dec, ecarts, etagere, oct, plans, tableau } from './paquet.mjs';

const [, , MATIERES, OUTILS] = process.argv;
if (!OUTILS) throw new Error('node ranger.mjs <matières premières> <dossier des outils>');
const { MeshoptEncoder, MeshoptSimplifier } = createRequire(path.resolve(OUTILS, 'x.js'))('meshoptimizer');
await MeshoptEncoder.ready;
await MeshoptSimplifier.ready;
MeshoptSimplifier.useExperimentalFeatures = true;
const lire = (nom) => JSON.parse(fs.readFileSync(path.join(MATIERES, nom + '.json'), 'utf8'));

const VIDE = 0xffffffff;

/* ---------- un volume. La tête d'abord : les coupes se repèrent sur l'ordre de ses points */
let tete = null;
function volume(p) {
  const pos = dec(p.pos, Float32Array),
    nor = dec(p.nor, Float32Array),
    idx = dec(p.idx, Uint32Array),
    oc = dec(p.oc, Uint8Array),
    si = p.si && dec(p.si, Uint8Array),
    sw = p.sw && dec(p.sw, Float32Array),
    [re, n] = MeshoptEncoder.reorderMesh(idx, true, true),
    lo = [1e9, 1e9, 1e9],
    hi = [-1e9, -1e9, -1e9];
  for (let i = 0; i < pos.length; i++) {
    lo[i % 3] = Math.min(lo[i % 3], pos[i]);
    hi[i % 3] = Math.max(hi[i % 3], pos[i]);
  }
  const Q = new Uint16Array(n * 3),
    N = new Uint16Array(n * 2),
    A = new Uint8Array(n * 3),
    SI = si && new Uint8Array(n * 4),
    SW = sw && new Uint8Array(n * 4);
  for (let v = 0; v < re.length; v++) {
    const w = re[v];
    if (w === VIDE) continue;
    for (let c = 0; c < 3; c++) {
      Q[w * 3 + c] = Math.round(((pos[v * 3 + c] - lo[c]) / (hi[c] - lo[c])) * 65535);
      A[c * n + w] = oc[v * 3 + c];
    }
    const o = oct(nor[v * 3], nor[v * 3 + 1], nor[v * 3 + 2]);
    N[w * 2] = o[0] + 2048;
    N[w * 2 + 1] = o[1] + 2048;
    if (si) {
      let s = 0,
        m = 0;
      for (let c = 0; c < 4; c++) {
        SI[c * n + w] = sw[v * 4 + c] > 0.002 ? si[v * 4 + c] : 0;
        const q = Math.round(sw[v * 4 + c] * 255);
        SW[c * n + w] = q;
        s += q;
        if (q > SW[m * n + w]) m = c;
      }
      SW[m * n + w] += 255 - s;
    }
  }
  /* les triangles : l'écart avec le dernier point nouveau */
  const V = [];
  let h = 0;
  for (const i of idx) {
    let d = h - i;
    if (d === 0) h++;
    while (d > 127) {
      V.push((d & 127) | 128);
      d >>>= 7;
    }
    V.push(d);
  }
  const q = {
    mat: p.mat,
    n,
    t: idx.length,
    lo,
    hi,
    pos: bloc(plans(Q, n, 3)),
    nor: bloc(plans(N, n, 2)),
    oc: bloc(ecarts(A)),
    idx: bloc(new Uint8Array(V)),
  };
  if (p.zone) q.zone = p.zone;
  /* le fil du poil : le numéro de la mèche à part, le reste sur 16 bits */
  if (p.fil) {
    const F = dec(p.fil, Float32Array),
      G = new Float32Array(n * 4),
      M = new Uint16Array(n),
      K = new Uint16Array(n * 4),
      l = [1e9, 1e9, 1e9, 1e9],
      g = [-1e9, -1e9, -1e9, -1e9];
    for (let v = 0; v < re.length; v++) {
      const w = re[v];
      if (w === VIDE) continue;
      const m = Math.max(0, Math.floor(F[v * 4] / 400 + 0.5));
      M[w] = m;
      [F[v * 4] - m * 400, F[v * 4 + 1], Math.max(-8, Math.min(40, F[v * 4 + 2])), F[v * 4 + 3]].forEach((x, c) => {
        G[w * 4 + c] = x;
        l[c] = Math.min(l[c], x);
        g[c] = Math.max(g[c], x);
      });
    }
    for (let i = 0; i < n * 4; i++) K[i] = Math.round(((G[i] - l[i % 4]) / (g[i % 4] - l[i % 4] || 1)) * 65535);
    q.fil = bloc(plans(K, n, 4));
    q.fim = bloc(plans(M, n, 1));
    q.fl = l;
    q.fg = g;
  }
  if (si) {
    q.si = bloc(SI);
    q.sw = bloc(ecarts(SW));
  }
  /* la tête : son relief de face, et ce qui se lit point par point */
  if (p.face) {
    const z = dec(p.face.z, Float32Array),
      fini = z.filter(Number.isFinite),
      l = fini.reduce((a, b) => Math.min(a, b), 9),
      g = fini.reduce((a, b) => Math.max(a, b), -9),
      k = Uint16Array.from(z, (v) => (Number.isFinite(v) ? Math.round(((v - l) / (g - l)) * 65535) : 0));
    q.face = { ...p.face, z: bloc(plans(k, k.length, 1)), zl: l, zg: g, zn: z.length };
    tete = { re, n, A };
    for (const [c, k] of [
      ['lis', 1],
      ['zo', 2],
      ['ore', 1],
    ])
      if (p[c]) q[c] = bloc(surTete(p[c], k));
  }
  /* les ombres que cette coupe pose sur la tête */
  if (p.zone === 'coupe')
    for (const [c, k] of [
      ['omt', 3],
      ['ren', 1],
    ])
      if (p[c]) q[c] = bloc(surTete(p[c], k));
  return q;
}
function surTete(s, k) {
  const o = dec(s, Uint8Array),
    n = tete.n,
    E = new Uint8Array(n * k);
  if (o.length !== tete.re.length * k) throw new Error('pièce faite pour une autre tête');
  for (let v = 0; v < tete.re.length; v++) {
    const w = tete.re[v];
    if (w !== VIDE) for (let c = 0; c < k; c++) E[c * n + w] = o[v * k + c];
  }
  return ecarts(E);
}

/* ---------- le corps, allégé : trois fois moins de triangles, le même contour. Combien en garder, et combien l'orientation compte */
const CORPS = {
  maillot: [11000, 0.5],
  short: [2600, 0.45],
  bras: [4200, 0.5],
  jambe: [1800, 0.45],
  chaussette: [2200, 0.45],
  col: [2200, 0.5],
  lacet: [2400, 0.4],
  semelle: [1300, 0.35],
  chaussure: [4200, 0.5],
};
const b64 = (a) => Buffer.from(a.buffer, a.byteOffset, a.byteLength).toString('base64');
function allege(p, [cible, poids]) {
  const P = dec(p.pos, Float32Array),
    N = dec(p.nor, Float32Array),
    I = dec(p.idx, Uint32Array),
    [J] = MeshoptSimplifier.simplifyWithAttributes(I, P, 3, N, 3, [poids, poids, poids], null, cible * 3, 0.02, [
      'Prune',
      'Regularize',
    ]),
    vu = new Map(),
    points = [],
    triangles = Uint32Array.from(J, (k) => {
      let q = vu.get(k);
      if (q === undefined) {
        vu.set(k, (q = points.length));
        points.push(k);
      }
      return q;
    }),
    prends = (s, Type, k) => {
      const a = dec(s, Type),
        o = new Type(points.length * k);
      points.forEach((v, i) => {
        for (let c = 0; c < k; c++) o[i * k + c] = a[v * k + c];
      });
      return b64(o);
    };
  return {
    mat: p.mat,
    zone: p.zone,
    pos: prends(p.pos, Float32Array, 3),
    nor: prends(p.nor, Float32Array, 3),
    oc: prends(p.oc, Uint8Array, 3),
    si: prends(p.si, Uint8Array, 4),
    sw: prends(p.sw, Float32Array, 4),
    idx: b64(triangles),
  };
}

const guides = (g) => ({
  n: g.n,
  nt: g.nt,
  lo: g.lo,
  hi: g.hi,
  ec: g.ec,
  rac: tableau(g.rac, 'u16', 3),
  d: tableau(g.d, 'i8', (g.nt - 1) * 3),
  ...(g.den ? { den: tableau(g.den, 'u8', 1) } : {}),
});
const brins = (k) => ({
  ...k,
  g: (k.g || []).map(guides),
  ...(k.zone ? { zone: tableau(k.zone, 'u8', 1) } : {}),
  ...(k.peau ? { peau: { b: bloc(surTete(k.peau, 1)), t: 'u8', k: 1, e: 1 } } : {}),
});

/* les pièces des joueurs vus en petit (equipe…) viennent d'ailleurs : legers.mjs */
const { ecris, fini } = etagere((f) => !f.startsWith('equipe'));
const triangles = (P) => P.reduce((s, p) => s + p.t / 3, 0);

{
  const P = { tete: lire('tete').map(volume) },
    L = lire('lumieres'),
    T = lire('tapis'),
    O = lire('ore');
  ecris('tete', {
    P,
    D: {
      os: lire('os'),
      lumieres: Object.fromEntries(
        Object.entries(L).map(([k, v]) => [k, typeof v === 'string' ? tableau(v, 'u8', 4, 1) : v]),
      ),
      tapis: {
        ...T,
        rac: tableau(T.rac, 'u16', 3),
        nor: tableau(T.nor, 'i8', 3),
        sens: tableau(T.sens, 'i8', 3),
        bord: tableau(T.bord, 'u8', 1),
      },
      ore: { ...O, d: tableau(O.d, 'u8', 4, 1) },
    },
  });
}
{
  const P = { corps: lire('corps').map((p) => volume(allege(p, CORPS[p.mat === 'peau' ? p.zone : p.mat]))) };
  console.log('corps :', triangles(P.corps), 'triangles');
  ecris('corps', { P });
}
for (const f of fs.readdirSync(MATIERES).sort()) {
  const m = /^brins_([a-zA-Z]+)\.json$/.exec(f);
  if (!m || m[1] === 'b') continue;
  const base = 'base_' + m[1],
    aBase = m[1] === 'afro';
  ecris('coupe-' + m[1], {
    D: { brins: brins(lire('brins_' + m[1])) },
    P: aBase ? { base: lire(base).map(volume) } : {},
  });
}
/* les gestes : un fichier par niveau, qui n'ajoute que les siens */
{
  const G = lire('gestes'),
    V = dec(G.b64, Int16Array),
    NQ = 52,
    NIVEAUX = [
      ['pied'],
      ['inter'],
      ['cuisse', 'tete'],
      ['exter', 'poitrine', 'epaule', 'talon', 'pigeon', 'tour', 'inverse', 'sol'],
    ],
    niveau = (n) => {
      const i = NIVEAUX.findIndex((L) => L.includes(n.split('_')[0]));
      return i < 0 ? 5 : i + 1;
    };
  for (let k = 1; k <= 5; k++) {
    const { b64: _, U, ...commun } = G,
      a = U.filter((u) => niveau(u.n) === k);
    ecris('gestes-' + k, {
      D: {
        ...(k === 1 ? commun : {}),
        U: a.map(({ o, ...u }) => ({ ...u, V: tableau(V.slice(o, o + u.k * NQ), 'i16', NQ) })),
      },
    });
  }
}
fini('manifeste.json');
