/* Les volumes des joueurs vus en petit : un corps et une tête simples, un cheveu sur dix.
   Tout ce qui tient à la tête est ramené à sa place d'avant la forme du visage : la forme choisie s'applique ensuite, sur le téléphone. */
import { deforme } from '../moteur/forme.js';
import { tour } from '../moteur/bandeau.js';
import { tableau } from '../paquet.mjs';

/* ---------- d'un point du visage ovale à sa place d'avant toute forme */
const OVALE = deforme({});
export function avant(P, N) {
  const p = new Float32Array(P.length),
    n = new Float32Array(N.length),
    e = 6e-4;
  for (let i = 0; i < P.length; i += 3) {
    let x = P[i],
      y = P[i + 1],
      z = P[i + 2];
    for (let k = 0; k < 24; k++) {
      const q = OVALE(x, y, z);
      x += P[i] - q[0];
      y += P[i + 1] - q[1];
      z += P[i + 2] - q[2];
    }
    p.set([x, y, z], i);
    /* l'orientation : le chemin inverse de transforme() */
    const o = OVALE(x, y, z, 0),
      v = [OVALE(x + e, y, z, 0), OVALE(x, y + e, z, 0), OVALE(x, y, z + e, 0)].map(
        (a) => (a[0] - o[0]) * N[i] + (a[1] - o[1]) * N[i + 1] + (a[2] - o[2]) * N[i + 2],
      ),
      l = Math.hypot(...v) || 1;
    n.set(
      v.map((c) => c / l),
      i,
    );
  }
  return [p, n];
}

/* ---------- moins de triangles, le même contour. M = {S : l'outil qui simplifie, E : celui qui range} */
function allege(S, P, N, I, [cible, poids]) {
  const [J] = S.simplifyWithAttributes(I, P, 3, N, 3, [poids, poids, poids], null, cible * 3, 0.3, [
      'Prune',
      'Regularize',
    ]),
    vu = new Map(),
    v = [],
    i = [];
  for (const k of J) {
    let q = vu.get(k);
    if (q === undefined) {
      vu.set(k, (q = v.length));
      v.push(k);
    }
    i.push(q);
  }
  return { v, i };
}
/* les mêmes, rangés pour que les voisins se suivent : rend les points gardés et les triangles */
function simple({ S, E }, P, N, I, c) {
  const a = allege(S, P, N, I, c),
    i = Uint32Array.from(a.i),
    [re, n] = E.reorderMesh(i, true, true),
    v = new Array(n);
  re.forEach((w, k) => {
    if (w !== 0xffffffff) v[w] = a.v[k];
  });
  return { v, i, n };
}
const pris = (s, v, k, Type = s.constructor) => {
  const o = new Type(v.length * k);
  v.forEach((q, i) => {
    for (let c = 0; c < k; c++) o[i * k + c] = s[q * k + c];
  });
  return o;
};

/* ---------- l'écriture : des mètres sur 16 bits, des directions sur 8 */
export function metres(P, k = 3) {
  const lo = Array(k).fill(1e9),
    hi = Array(k).fill(-1e9);
  P.forEach((x, i) => {
    lo[i % k] = Math.min(lo[i % k], x);
    hi[i % k] = Math.max(hi[i % k], x);
  });
  const Q = Uint16Array.from(P, (x, i) => Math.round(((x - lo[i % k]) / (hi[i % k] - lo[i % k] || 1)) * 65535));
  return { lo, hi, q: tableau(Q, 'u16', k) };
}
const sens = (N) =>
  tableau(
    Int8Array.from(N, (x) => Math.round(x * 127)),
    'i8',
    3,
    1,
  );
const triangles = (I) => tableau(Uint16Array.from(I), 'u16', 3);

/* ---------- le corps : combien de triangles garder, et combien l'orientation compte */
const CORPS = {
  maillot: [860, 0.35],
  short: [260, 0.35],
  bras: [640, 0.35],
  jambe: [180, 0.3],
  chaussette: [200, 0.3],
  col: [200, 0.3],
  semelle: [110, 0.2],
  chaussure: [340, 0.3],
};
const lisse = (a, b, x) => {
  const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
export function corps(M, pieces) {
  const L = [];
  let t = 0;
  for (const p of pieces) {
    const c = CORPS[p.mat === 'peau' ? p.zone : p.mat];
    if (!c) continue;
    const { v, i: I, n } = simple(M, p.pos, p.nor, p.idx, c),
      P = pris(p.pos, v, 3),
      N = pris(p.nor, v, 3),
      repos = P.slice();
    /* la peau sous les vêtements se retire : des pièces aussi simples se traverseraient */
    if (p.mat === 'peau')
      for (let i = 0; i < P.length; i += 3) {
        const x = Math.abs(P[i]),
          y = P[i + 1],
          z = P[i + 2],
          e =
            p.zone === 'jambe'
              ? 0.011 * lisse(0.59, 0.625, y) + 0.014 * lisse(0.478, 0.446, y)
              : 0.009 * lisse(0.15, 0.115, (x / 0.943 - 0.185) * 0.3547 - (y - 1.335) * 0.9238 - (z - 0.045) * 0.1444);
        for (let c = 0; c < 3; c++) P[i + c] -= N[i + c] * e;
      }
    /* les os : quatre au plus par point, dont les parts font 255 */
    const SI = pris(p.si, v, 4),
      SW = new Uint8Array(n * 4);
    for (let i = 0; i < n; i++) {
      let s = 0,
        m = 0;
      for (let k = 0; k < 4; k++) {
        const q = Math.round(p.sw[v[i] * 4 + k] * 255);
        SW[i * 4 + k] = q;
        s += q;
        if (q > SW[i * 4 + m]) m = k;
      }
      SW[i * 4 + m] += 255 - s;
      for (let k = 0; k < 4; k++) if (!SW[i * 4 + k]) SI[i * 4 + k] = 0;
    }
    t += I.length / 3;
    L.push({
      mat: p.mat,
      zone: p.zone,
      n,
      p: metres(P),
      ...(p.mat === 'peau' ? { r: metres(repos) } : {}),
      no: sens(N),
      oc: tableau(pris(p.oc, v, 3), 'u8', 3, 1),
      si: tableau(SI, 'u8', 4),
      sw: tableau(SW, 'u8', 4, 1),
      i: triangles(I),
    });
  }
  console.log('corps :', t, 'triangles');
  return L;
}

/* ---------- la tête, ses nez et l'épaisseur de ses barbes. lis(nom, Type) rend une prise */
const TETE = [1200, 0.45],
  /* le nez : une rangée sur six, un point sur quatre */
  RANGEES = [0, 5, 10, 15, 20, 25, 30, 36, 41, 45],
  TOUR = 68;
export function tete(M, lis, NEZ, BARBE) {
  const P = lis('tete.p', Float32Array),
    N = lis('tete.n', Float32Array),
    R = lis('tete.r', Float32Array),
    { v, i: I, n } = simple(M, P, N, lis('tete.i', Uint32Array), TETE);
  const [p, no] = avant(pris(P, v, 3), pris(N, v, 3)),
    { relief } = JSON.parse(Buffer.from(lis('tete.j', Uint8Array)).toString()),
    /* le nez, à la suite les uns des autres */
    pts = RANGEES.flatMap((j) => Array.from({ length: TOUR / 4 }, (_, i) => j * TOUR + i * 4)),
    nez = NEZ.map((k) =>
      avant(pris(lis(`volume_${k}.p`, Float32Array), pts, 3), pris(lis(`volume_${k}.n`, Float32Array), pts, 3)),
    ),
    colle = (L) => Float32Array.from(L.flatMap((x) => [...x])),
    /* de combien une barbe gonfle la peau, en huitièmes de millimètre : vers l'extérieur, vers le bas */
    ba = new Uint8Array(n * BARBE.length * 2);
  let trop = 0;
  BARBE.forEach((b, k) => {
    const e = lis('epaisseur_' + b, Float32Array);
    v.forEach((q, i) => {
      for (let c = 0; c < 2; c++) {
        const x = Math.round(e[q * 2 + c] * 8000);
        trop = Math.max(trop, x);
        ba[i * BARBE.length * 2 + k * 2 + c] = Math.max(0, Math.min(255, x));
      }
    });
  });
  console.log('tête :', n, 'points,', I.length / 3, 'triangles ; barbe la plus épaisse', trop / 8, 'mm');
  return {
    n,
    p: metres(p),
    no: sens(no),
    /* où elle s'attache : le squelette se lit sur la tête d'origine */ r: metres(pris(R, v, 3)),
    lis: tableau(pris(lis('tete.l', Uint8Array), v, 1), 'u8', 1, 1),
    barbe: tableau(ba, 'u8', BARBE.length * 2, 1),
    i: triangles(I),
    nez: {
      rangs: RANGEES.length,
      tour: TOUR / 4,
      p: metres(colle(nez.map((x) => x[0]))),
      no: sens(colle(nez.map((x) => x[1]))),
    },
    relief: { ...relief, z: metres(Float32Array.from(relief.z), 1) },
    bandeau: metres(tour(R), 1),
  };
}

/* ---------- les cheveux d'une coupe : la racine, puis l'écart d'un point au suivant */
const morton = (q) => {
  let m = 0;
  for (let b = 0; b < 5; b++) for (let c = 0; c < 3; c++) m |= ((q[c] >> b) & 1) << (3 * b + c);
  return m;
};
/* une orientation sur deux nombres de 6 bits */
const oct6 = (x, y, z) => {
  const l = Math.abs(x) + Math.abs(y) + Math.abs(z) || 1;
  let a = x / l,
    b = y / l;
  if (z < 0) [a, b] = [(1 - Math.abs(b)) * (a < 0 ? -1 : 1), (1 - Math.abs(a)) * (b < 0 ? -1 : 1)];
  return [Math.round(a * 31), Math.round(b * 31)];
};
export function cheveux(lis, nom, { n, nt, l }) {
  const [P, N] = avant(
      lis(nom + '.p', Float32Array),
      Float32Array.from(lis(nom + '.n', Int8Array), (x) => x / 127),
    ),
    vi = lis(nom + '.vi', Uint8Array),
    vj = lis(nom + '.vj', Uint8Array),
    w = lis(nom + '.w', Uint8Array),
    lo = [1e9, 1e9, 1e9],
    hi = [-1e9, -1e9, -1e9];
  for (let i = 0; i < n; i++)
    for (let c = 0; c < 3; c++) {
      lo[c] = Math.min(lo[c], P[i * nt * 3 + c]);
      hi[c] = Math.max(hi[c], P[i * nt * 3 + c]);
    }
  const q = (i, m) => [0, 1, 2].map((c) => Math.round(((P[i * nt * 3 + c] - lo[c]) / (hi[c] - lo[c])) * m)),
    o = Array.from({ length: n }, (_, i) => i).sort((a, b) => morton(q(a, 31)) - morton(q(b, 31)) || a - b),
    rac = new Uint16Array(n * 3);
  let pas = 0;
  for (let i = 0; i < n; i++)
    for (let j = 1; j < nt; j++)
      for (let c = 0; c < 3; c++)
        pas = Math.max(pas, Math.abs(P[(i * nt + j) * 3 + c] - P[(i * nt + j - 1) * 3 + c]) / 126);
  /* trois points par cheveu suffisent pour la lumière : racine, milieu, pointe */
  const tr = [0, nt >> 1, nt - 1],
    d = new Int8Array(n * (nt - 1) * 3),
    nor = new Int8Array(n * 6),
    om = new Uint8Array(n * 18),
    lar = new Uint8Array(n),
    lg = new Uint8Array(n * nt);
  let droit = true;
  o.forEach((s, i) => {
    rac.set(q(s, 4095), i * 3);
    /* chaque écart part du point tel qu'il sera relu : les erreurs ne s'ajoutent pas */
    const x = [0, 1, 2].map((c) => lo[c] + (rac[i * 3 + c] / 4095) * (hi[c] - lo[c]));
    for (let j = 1; j < nt; j++)
      for (let c = 0; c < 3; c++) {
        const e = Math.max(-127, Math.min(127, Math.round((P[(s * nt + j) * 3 + c] - x[c]) / pas)));
        x[c] += e * pas;
        d[(i * (nt - 1) + j - 1) * 3 + c] = e;
      }
    tr.forEach((j, k) => {
      const m = s * nt + j;
      nor.set(oct6(N[m * 3], N[m * 3 + 1], N[m * 3 + 2]), i * 6 + k * 2);
      for (let c = 0; c < 4; c++) om[i * 18 + k * 6 + c] = Math.round(vi[m * 4 + c] / 17);
      for (let c = 0; c < 2; c++) om[i * 18 + k * 6 + 4 + c] = Math.round(vj[m * 4 + c] / 17);
    });
    lar[i] = w[s];
    for (let j = 0; j < nt; j++) {
      lg[i * nt + j] = vj[(s * nt + j) * 4 + 2];
      if (Math.abs(lg[i * nt + j] - (j / (nt - 1)) * 255) > 2) droit = false;
    }
  });
  /* d'un point à l'autre du même cheveu, l'écart change peu */
  const suite = (a, pt, k) => {
    const b = a.slice();
    for (let i = 0; i < n; i++)
      for (let j = pt - 1; j > 0; j--)
        for (let c = 0; c < k; c++) b[(i * pt + j) * k + c] -= a[(i * pt + j - 1) * k + c];
    return b;
  };
  return {
    n,
    nt,
    l,
    lo,
    hi,
    pas,
    rac: tableau(rac, 'u16', 3),
    d: tableau(suite(d, nt - 1, 3), 'i8', (nt - 1) * 3),
    no: tableau(nor, 'i8', 6),
    om: tableau(suite(om, 3, 6), 'u8', 18),
    lar: tableau(lar, 'u8', 1),
    /* où en est chaque point le long du cheveu, quand ce n'est pas régulier */
    ...(droit ? {} : { lg: tableau(lg, 'u8', nt, 1) }),
  };
}
/* ---------- la masse sombre sous des cheveux crépus : elle se voit entre les brins */
export function masse(M, p, garde) {
  const F = p.fil,
    I = [];
  /* sa lisière, trop fine, traverserait la peau */
  for (let t = 0; t < p.idx.length; t += 3)
    if ([0, 1, 2].every((k) => F[p.idx[t + k] * 4 + 3] > 2)) I.push(p.idx[t], p.idx[t + 1], p.idx[t + 2]);
  const { v, i } = simple(M, p.pos, p.nor, Uint32Array.from(I), [300, 0.3]),
    P = pris(p.pos, v, 3),
    N = pris(p.nor, v, 3);
  v.forEach((q, k) => {
    const d = [P[k * 3], P[k * 3 + 1] - 0.045, P[k * 3 + 2] + 0.022],
      e = Math.hypot(...d) || 1,
      ep = F[q * 4 + 3],
      r = (Math.max(ep - 0.6, 0) * 0.001 * (1 - garde) * 0.8 + 0.003 * (1 - lisse(2, 8, ep))) / e;
    for (let c = 0; c < 3; c++) P[k * 3 + c] -= d[c] * r;
  });
  return { n: v.length, p: metres(P), no: sens(N), i: triangles(i) };
}
