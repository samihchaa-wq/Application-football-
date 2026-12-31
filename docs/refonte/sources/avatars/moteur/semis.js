/* les poils du visage, tracés un par un : où ils poussent, dans quel sens, de quelle longueur.
   Chaque poil est une petite courbe posée sur la peau déroulée à plat. L'image qu'on en fait (peinture.js) reste nette à toutes les distances et ne coûte rien à afficher.
   Quelques-uns, les plus relevés, sont aussi de vrais brins : ils cassent la silhouette.
   Rien ici ne touche à l'écran : ce fichier tourne aussi à part. Mesures en mètres sur la tête au repos ; mm quand c'est dit. */
import { ss, g2 } from './forme.js';
import { ELL } from './muscles.js';
export const hasard = (g) => () => {
  g = (g + 0x6d2b79f5) | 0;
  let t = Math.imul(g ^ (g >>> 15), 1 | g);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const mix = (a, b, t) => a + (b - a) * t,
  lim = (x, a, b) => Math.max(a, Math.min(b, x)),
  DEG = 180 / Math.PI;
/* ---------- la peau déroulée : tour de tête à l'horizontale, hauteur à la verticale (et retour sous le menton) */
export const PLAT = { r: 0.105, z: 0.02, k: 0.9, d: 0.14 };
export const plat = (x, y, z, o = [0, 0, 0]) => {
  const d = Math.hypot(x, z + PLAT.z);
  o[0] = Math.atan2(x, z + PLAT.z) * PLAT.r;
  o[1] = y + PLAT.k * (d - PLAT.d);
  o[2] = d;
  return o;
};
/* les deux images : demi-largeur, bas, haut ; taille en points */
export const RECT = {
  barbe: { U: 0.152, v0: -0.238, v1: 0.026, w: 2048, h: 1024 },
  sourcils: { U: 0.114, v0: -0.004, v1: 0.08, w: 2048, h: 512 },
};
/* une courbe qui passe par des points, sans dépasser */
export const courbe = (L) => {
  const n = L.length,
    X = L.map((p) => p[0]),
    Y = L.map((p) => p[1]),
    h = [],
    d = [],
    m = [];
  for (let i = 0; i < n - 1; i++) {
    h[i] = X[i + 1] - X[i];
    d[i] = (Y[i + 1] - Y[i]) / h[i];
  }
  m[0] = d[0];
  m[n - 1] = d[n - 2];
  for (let i = 1; i < n - 1; i++) {
    const a = 2 * h[i] + h[i - 1],
      b = h[i] + 2 * h[i - 1];
    m[i] = d[i - 1] * d[i] <= 0 ? 0 : (a + b) / (a / d[i - 1] + b / d[i]);
  }
  return (x) => {
    if (x <= X[0]) return Y[0];
    if (x >= X[n - 1]) return Y[n - 1];
    let i = 0;
    while (X[i + 1] < x) i++;
    const t = (x - X[i]) / h[i],
      u = t * t,
      v = u * t;
    return (
      (2 * v - 3 * u + 1) * Y[i] +
      (v - 2 * u + t) * h[i] * m[i] +
      (3 * u - 2 * v) * Y[i + 1] +
      (v - u) * h[i] * m[i + 1]
    );
  };
};
const pente = (f, x, e) => (f(x + e) - f(x - e)) / (2 * e);
/* un bruit doux, toujours le même : -1 à 1 */
const h2 = (i, j, g) => {
  let t = Math.imul((i * 374761393 + j * 668265263 + g * 974711) | 0, 1274126177);
  t ^= t >>> 13;
  t = Math.imul(t, 1103515245);
  return ((t ^ (t >>> 16)) >>> 0) / 2147483648 - 1;
};
export const bruit = (x, y, g = 0) => {
  const i = Math.floor(x),
    j = Math.floor(y),
    u = x - i,
    v = y - j,
    a = u * u * (3 - 2 * u),
    b = v * v * (3 - 2 * v);
  return mix(mix(h2(i, j, g), h2(i + 1, j, g), a), mix(h2(i, j + 1, g), h2(i + 1, j + 1, g), a), b);
};
/* ---------- la carte : pour chaque point de l'image déroulée, le point de peau et son orientation */
export function carte(T, r, W = 560, H = 480) {
  const { P, N, I } = T,
    n = P.length / 3,
    G = new Float32Array(W * H * 6),
    D = new Float32Array(W * H).fill(9),
    U = new Float32Array(n),
    V_ = new Float32Array(n),
    R = new Float32Array(n),
    ok = new Uint8Array(n),
    q = [0, 0, 0],
    a0 = r.U / PLAT.r + 0.08;
  for (let i = 0; i < n; i++) {
    const x = P[i * 3],
      y = P[i * 3 + 1],
      z = P[i * 3 + 2];
    if (z < -0.06 || y < -0.24 || y > 0.1) continue;
    plat(x, y, z, q);
    if (Math.abs(q[0]) > a0 * PLAT.r) continue;
    ok[i] = 1;
    U[i] = ((q[0] / r.U) * 0.5 + 0.5) * (W - 1);
    V_[i] = ((q[1] - r.v0) / (r.v1 - r.v0)) * (H - 1);
    R[i] = q[2];
  }
  for (let t = 0; t < I.length; t += 3) {
    const a = I[t],
      b = I[t + 1],
      c = I[t + 2];
    if (!ok[a] || !ok[b] || !ok[c]) continue;
    const x0 = Math.max(0, Math.ceil(Math.min(U[a], U[b], U[c]))),
      x1 = Math.min(W - 1, Math.floor(Math.max(U[a], U[b], U[c]))),
      y0 = Math.max(0, Math.ceil(Math.min(V_[a], V_[b], V_[c]))),
      y1 = Math.min(H - 1, Math.floor(Math.max(V_[a], V_[b], V_[c])));
    if (x1 < x0 || y1 < y0 || x1 - x0 > 60 || y1 - y0 > 60) continue;
    const s = (U[b] - U[a]) * (V_[c] - V_[a]) - (V_[b] - V_[a]) * (U[c] - U[a]);
    if (Math.abs(s) < 1e-9) continue;
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const v = ((x - U[a]) * (V_[c] - V_[a]) - (y - V_[a]) * (U[c] - U[a])) / s,
          w = ((U[b] - U[a]) * (y - V_[a]) - (V_[b] - V_[a]) * (x - U[a])) / s,
          u = 1 - v - w;
        if (u < -1e-5 || v < -1e-5 || w < -1e-5) continue;
        const k = y * W + x,
          d = u * R[a] + v * R[b] + w * R[c];
        /* l'oreille passe devant : on garde la peau la plus proche de l'axe */ if (d >= D[k]) continue;
        D[k] = d;
        const g = k * 6;
        for (let e = 0; e < 3; e++) {
          G[g + e] = u * P[a * 3 + e] + v * P[b * 3 + e] + w * P[c * 3 + e];
          G[g + 3 + e] = u * N[a * 3 + e] + v * N[b * 3 + e] + w * N[c * 3 + e];
        }
      }
  }
  return { G, D, W, H, r };
}
/* lit la carte en (u,v) mètres : o = [x,y,z, nx,ny,nz] ; faux si on sort de la peau */
export function lire(C, u, v, o) {
  const { G, D, W, H, r } = C,
    x = ((u / r.U) * 0.5 + 0.5) * (W - 1),
    y = ((v - r.v0) / (r.v1 - r.v0)) * (H - 1),
    i = Math.floor(x),
    j = Math.floor(y);
  if (i < 0 || j < 0 || i > W - 2 || j > H - 2) return false;
  const k = j * W + i;
  if (D[k] > 8 || D[k + 1] > 8 || D[k + W] > 8 || D[k + W + 1] > 8) return false;
  const a = x - i,
    b = y - j,
    w0 = (1 - a) * (1 - b),
    w1 = a * (1 - b),
    w2 = (1 - a) * b,
    w3 = a * b,
    g = k * 6,
    h = g + W * 6;
  for (let e = 0; e < 6; e++) o[e] = G[g + e] * w0 + G[g + 6 + e] * w1 + G[h + e] * w2 + G[h + 6 + e] * w3;
  const l = Math.hypot(o[3], o[4], o[5]) || 1;
  o[3] /= l;
  o[4] /= l;
  o[5] /= l;
  return true;
}
/* où passe le bord de la mâchoire, tour de tête par tour de tête : là où la peau se retourne vers le cou */
function machoire(C) {
  const { G, D, W, H, r } = C,
    L = new Float32Array(W).fill(NaN);
  for (let i = 0; i < W; i++) {
    let ds = 0;
    for (let j = 0; j < H; j++) {
      const k = j * W + i;
      if (D[k] > 8) continue;
      const y = G[k * 6 + 1],
        n = G[k * 6 + 4] / (Math.hypot(G[k * 6 + 3], G[k * 6 + 4], G[k * 6 + 5]) || 1);
      if (y > -0.085) break;
      if (n < -0.62) ds = 1;
      else if (ds && n > -0.5) {
        L[i] = r.v0 + (j / (H - 1)) * (r.v1 - r.v0);
        break;
      }
    }
  }
  /* on lisse, et on prolonge là où il n'y a rien */ let d = NaN;
  for (let i = W >> 1; i < W; i++) {
    if (isNaN(L[i])) L[i] = d;
    else d = L[i];
  }
  d = NaN;
  for (let i = W >> 1; i >= 0; i--) {
    if (isNaN(L[i])) L[i] = d;
    else d = L[i];
  }
  let A = L.slice(),
    B = new Float32Array(W);
  for (let p = 0; p < 30; p++) {
    for (let i = 0; i < W; i++) B[i] = 0.25 * A[Math.max(0, i - 1)] + 0.5 * A[i] + 0.25 * A[Math.min(W - 1, i + 1)];
    [A, B] = [B, A];
  }
  return (u) => {
    const x = lim(((u / r.U) * 0.5 + 0.5) * (W - 1), 0, W - 1.001),
      i = Math.floor(x);
    return A[i] * (1 - x + i) + A[i + 1] * (x - i);
  };
}
/* ========================================================================= la barbe */
/* la ligne des joues (degrés du tour de tête, hauteur) : naturelle, ou tracée par le barbier */
const JOUE = {
  naturelle: courbe([
    [0, -0.059],
    [8, -0.0596],
    [16, -0.0622],
    [24, -0.0668],
    [31, -0.0692],
    [38, -0.0672],
    [44, -0.0608],
    [49.5, -0.051],
    [54, -0.0395],
    [57.6, -0.027],
    [59.9, -0.014],
    [61.4, 0],
    [62.4, 0.014],
  ]),
  tracee: courbe([
    [0, -0.0592],
    [8, -0.06],
    [16, -0.0632],
    [24, -0.0692],
    [31, -0.0733],
    [38, -0.0728],
    [44, -0.0668],
    [49.5, -0.056],
    [54, -0.043],
    [57.6, -0.029],
    [59.9, -0.015],
    [61.4, 0],
    [62.4, 0.014],
  ]),
};
/* devant l'oreille (hauteur, degrés) */
const OREILLE = courbe([
  [-0.2, 74],
  [-0.135, 76],
  [-0.118, 79],
  [-0.106, 80.5],
  [-0.098, 79.5],
  [-0.091, 76],
  [-0.084, 71.6],
  [-0.077, 67.8],
  [-0.07, 65.6],
  [-0.061, 65.0],
  [-0.05, 66.0],
  [-0.035, 68.6],
  [-0.02, 70.8],
  [-0.005, 71.8],
  [0.1, 72.4],
]);
/* la moustache seule : son dessus et son dessous (écart au milieu, hauteur) ; elle s'affine et finit en pointe juste au-dessus du coin des lèvres */
const MOUST = courbe([
    [0, -0.0606],
    [0.006, -0.0604],
    [0.013, -0.0615],
    [0.02, -0.0637],
    [0.027, -0.0672],
    [0.033, -0.0717],
    [0.038, -0.077],
    [0.043, -0.0846],
  ]),
  DESSOUS = courbe([
    [0, -0.096],
    [0.026, -0.092],
    [0.031, -0.0862],
    [0.0357, -0.0838],
    [0.04, -0.0843],
    [0.043, -0.0852],
  ]);
/* le menton du bouc : demi-largeur selon la hauteur ; une mouche étroite sous la lèvre, puis un arrondi qui suit le menton */
const MENTON = courbe([
  [-0.169, 0.003],
  [-0.1655, 0.0082],
  [-0.16, 0.0126],
  [-0.153, 0.0168],
  [-0.145, 0.0201],
  [-0.137, 0.0221],
  [-0.129, 0.0218],
  [-0.121, 0.0184],
  [-0.114, 0.0132],
  [-0.108, 0.0098],
  [-0.101, 0.0082],
  [-0.094, 0.0078],
]);
/* le tour de bouche : descend le long des lèvres, puis s'arrondit avec le menton */
const TOUR = courbe([
  [-0.166, 0.003],
  [-0.163, 0.0118],
  [-0.158, 0.0192],
  [-0.151, 0.0246],
  [-0.143, 0.0302],
  [-0.134, 0.0348],
  [-0.124, 0.0388],
  [-0.114, 0.0418],
  [-0.104, 0.0438],
  [-0.094, 0.044],
  [-0.085, 0.0428],
  [-0.077, 0.0396],
  [-0.069, 0.0344],
  [-0.062, 0.027],
  [-0.056, 0.02],
]);
const smin = (a, b, k) => Math.min(a, b) - (k * lim(1 - Math.abs(a - b) / k, 0, 1) ** 2) / 4;
/* tout ce qu'un genre de barbe demande. L = longueur (mm) : joues, menton, moustache, pattes ; H = épaisseur (mm), pareil ; g = de combien elle pend sous le menton (mm) ; w = largeur du poil ; pas = écart entre poils (mm) ; joue, cou, fil = largeur du fondu (mm) ; brins = vrais brins en relief, un tracé sur… ; sort = de combien leur pointe dépasse (mm) */
export const BARBES = {
  jours: {
    ligne: 'naturelle',
    L: [2.0, 2.2, 2.0, 1.7],
    H: [0, 0, 0, 0],
    g: 0,
    w: [0.25, 0.37],
    pas: 0.93,
    joue: 13,
    cou: 12,
    fil: 1.2,
    fou: 0.55,
    creux: 0.7,
    meche: 0,
    fond: 0.3,
    plein: 0.94,
    dl: 0.35,
  },
  dixJours: {
    ligne: 'naturelle',
    L: [4.0, 4.6, 4.0, 3.2],
    H: [0.6, 0.8, 0.6, 0.3],
    g: 0,
    w: [0.26, 0.38],
    pas: 0.98,
    joue: 10,
    cou: 9,
    fil: 1.2,
    fou: 0.3,
    creux: 0.6,
    meche: 0.06,
    fond: 0.55,
    plein: 1,
    dl: 0.28,
  },
  courte: {
    ligne: 'tracee',
    L: [7.0, 8.5, 7.0, 5.5],
    H: [1.5, 2.6, 1.8, 0.8],
    g: 0.5,
    w: [0.32, 0.48],
    pas: 0.88,
    joue: 1.6,
    cou: 3.5,
    fil: 1.0,
    fou: 0.17,
    meche: 0.16,
    fond: 0.85,
    plein: 1,
    dl: 0.2,
    brins: 9,
    sort: 0.9,
  },
  degradee: {
    ligne: 'naturelle',
    L: [6.4, 8.5, 7.0, 3.2],
    H: [0.7, 2.6, 1.8, 0.1],
    g: 0.5,
    w: [0.3, 0.46],
    pas: 0.9,
    joue: 12,
    cou: 9,
    fil: 1.0,
    fou: 0.19,
    creux: 0.35,
    meche: 0.14,
    fond: 0.72,
    plein: 1,
    dl: 0.22,
    fondu: 1,
    brins: 9,
    sort: 0.9,
  },
  moyenne: {
    ligne: 'naturelle',
    L: [11, 15, 9.5, 7],
    H: [3.6, 7.0, 3.0, 1.3],
    g: 5,
    w: [0.34, 0.52],
    pas: 0.9,
    joue: 6,
    cou: 6,
    fil: 1.0,
    fou: 0.16,
    meche: 0.24,
    fond: 0.9,
    plein: 1,
    dl: 0.18,
    brins: 7,
    sort: 1.6,
  },
  pleine: {
    ligne: 'naturelle',
    L: [16, 25, 12, 8],
    H: [6.0, 10.5, 4.2, 1.8],
    g: 17,
    w: [0.36, 0.56],
    pas: 0.92,
    joue: 6,
    cou: 6,
    fil: 1.0,
    fou: 0.15,
    meche: 0.3,
    fond: 0.95,
    plein: 1,
    dl: 0.18,
    brins: 6,
    sort: 2.6,
  },
  cercle: {
    ligne: 'tracee',
    L: [7, 8.5, 7.2, 5],
    H: [1.8, 3.4, 2.0, 1],
    g: 1.5,
    w: [0.32, 0.48],
    pas: 0.88,
    joue: 2.2,
    cou: 3.5,
    fil: 1.0,
    fou: 0.17,
    meche: 0.18,
    fond: 0.85,
    plein: 1,
    dl: 0.2,
    brins: 6,
    sort: 1.0,
  },
  bouc: {
    ligne: 'tracee',
    L: [7, 8.5, 7.2, 5],
    H: [1.8, 3.6, 2.0, 1],
    g: 2,
    w: [0.32, 0.48],
    pas: 0.88,
    joue: 2.4,
    cou: 3.5,
    fil: 1.0,
    fou: 0.17,
    meche: 0.18,
    fond: 0.85,
    plein: 1,
    dl: 0.2,
    brins: 5,
    sort: 1.0,
  },
  moustache: {
    ligne: 'tracee',
    L: [8, 8, 8.4, 6],
    H: [2.2, 2.2, 2.6, 1.5],
    g: 0,
    w: [0.32, 0.5],
    pas: 0.86,
    joue: 2.4,
    cou: 3,
    fil: 1.0,
    fou: 0.16,
    meche: 0.2,
    fond: 0.85,
    plein: 1,
    dl: 0.18,
    brins: 5,
    sort: 1.0,
  },
};
/* les lèvres : distance (mm) à la bouche, qui reste toujours dégagée */
const BW = 0.0357,
  BY = -0.089,
  BB = 0.0036,
  YB = (x) => BY + BB * (ELL(x / BW) - 0.35);
function levre(ax, y) {
  const x = Math.min(ax, BW),
    yl = YB(x),
    p = Math.max(0, pente(YB, x, 5e-4)),
    dy = ((y - yl) * 1000) / Math.hypot(1, p);
  if (ax <= BW) return Math.abs(dy);
  return Math.hypot((ax - BW) * 1000, (y - YB(BW)) * 1000);
}
/* ce qu'il faut laisser nu autour : la lèvre du haut, celle du bas, presque rien aux coins */
const nuLevre = (ax, y) => {
  const k = ax / BW,
    b = 1 - ss(0.55, 1.05, k);
  return y < YB(Math.min(ax, BW)) ? 2.2 + 4.6 * b : 2.0 + 2.0 * b;
};
/* la distance (mm) au bord de chaque barbe, positive dedans : [joue ou dessus, cou, lèvres, le reste] */
function contour(nom, b, p, uv, vm, o) {
  const x = p[0],
    y = p[1],
    z = p[2],
    ax = Math.abs(x),
    d = uv[2],
    ph = Math.atan2(ax, z + PLAT.z) * DEG,
    R = d / DEG,
    f = JOUE[b.ligne],
    yc = f(ph),
    pc = pente(f, ph, 0.4) / R,
    joue = ((yc - y) * 1000) / Math.hypot(1, pc),
    po = pente(OREILLE, y, 0.0015) * R,
    ore = ((OREILLE(y) - ph) * R * 1000) / Math.hypot(1, po);
  const lv = z > 0.03 ? levre(ax, y) - nuLevre(ax, y) : 99,
    haut = y > YB(Math.min(ax, BW));
  /* le cou : un plan qui passe un doigt sous la mâchoire, de l'oreille au dessous du menton */ const cou =
    ((y - (-0.1115 - 0.42 * z) + 0.0035 * g2(x / 0.03)) * 1000) / 1.085 -
    (nom === 'bouc' || nom === 'cercle' ? 6.5 : 0);
  const ym = MOUST(ax),
    pm = pente(MOUST, Math.min(ax, 0.0415), 6e-4),
    mst =
      z < 0.05 || (!haut && ax < BW)
        ? -9
        : Math.min(((ym - y) * 1000) / Math.hypot(1, pm), (0.043 - ax) * 1000, (y - DESSOUS(ax)) * 1000);
  o[1] = cou;
  o[2] = lv;
  o[3] = mst;
  if (nom === 'moustache') o[0] = mst;
  else if (nom === 'bouc') {
    const m = ((MENTON(y) - ax) * 1000) / Math.hypot(1, pente(MENTON, y, 8e-4)),
      me = z < 0.05 || haut ? -9 : smin(Math.min(m, (-0.0955 - y) * 1000 + 1.2), cou, 15);
    o[0] = Math.max(me, mst);
    o[4] = mst > me ? 1 : 0;
  } else if (nom === 'cercle') {
    const t = ((TOUR(y) - ax) * 1000) / Math.hypot(1, pente(TOUR, y, 8e-4));
    o[0] = z < 0.045 ? -9 : smin(smin(joue, t, 6), cou, 20);
  } else o[0] = smin(joue, ore, 3);
  o[5] = ph;
  return o;
}
/* le sens du poil, en degrés : 0 = vers le bas, 90 = vers l'oreille */
function sens(p, ph, seule) {
  const ax = Math.abs(p[0]),
    y = p[1],
    mou = ss(-0.0935, -0.0865, y) * ss(0.048, 0.037, ax) * ss(0.07, 0.09, p[2]),
    /* joues : vers le bas et un peu vers l'avant */ j = -15 * ss(26, 46, ph) * ss(-0.025, -0.06, y),
    me = -5 * ss(0.004, 0.02, ax) * ss(-0.1, -0.125, y) * ss(0.05, 0.03, ax),
    m = mix(
      mix(0, 58, ss(0, 0.0135, ax)),
      seule ? mix(76, 58, ss(0.022, 0.04, ax)) : mix(76, 20, ss(0.021, 0.041, ax)),
      ss(0.006, 0.024, ax),
    );
  return [mix(j + me, m, mou), mou];
}
/* où il y a de la barbe, en gros : le tracé fin ne regarde pas ailleurs */
const GZ = { w: 96, h: 66 };
function zone(nom, b, C, vm) {
  const { w, h } = GZ,
    r = RECT.barbe,
    A = new Uint8Array(w * h),
    M = new Uint8Array(w * h),
    p = [0, 0, 0, 0, 0, 0],
    uv = [0, 0, 0],
    o = [0, 0, 0, 0, 0, 0];
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      if (!lire(C, ((i + 0.5) / w - 0.5) * 2 * r.U, r.v0 + ((j + 0.5) / h) * (r.v1 - r.v0), p)) continue;
      plat(p[0], p[1], p[2], uv);
      contour(nom, b, p, uv, vm, o);
      A[j * w + i] = Math.min(o[0], o[1], o[2]) > -8 ? 1 : 0;
    }
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++)
      if (A[j * w + i])
        for (let y = Math.max(0, j - 1); y <= Math.min(h - 1, j + 1); y++)
          for (let x = Math.max(0, i - 1); x <= Math.min(w - 1, i + 1); x++) M[y * w + x] = 1;
  return M;
}
/* ---------- l'épaisseur : une petite carte lisse (mètres) : [relevé de la peau, pente vers le bas]. Pas de bosses : elle monte doucement depuis chaque bord */
export const GR = { w: 192, h: 120 };
function epaisseur(nom, b, C, vm, MZ) {
  const { w, h } = GR,
    r = RECT.barbe,
    D = new Float32Array(w * h * 2),
    p = [0, 0, 0, 0, 0, 0],
    uv = [0, 0, 0],
    o = [0, 0, 0, 0, 0, 0];
  if (!b.H[1] && !b.H[2]) return null;
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      if (!MZ[Math.floor(((j + 0.5) / h) * GZ.h) * GZ.w + Math.floor(((i + 0.5) / w) * GZ.w)]) continue;
      const u = ((i + 0.5) / w - 0.5) * 2 * r.U,
        v = r.v0 + ((j + 0.5) / h) * (r.v1 - r.v0);
      if (!lire(C, u, v, p)) continue;
      plat(p[0], p[1], p[2], uv);
      contour(nom, b, p, uv, vm, o);
      const s = Math.min(o[0], o[1], o[2]);
      if (s <= 0) continue;
      const mou = sens(p, o[5])[1],
        y = p[1],
        men = ss(-0.094, -0.13, y) * ss(0.02, 0.085, p[2]) * (1 - mou),
        pat = ss(-0.078, -0.03, y) * (1 - mou),
        A = b.H,
        T = mix(mix(mix(A[0], A[1], men), A[2], mou), A[3], pat),
        m = ss(0, 2.5 + 1.7 * T, o[0]) * ss(0, 2.5 + 1.5 * T, o[1]) * ss(0, 1.8 + 1.1 * T, o[2]),
        k = (j * w + i) * 2;
      D[k] = T * m * 1e-3;
      D[k + 1] =
        b.g * 1e-3 * ss(-0.108, -0.158, y) * ss(0.015, 0.09, p[2]) * ss(0, 9, o[0]) * ss(0, 8, o[1]) * ss(2, 14, o[2]);
    }
  /* un lissage, pour que la lumière n'y voie aucune facette */ const E = new Float32Array(D.length);
  for (let t = 0; t < 3; t++) {
    for (let j = 0; j < h; j++)
      for (let i = 0; i < w; i++)
        for (let c = 0; c < 2; c++) {
          const k = (j * w + i) * 2 + c;
          E[k] = 0.25 * D[k - (i ? 2 : 0)] + 0.5 * D[k] + 0.25 * D[k + (i < w - 1 ? 2 : 0)];
        }
    for (let j = 0; j < h; j++)
      for (let i = 0; i < w; i++)
        for (let c = 0; c < 2; c++) {
          const k = (j * w + i) * 2 + c;
          D[k] = 0.25 * E[k - (j ? w * 2 : 0)] + 0.5 * E[k] + 0.25 * E[k + (j < h - 1 ? w * 2 : 0)];
        }
  }
  return D;
}
/* lit cette carte en (u,v) */
export function haut(D, u, v, o = [0, 0]) {
  o[0] = o[1] = 0;
  if (!D) return o;
  const { w, h } = GR,
    r = RECT.barbe,
    x = lim(((u / r.U) * 0.5 + 0.5) * w - 0.5, 0, w - 1.001),
    y = lim(((v - r.v0) / (r.v1 - r.v0)) * h - 0.5, 0, h - 1.001),
    i = Math.floor(x),
    j = Math.floor(y),
    a = x - i,
    b = y - j,
    k = (j * w + i) * 2;
  for (let c = 0; c < 2; c++)
    o[c] =
      (D[k + c] * (1 - a) + D[k + 2 + c] * a) * (1 - b) + (D[k + w * 2 + c] * (1 - a) + D[k + w * 2 + 2 + c] * a) * b;
  return o;
}
/* ---------- les poils d'une barbe : rend les traits à peindre et quelques vrais brins
   traits : 12 nombres par poil — départ, milieu, bout (mètres, à plat), largeur (mm), étirement, ton, teinte, hauteur (0-1), force */
export const NT = 12;
export function semeBarbe(nom, T) {
  const b = BARBES[nom],
    C = T.cB || (T.cB = carte(T, RECT.barbe)),
    vm = T.vm || (T.vm = machoire(C)),
    h = hasard(nom.length * 7919 + nom.charCodeAt(0) * 31),
    L = [],
    Br = [],
    o = [0, 0, 0, 0, 0, 0],
    p = [0, 0, 0, 0, 0, 0],
    q = [0, 0, 0, 0, 0, 0],
    uv = [0, 0, 0],
    r = RECT.barbe,
    ga = () => (h() + h() + h() + h() - 2) * 1.7,
    pas = b.pas * 1e-3,
    seule = nom === 'moustache' || nom === 'bouc',
    MZ = zone(nom, b, C, vm),
    Z = epaisseur(nom, b, C, vm, MZ);
  let id = 0,
    iv = 0;
  for (const couche of b.fond > 0.6 ? [0, 1, 1] : [1, 1])
    for (let v = r.v0 + 0.004; v < r.v1 - 0.002; v += pas * 1.35) {
      let ia = 0;
      iv++;
      const mj = Math.min(GZ.h - 1, Math.floor(((v - r.v0) / (r.v1 - r.v0)) * GZ.h)) * GZ.w;
      for (let a = -r.U / PLAT.r; a < r.U / PLAT.r;) {
        const u0 = a * PLAT.r;
        if (!MZ[mj + Math.min(GZ.w - 1, Math.max(0, Math.floor(((u0 / r.U) * 0.5 + 0.5) * GZ.w)))]) {
          a += 0.012;
          ia++;
          continue;
        }
        const ok = lire(C, u0, v, p);
        if (!ok) {
          a += 0.02;
          continue;
        }
        const d0 = Math.hypot(p[0], p[2] + PLAT.z);
        a += (pas * 1.35) / d0;
        ia++;
        const u = u0 + ((h() - 0.5) * pas * 1.5 * PLAT.r) / d0,
          vv = v + (h() - 0.5) * pas * 1.5,
          /* qui reste quand la barbe s'éclaircit : tiré de façon régulière, pour que les poils ne fassent jamais de paquets */ hz =
            (ia * 0.7548776662 + iv * 0.569840291 + h() * 0.22) % 1,
          hl = h(),
          h3 = h(),
          h4 = h(),
          h5 = h(),
          g1 = ga(),
          g2_ = ga();
        if (!lire(C, u, vv, p)) continue;
        plat(p[0], p[1], p[2], uv);
        contour(nom, b, p, uv, vm, o);
        const s = Math.min(o[0], o[1], o[2]);
        if (s < -3.5) continue;
        const X = u * 1000,
          Y = vv * 1000,
          ax = Math.abs(p[0]),
          y = p[1],
          ph = o[5],
          [th, mou] = sens(p, ph, seule),
          men = ss(-0.098, -0.128, y) * ss(0.03, 0.08, p[2]) * (1 - mou),
          pat = ss(-0.078, -0.03, y) * (1 - mou),
          ir = bruit(X / 3.1, Y / 3.1, 3) * 0.55 + bruit(X / 9, Y / 9, 5) * 0.45;
        /* la densité : pleine au milieu, elle se perd vers les joues et le cou */ const fj =
            nom === 'cercle' || nom === 'bouc' || nom === 'moustache'
              ? b.joue
              : mix(b.joue, Math.min(b.joue, 2.6), mou * 0.85),
          dj = ss(-0.1 * fj - 0.35, fj * 0.92, o[0] + ir * fj * 0.22),
          dc = ss(-0.12 * b.cou - 0.2, b.cou * 0.9, o[1] + ir * b.cou * 0.2),
          dl = ss(-0.15, b.fil, o[2] + ir * 0.35);
        let den = dj * dc * dl;
        /* sous la lèvre, deux petits creux de chaque côté de la mouche ; un sillon clair sous le nez */ const yl = YB(
            Math.min(ax, BW),
          ),
          creux = g2((ax - 0.0175) / 0.0068) * g2((y - (yl - 0.0118)) / 0.005) * (y < yl ? 1 : 0);
        den *= 1 - creux * (b.creux ?? 0.12);
        /* la patte se fond dans la coupe */ const fp = ss(0.012, -0.052, y),
          /* dégradée : de moins en moins de poil du menton vers l'oreille */ fa = b.fondu
            ? 1 - (1 - mou) * lim(0.62 * ss(27, 60, ph) + 0.34 * ss(-0.112, -0.045, y) * ss(24, 46, ph), 0, 0.88)
            : 1,
          fd = b.fondu ? mix(0.3, 1, fa) : 1;
        den *= mix(1, mix(fp, 1, 0.25), pat * (1 - mou)) * fd * b.plein;
        if (hz > den) continue;
        const bord = ss(-0.5, 6, Math.min(o[0], o[1])),
          loc = (A) => mix(mix(A[0], A[1], men), A[2], mou) * (1 - pat) + A[3] * pat;
        let l =
          loc(b.L) *
          (1 - b.dl * 0.5 + b.dl * hl) *
          (1 - Math.abs(g2_) * 0.06) *
          mix(0.55, 1, bord) *
          (b.fondu ? mix(0.24, 1, fa) : 1);
        l = Math.min(
          l,
          /* ne passe jamais sur les lèvres */ y > yl && ax < BW + 0.004
            ? Math.max(1.4, (o[2] + 0.5) * mix(1.25, 2.8, ss(0.3, 0.95, Math.sin(th / DEG))))
            : 99,
        );
        if (seule && y > yl) l = Math.min(l, Math.max(2.2, (0.043 - ax) * 1000 * 1.05 + 1.2));
        const c = Math.sign(p[0]) || 1,
          ond = bruit(X / 10, Y / 10, 11) * 9 + bruit(X / 4.2, Y / 4.2, 13) * 6,
          a0 = (th * c + ond * (1 + b.fou) + g1 * b.fou * 46) / DEG,
          sx = PLAT.r / uv[2];
        let dx = Math.sin(a0),
          dy = -Math.cos(a0),
          l1 = l * 1e-3;
        /* le bout suit le sens du poil là où il arrive */ let a1 = a0;
        if (l > 2.5 && lire(C, u + dx * l1 * sx, vv + dy * l1, q)) {
          const e = (sens(q, Math.atan2(Math.abs(q[0]), q[2] + PLAT.z) * DEG, seule)[0] * (Math.sign(q[0]) || 1)) / DEG;
          a1 = a0 + (e - (th * c) / DEG) * 0.8;
        }
        a1 += g2_ * b.fou * 0.35;
        let ex = u + (dx + Math.sin(a1)) * l1 * 0.5 * sx,
          ey = vv + (dy - Math.cos(a1)) * l1 * 0.5;
        /* les poils voisins se rassemblent un peu vers le même bout */ if (b.meche > 0) {
          const M = mix(2.6, 4.4, ss(6, 18, l)),
            i = Math.floor(X / M + h2(Math.floor(Y / (M * 2)), 7, 1) * 0.5),
            j = Math.floor(Y / (M * 2)),
            cx = (i + 0.5 + h2(i, j, 21) * 0.38) * M - h2(Math.floor(Y / (M * 2)), 7, 1) * 0.5 * M,
            k = b.meche * fa * (0.6 + 0.6 * h3) * ss(1, 5, s),
            vx = cx * 1e-3 - u;
          ex += vx * k * 0.75;
        }
        const w = mix(b.w[0], b.w[1], h4) * mix(0.8, 1, bord) * mix(0.72, 1, fa) * (couche ? 1 : 1.15),
          ton = (couche ? 0.98 : 0.6) * (1 + (h5 - 0.5) * 0.62 + ir * 0.12);
        L.push(u, vv, u + dx * l1 * 0.5 * sx, vv + dy * l1 * 0.5, ex, ey, w, sx, ton, h3, 0, couche);
        if (b.brins && couche && s > 0.6 && o[1] > 1.5 && l > 3 && id++ % b.brins === 0)
          Br.push([
            L.length / NT - 1,
            b.sort *
              (0.35 + 1.1 * hl * hl) *
              mix(0.5, 1, bord) *
              ss(0, 6, o[1]) *
              (y < yl && ax < BW + 0.004 ? ss(1, 16, o[2]) : 1),
            l,
          ]);
      }
    }
  return { L: new Float32Array(L), n: L.length / NT, Br, C, Z };
}
/* ========================================================================= les sourcils */
/* mesures en mm sur le visage : c = ligne du milieu [x, hauteur], h = demi-épaisseur, dessus et dessous ; l = longueur du poil ; w = largeur ; n = combien ; dru = densité du début, du corps */
export const SOURCILS = {
  epais: {
    c: [
      [15.5, 40.2],
      [24, 42.6],
      [34, 45.4],
      [45, 47.8],
      [55, 48.6],
      [64, 47.4],
      [72, 44.4],
      [79, 40.4],
      [86.5, 35.4],
    ],
    h: [
      [15.5, 5.0],
      [21, 6.9],
      [29, 7.9],
      [40, 8.1],
      [52, 7.4],
      [62, 6.0],
      [71, 4.3],
      [79, 2.5],
      [86.5, 0.6],
    ],
    l: [9.0, 10.5, 8.0],
    w: [0.4, 0.62],
    n: 640,
    deb: 0.36,
  },
  naturels: {
    c: [
      [17, 40.0],
      [26, 42.2],
      [36, 44.8],
      [46, 46.8],
      [55, 47.4],
      [64, 46.0],
      [72, 43.0],
      [79, 39.2],
      [85.5, 34.8],
    ],
    h: [
      [17, 3.7],
      [23, 5.2],
      [31, 5.9],
      [42, 5.9],
      [53, 5.2],
      [63, 4.2],
      [72, 2.9],
      [79, 1.7],
      [85.5, 0.5],
    ],
    l: [8.0, 9.0, 7.0],
    w: [0.36, 0.54],
    n: 480,
    deb: 0.32,
  },
  fins: {
    c: [
      [19, 39.6],
      [27, 41.8],
      [36, 44.6],
      [45, 46.8],
      [54, 47.6],
      [62, 46.6],
      [70, 43.6],
      [78, 39.2],
      [85, 34.6],
    ],
    h: [
      [19, 2.5],
      [25, 3.5],
      [33, 3.8],
      [44, 3.7],
      [54, 3.2],
      [63, 2.5],
      [71, 1.8],
      [79, 1.1],
      [85, 0.35],
    ],
    l: [6.6, 7.4, 6.0],
    w: [0.32, 0.46],
    n: 390,
    deb: 0.34,
  },
  droits: {
    c: [
      [16, 42.6],
      [26, 43.8],
      [38, 44.8],
      [50, 45.4],
      [61, 45.2],
      [71, 43.6],
      [79, 41.0],
      [86.5, 37.6],
    ],
    h: [
      [16, 4.7],
      [22, 6.3],
      [30, 6.9],
      [42, 6.9],
      [54, 6.2],
      [65, 4.9],
      [75, 3.1],
      [86.5, 0.6],
    ],
    l: [8.6, 9.6, 7.6],
    w: [0.38, 0.58],
    n: 570,
    deb: 0.36,
  },
  arques: {
    c: [
      [18, 37.4],
      [26, 40.6],
      [35, 44.8],
      [44, 48.6],
      [53, 51.2],
      [61, 51.2],
      [69, 48.4],
      [77, 43.2],
      [85.5, 36.0],
    ],
    h: [
      [18, 3.8],
      [24, 5.1],
      [32, 5.6],
      [42, 5.5],
      [52, 4.8],
      [62, 3.8],
      [71, 2.7],
      [79, 1.5],
      [85.5, 0.45],
    ],
    l: [7.8, 8.6, 7.0],
    w: [0.36, 0.52],
    n: 470,
    deb: 0.34,
  },
  fournis: {
    c: [
      [13, 41.0],
      [22, 43.2],
      [33, 45.8],
      [45, 47.8],
      [56, 48.2],
      [66, 46.4],
      [75, 43.0],
      [82, 39.0],
      [89.5, 34.0],
    ],
    h: [
      [13, 6.4],
      [20, 8.7],
      [30, 9.9],
      [43, 9.9],
      [55, 9.0],
      [66, 7.2],
      [75, 5.2],
      [82, 3.2],
      [89.5, 0.9],
    ],
    l: [11.5, 13, 10.5],
    w: [0.42, 0.66],
    n: 900,
    deb: 0.44,
    fou: 1.9,
  },
};
/* du dessin de face (x, y) à la peau déroulée */
function pose(C, x, y, p, uv) {
  let z = 0.105;
  for (let k = 0; k < 7; k++) {
    plat(x, y, z, uv);
    if (!lire(C, uv[0], uv[1], p)) return false;
    z = p[2] + (y - p[1]) * 0;
  }
  plat(x, y, z, uv);
  return lire(C, uv[0], uv[1], p);
}
export function semeSourcils(nom, T) {
  const f = SOURCILS[nom] || SOURCILS.epais,
    C = T.cS || (T.cS = carte(T, RECT.sourcils, 640, 256)),
    li = courbe(f.c),
    ep = courbe(f.h),
    x0 = f.c[0][0],
    x1 = f.c[f.c.length - 1][0],
    Lg = x1 - x0,
    L = [],
    Br = [],
    p = [0, 0, 0, 0, 0, 0],
    uv = [0, 0, 0],
    fo = f.fou || 1;
  /* où finit chaque poil : [angle au départ, au bout] par rapport à la ligne ; 90 = vers le haut */ const an = courbe([
      [0, 74],
      [0.06, 62],
      [0.14, 46],
      [0.26, 31],
      [0.45, 19],
      [0.65, 10],
      [0.85, 3],
      [1, 0],
    ]),
    lo = courbe([
      [0, f.l[0]],
      [0.35, f.l[1]],
      [0.75, f.l[1] * 0.92],
      [1, f.l[2]],
    ]),
    hM = ep(x0 + Lg * 0.33);
  for (const s of [1, -1]) {
    const h = hasard(s > 0 ? 4127 : 9311),
      ga = () => (h() + h() + h() + h() - 2) * 1.7,
      N = [];
    for (let k = 0; k < f.n; k++) {
      let x,
        c,
        g = 0,
        t;
      /* on tire au sort dans la forme, avec un peu d'ordre pour éviter les trous */ do {
        t = (((k + h()) / f.n) * 1.0 + g * 0.618) % 1;
        x = x0 + Lg * t;
        c = h() * 2 - 1;
        g++;
      } while (g < 50 && h() > (ep(x) / hM) * mix(f.deb + 0.22, 1, ss(0, 0.17, t)) + 0.04);
      N.push([t, c, h(), h(), h(), ga(), ga(), k % 5 === 0 ? 0 : 1]);
    }
    /* ceux du dessous d'abord ; puis de la tempe vers le nez, pour que chaque poil recouvre la racine du suivant */ N.sort(
      (a, b) => a[7] - b[7] || b[0] - a[0],
    );
    for (const [t, c, r1, r2, r3, g1, g2_, co] of N) {
      const x = x0 + Lg * t,
        e = ep(x),
        X = x,
        b = bruit(X / 7, c * 2 + s * 9, 31),
        tg = Math.atan(pente(li, x, 0.8));
      /* ceux du haut se couchent vers le bas, ceux du bas remontent : ils se rejoignent sur la ligne */ const conv =
          c * mix(16, 24, ss(0.1, 0.5, t)),
        a0 = (an(t) - conv + b * 7 + g1 * 7 * fo) / DEG + tg,
        l = lo(t) * (0.7 + 0.42 * r1) * (1 - 0.1 * Math.abs(c)),
        y = li(x) + c * e * 0.94 - (t < 0.3 ? e * 0.18 * (1 - t / 0.3) : 0);
      const a1 = a0 - ((conv * 0.35 + an(t) * 0.42) / DEG) * (0.7 + 0.6 * r2) + g2_ * 0.1 * fo,
        P = [[x, y]];
      P.push([x + Math.cos(a0) * l * 0.5, y + Math.sin(a0) * l * 0.5]);
      const tx = P[1][0] + Math.cos(a1) * l * 0.5,
        ty = P[1][1] + Math.sin(a1) * l * 0.5;
      /* au bout du sourcil, les poils filent dans l'axe et ne s'éparpillent pas */ const xm = x1 + 2.2,
        over = Math.max(0, tx - xm);
      P.push([
        tx - over * 0.8,
        mix(ty, li(Math.min(tx, x1)) + (tx > x1 ? (tx - x1) * pente(li, x1 - 1, 0.8) : 0), ss(0.62, 1, t) * 0.72),
      ]);
      const Q = [];
      let ok = 1;
      for (const [a, b_] of P) {
        if (!pose(C, s * a * 1e-3, b_ * 1e-3, p, uv)) {
          ok = 0;
          break;
        }
        Q.push(uv[0], uv[1]);
      }
      if (!ok) continue;
      const w = mix(f.w[0], f.w[1], r2) * mix(1, 0.72, ss(0.72, 1, t)) * mix(0.62, 1, ss(0, 0.13, t)),
        ton = (co ? 1 : 0.66) * mix(1.18, 1, ss(0, 0.12, t)) * (1 + (r3 - 0.5) * 0.55 + b * 0.1);
      L.push(...Q, w, PLAT.r / uv[2], ton, r1, 0.1, co);
      if (co && Math.abs(c) < 0.86 && (L.length / NT) % 4 === 0) Br.push([L.length / NT - 1, 0.9 + 0.5 * r2, l]);
    }
  }
  return { L: new Float32Array(L), n: L.length / NT, Br, C };
}
/* ---------- quelques poils deviennent de vrais brins, couchés sur la barbe : seule leur pointe la quitte. Jamais élargis, jamais en paquets. Rend une couche comme celles de pousse.js */
export function brins(S, LB, nt = 5, serre = 0.6) {
  const { L, Br, C, Z } = S,
    n = Br.length,
    P = new Float32Array(n * nt * 3),
    W = new Uint8Array(n),
    H = new Uint8Array(n),
    rac = new Float32Array(n * 3),
    nor = new Float32Array(n * 3),
    o = [0, 0, 0, 0, 0, 0],
    e = [0, 0];
  let m = 0;
  for (const [i, ht, l] of Br) {
    const k = i * NT,
      D = m * nt * 3;
    let ok = 1;
    for (let j = 0; j < nt; j++) {
      const t = j / (nt - 1),
        a = (1 - t) * (1 - t),
        b = 2 * t * (1 - t),
        c = t * t,
        u = L[k] * a + L[k + 2] * b + L[k + 4] * c,
        v = L[k + 1] * a + L[k + 3] * b + L[k + 5] * c;
      if (!lire(C, u, v, o)) {
        ok = 0;
        break;
      }
      haut(Z, u, v, e);
      const h = e[0] + (j ? ht * Math.pow(t, 1.3) - 0.1 * (1 - t) : -0.35) * 1e-3;
      for (let q = 0; q < 3; q++) P[D + j * 3 + q] = o[q] + o[3 + q] * h;
      /* une barbe longue pend : la pointe tombe */ P[D + j * 3 + 1] -=
        e[1] * (1 + 0.1 * t) + Math.min(1, e[1] / 0.012) * t * t * l * 0.12e-3;
      if (!j)
        for (let q = 0; q < 3; q++) {
          rac[m * 3 + q] = o[q];
          nor[m * 3 + q] = o[3 + q];
        }
    }
    if (!ok) continue;
    W[m] = lim((L[k + 6] * serre * 1e-3) / LB, 1, 255);
    H[m] = L[k + 9] * 255;
    m++;
  }
  return {
    frac: 1,
    n: m,
    nt,
    P: P.slice(0, m * nt * 3),
    W: W.slice(0, m),
    H: H.slice(0, m),
    pointe: 0.12,
    rac: rac.slice(0, m * 3),
    nor: nor.slice(0, m * 3),
  };
}
