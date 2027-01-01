/* les muscles du visage : pour chaque point de peau, un déplacement. Des mesures seulement : ce fichier sert aussi au calcul à part. */
export const ss = (a, b, x) => {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
  },
  g2 = (x) => Math.exp(-x * x),
  mix = (a, b, t) => a + (b - a) * t,
  lim = (x, a, b) => Math.max(a, Math.min(b, x)),
  smax = (a, b, k) => 0.5 * (a + b + Math.sqrt((a - b) * (a - b) + k * k));
/* ---------- les muscles : chacun déplace doucement la peau. s = +1 côté gauche du personnage, -1 côté droit */
export const MUSCLES = [
  'souG',
  'souD',
  'triG',
  'triD',
  'jaw',
  'lev',
  'lab',
  'moue',
  'jouG',
  'jouD',
  'sohG',
  'sohD',
  'soiG',
  'soiD',
  'sofG',
  'sofD',
  'nar',
  'etiG',
  'etiD',
];
export const BOU = { w: 0.0357, y: -0.0838 };
/* mesures communes, calées sur les dessins : b = creux de la bouche au repos ; s = sourire [début, rondeur, montée] ; c = trait des cils [début, fin, puissance, largeur, assise] */
export const REGL = {
  b: 0.0036,
  s: [-0.35, 2.1, 0.0116],
  c: [0.46, 0.27, 0.72, 1, 0.26],
};
/* la courbe de la bouche : un arc d'ellipse, presque plat au milieu, qui ne monte qu'aux bouts (relevé sur les dessins) */
export const ELL = (u) => {
  u = Math.min(1, Math.abs(u)) / 1.15;
  return (1 - Math.sqrt(1 - u * u)) / 0.50618;
};
export const ligneBouche = (x, B) => B.y + REGL.b * (ELL(x / B.w) - 0.35);
const O = [0, 0, 0];
/* déplacement du point (x,y,z) pour un muscle à fond. cote : +1 au-dessus de la bouche, -1 dessous, 0 = d'après la hauteur */
export function champ(m, x, y, z, cote, B, o = O) {
  o[0] = o[1] = o[2] = 0;
  const n = m.slice(0, 3),
    s = m.length > 3 && m[3] === 'D' ? -1 : 1,
    X = s * x,
    ax = Math.abs(x);
  if (n === 'sou' || n === 'tri' || n === 'eti') {
    if (z < -0.02) return o;
    const t = X / B.w,
      yl = ligneBouche(x, B),
      d = y - yl;
    const t0 = n === 'sou' ? REGL.s[0] : -0.35;
    let a = t <= t0 ? 0 : t < 1 ? Math.pow((t - t0) / (1 - t0), n === 'sou' ? REGL.s[1] : 1.8) : 1;
    const lat = X > B.w ? g2((X - B.w) / 0.027) : 1,
      v = (d > 0 ? g2(d / 0.0225) : g2(d / 0.0225)) * lat * a * ss(-0.02, 0.04, z);
    if (n === 'sou') {
      /* au ras de la bouche, la courbe reste un arc d'ellipse ; plus loin, la peau suit en douceur */ const pr =
          1 - ss(0.003, 0.014, Math.abs(d)),
        q0 = g2(d / 0.0225) * lat * ss(-0.02, 0.04, z),
        al = t <= 0 ? 0 : t < 1 ? ELL(t) : 1,
        ah = t <= 0 ? 0 : t < 1 ? t : 1,
        vy = q0 * mix(a, al, pr),
        dx = 0.0092 * q0 * mix(a, ah, pr);
      o[0] = s * dx;
      o[1] = REGL.s[2] * vy;
      o[2] = -7.0 * ((ax + dx) * (ax + dx) - ax * ax) * vy;
      /* le milieu s'aplatit contre les dents */ if (ax < B.w) {
        const c = 1 - (x / B.w) * (x / B.w);
        o[2] -= 0.001 * c * g2(d / 0.012);
      }
      /* la pommette monte et se gonfle */ const w =
        g2((X - 0.06) / 0.031) * (y > -0.046 ? g2((y + 0.046) / 0.02) : g2((y + 0.046) / 0.0265)) * ss(0, 0.05, z);
      o[0] += s * 0.0032 * w;
      o[1] += 0.0064 * w;
      o[2] += 0.005 * w;

      const q = g2((X - 0.0225) / 0.011) * g2((y + 0.052) / 0.012) * ss(0.05, 0.1, z);
      o[0] += s * 0.0016 * q;
      o[1] += 0.0014 * q;
    } else if (n === 'tri') {
      o[0] = s * 0.0016 * v;
      o[1] = -0.0088 * v;
      o[2] = -0.0012 * v;
      const c = g2(x / 0.026) * g2((y + 0.122) / 0.016) * ss(0.03, 0.09, z);
      o[1] += 0.0016 * c;
      o[2] += 0.0014 * c;
    } else {
      const dx = 0.006 * v;
      o[0] = s * dx;
      o[2] = -7.0 * ((ax + dx) * (ax + dx) - ax * ax) * v;
    }
    return o;
  }
  if (n === 'jaw') {
    const yl = ligneBouche(x, B),
      d = y - yl;
    let W;
    /* le coin descend un peu, le milieu beaucoup : une bouche ronde en bas */ if (ax < B.w) {
      const u = ax / B.w,
        W0 = ss(0.012, -0.03, d);
      if (cote > 0 || (!cote && d >= 0)) W = W0 * Math.pow(u, 5);
      else W = W0 + (1 - W0) * Math.pow(Math.max(0, 1 - Math.pow(u, 3.2)), 0.52);
    } else {
      const b = 0.55 * (ax - B.w);
      W = ss(0.012 + b, -0.03 - b, d);
    }
    W *= mix(ss(-0.09, 0.0, z), ss(0.03, 0.075, z), ss(-0.1, -0.15, y));
    W *= ss(-0.24, -0.17, y) * ss(-0.02, -0.05, y);
    const th = 0.235;
    o[1] = -th * Math.max(0, z) * W;
    o[2] = th * (y + 0.01) * 0.42 * W;
    o[0] = -x * 0.05 * W;
    return o;
  }
  if (n === 'lev') {
    const yl = ligneBouche(x, B),
      d = y - yl;
    if (cote < 0 || (!cote && d < 0) || ax > B.w) return o;
    const c = Math.pow(Math.max(0, 1 - Math.pow(ax / B.w, 2.4)), 0.8);
    const v = c * g2(Math.max(0, d) / 0.0125) * ss(0.05, 0.1, z);
    o[1] = 0.0062 * v;
    o[2] = 0.0004 * v;
    return o;
  }
  if (n === 'lab') {
    const yl = ligneBouche(x, B),
      d = y - yl;
    if (cote > 0 || (!cote && d >= 0) || ax > B.w) return o;
    const c = Math.pow(Math.max(0, 1 - Math.pow(ax / B.w, 2.4)), 0.75),
      v = c * g2(Math.min(0, d) / 0.016) * ss(0.05, 0.1, z);
    o[1] = -0.0064 * v;
    o[2] = -0.0006 * v;
    return o;
  }
  if (n === 'mou') {
    const yl = ligneBouche(x, B),
      d = y - yl,
      v = g2(d / 0.021) * g2(ax / 0.056) * ss(0.05, 0.1, z);
    o[0] = -x * 0.36 * v;
    o[2] = (0.0085 * g2(ax / 0.024) - 0.001) * v;
    return o;
  }
  if (n === 'jou') {
    const w = g2((X - 0.058) / 0.03) * g2((y + 0.043) / 0.0195) * ss(0, 0.05, z);
    o[0] = s * 0.002 * w;
    o[1] = 0.007 * w;
    o[2] = 0.005 * w;
    return o;
  }
  if (n === 'soh') {
    const w =
      g2((X - 0.055) / 0.036) * (y < 0.045 ? g2((y - 0.045) / 0.022) : g2((y - 0.045) / 0.045)) * ss(0, 0.05, z);
    o[1] = 0.0085 * w;
    return o;
  }
  if (n === 'soi') {
    const w =
      g2((X - 0.018) / 0.022) * (y < 0.043 ? g2((y - 0.043) / 0.02) : g2((y - 0.043) / 0.04)) * ss(0.03, 0.08, z);
    o[1] = 0.008 * w;
    o[0] = -s * 0.0006 * w;
    return o;
  }
  if (n === 'sof') {
    const w = g2((X - 0.024) / 0.025) * g2((y - 0.036) / 0.02) * ss(0.03, 0.08, z);
    o[0] = -s * 0.0044 * w;
    o[1] = -0.0058 * w;
    o[2] = 0.0014 * w;
    return o;
  }
  if (n === 'nar') {
    const w = g2((ax - 0.0215) / 0.0105) * g2((y + 0.052) / 0.0115) * ss(0.06, 0.11, z);
    o[0] = Math.sign(x) * 0.0032 * w;
    o[1] = 0.0024 * w;
    return o;
  }
  return o;
}
/* part du relief que la lumière montre, muscle par muscle : une peau simple, sans pli */
export const DOUX = { sou: 0.3, jou: 0.45, tri: 0.4, sof: 0.35, soi: 0.5, soh: 0.6, nar: 0.6 };
/* les muscles d'une pièce : pour chaque point touché, un déplacement et un changement d'orientation. P0 = points avant la forme du visage, Fw = la forme */
export function base(P0, cote, B, Fw) {
  const e = 9e-4,
    q = [0, 0, 0],
    o = [0, 0, 0],
    L = [],
    n = P0.length / 3,
    ids = [],
    vu = new Uint8Array(n);
  for (let i = 0; i < n; i++) if (P0[i * 3 + 2] > -0.05 && P0[i * 3 + 1] > -0.235 && P0[i * 3 + 1] < 0.14) ids.push(i);
  for (const m of MUSCLES) {
    const I = [],
      D = [],
      N = [];
    for (const i of ids) {
      const x = P0[i * 3],
        y = P0[i * 3 + 1],
        z = P0[i * 3 + 2];
      champ(m, x, y, z, cote, B, o);
      if (Math.abs(o[0]) + Math.abs(o[1]) + Math.abs(o[2]) < 1.2e-5) continue;
      const a = Fw(x, y, z),
        b = Fw(x + o[0], y + o[1], z + o[2]);
      vu[i] = 1;
      I.push(i);
      D.push(b[0] - a[0], b[1] - a[1], b[2] - a[2]);
      /* gradient du déplacement, pour tourner la normale */ const ox = o[0],
        oy = o[1],
        oz = o[2];
      champ(m, x + e, y, z, cote, B, q);
      const ax = (q[0] - ox) / e,
        ay = (q[1] - oy) / e,
        az = (q[2] - oz) / e;
      champ(m, x, y + e, z, cote, B, q);
      const bx = (q[0] - ox) / e,
        by = (q[1] - oy) / e,
        bz = (q[2] - oz) / e;
      champ(m, x, y, z + e, cote, B, q);
      const cx = (q[0] - ox) / e,
        cy = (q[1] - oy) / e,
        cz = (q[2] - oz) / e;
      const f = DOUX[m.slice(0, 3)] ?? 1;
      N.push(ax * f, ay * f, az * f, bx * f, by * f, bz * f, cx * f, cy * f, cz * f);
    }
    L.push({ m, I: new Uint32Array(I), D: new Float32Array(D), G: new Float32Array(N) });
  }
  const t = [];
  for (let i = 0; i < n; i++) if (vu[i]) t.push(i);
  return { L, t: new Uint32Array(t) };
}
