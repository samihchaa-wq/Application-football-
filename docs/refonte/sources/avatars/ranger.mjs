/* Range les volumes, les cheveux et les gestes en petits fichiers compressés, un par besoin.
     node docs/refonte/sources/avatars/ranger.mjs <matières premières> <dossier des outils>
   Matières premières et outils : voir LISEZ-MOI.md. Sorties : web/avatars/*.bin, et leur liste, manifeste.json, ici.
   Un fichier = [taille de l'entête][entête JSON : P les volumes, D les données][blocs], le tout en gzip. `moteur/reserve.js` les relit.
   Son nom porte l'empreinte de son contenu : un fichier qui change change de nom, les autres restent dans le téléphone. */
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { createHash } from 'node:crypto';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const ICI = path.dirname(fileURLToPath(import.meta.url)),
  SORTIE = path.join(ICI, '../../../../web/avatars'),
  [, , MATIERES, OUTILS] = process.argv;
if (!OUTILS) throw new Error('node ranger.mjs <matières premières> <dossier des outils>');
const { MeshoptEncoder, MeshoptSimplifier } = createRequire(path.resolve(OUTILS, 'x.js'))('meshoptimizer');
await MeshoptEncoder.ready;
await MeshoptSimplifier.ready;
MeshoptSimplifier.useExperimentalFeatures = true;
const lire = (nom) => JSON.parse(fs.readFileSync(path.join(MATIERES, nom + '.json'), 'utf8'));
const dec = (s, Type) => {
  const b = Buffer.from(s, 'base64');
  return new Type(b.buffer.slice(b.byteOffset, b.byteOffset + b.length));
};

/* ---------- l'écriture serrée : un nombre ressemble au précédent, on garde les écarts */
let blocs = [];
const bloc = (a) => {
  const place = blocs.reduce((s, x) => s + x.length, 0);
  blocs.push(Buffer.from(a.buffer, a.byteOffset, a.byteLength));
  return [place, a.byteLength];
};
/* 16 bits, k colonnes : l'écart d'une ligne à l'autre, octets faibles puis octets forts */
const plans = (Q, n, k) => {
  const o = new Uint8Array(n * k * 2);
  for (let c = 0; c < k; c++) {
    let p = 0;
    for (let i = 0; i < n; i++) {
      const v = Q[i * k + c];
      let d = (v - p) & 65535;
      p = v;
      d = d & 32768 ? ~(d << 1) & 65535 : (d << 1) & 65535;
      o[c * 2 * n + i] = d & 255;
      o[(c * 2 + 1) * n + i] = d >> 8;
    }
  }
  return o;
};
const ecarts = (a) => {
  const o = new Uint8Array(a.length);
  let p = 0;
  for (let i = 0; i < a.length; i++) {
    o[i] = (a[i] - p) & 255;
    p = a[i];
  }
  return o;
};
/* une direction sur deux nombres de 12 bits */
const oct = (x, y, z) => {
  const l = Math.abs(x) + Math.abs(y) + Math.abs(z) || 1;
  let a = x / l,
    b = y / l;
  if (z < 0) {
    const t = (1 - Math.abs(b)) * (a < 0 ? -1 : 1);
    b = (1 - Math.abs(a)) * (b < 0 ? -1 : 1);
    a = t;
  }
  return [Math.round(a * 2047), Math.round(b * 2047)];
};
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

/* ---------- les données : chaque tableau = {b: [place, longueur], t: genre, k: colonnes, e: écarts} */
const GENRES = { u16: Uint16Array, i16: Int16Array, i8: Int8Array, u8: Uint8Array };
function tableau(s, t, k, e) {
  const a = typeof s === 'string' ? dec(s, GENRES[t]) : s,
    n = a.length / k;
  if (t === 'u16' || t === 'i16')
    return { b: bloc(plans(new Uint16Array(a.buffer, a.byteOffset, a.length), n, k)), t, k };
  const o = new Uint8Array(a.length),
    u = new Uint8Array(a.buffer, a.byteOffset, a.byteLength);
  for (let i = 0; i < n; i++) for (let c = 0; c < k; c++) o[c * n + i] = u[i * k + c];
  return { b: bloc(e ? ecarts(o) : o), t, k, ...(e ? { e: 1 } : {}) };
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

/* ---------- écrire un fichier */
const manifeste = {};
fs.mkdirSync(SORTIE, { recursive: true });
for (const f of fs.readdirSync(SORTIE)) if (f.endsWith('.bin')) fs.unlinkSync(path.join(SORTIE, f));
function ecris(nom, { P = {}, D = {} }) {
  const entete = Buffer.from(JSON.stringify({ P, D })),
    taille = Buffer.alloc(4);
  taille.writeUInt32LE(entete.length);
  const z = zlib.gzipSync(Buffer.concat([taille, entete, ...blocs]), { level: 9 });
  blocs = [];
  const fichier = `${nom}.${createHash('sha256').update(z).digest('hex').slice(0, 8)}.bin`;
  fs.writeFileSync(path.join(SORTIE, fichier), z);
  manifeste[nom] = [fichier, z.length];
}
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
fs.writeFileSync(path.join(ICI, 'manifeste.json'), JSON.stringify(manifeste, null, 1) + '\n');
for (const [n, [, t]] of Object.entries(manifeste)) console.log(n.padEnd(22), (t / 1024).toFixed(0).padStart(5), 'Ko');
console.log('total', (Object.values(manifeste).reduce((s, x) => s + x[1], 0) / 1024).toFixed(0), 'Ko');
