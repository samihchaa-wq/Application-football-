/* les cheveux et les poils un par un : la pousse.
   Le coiffeur (en Python) ne donne que des guides, quelques centaines ; les autres brins poussent ici, entre les guides, et se rassemblent en mèches.
   L'ombre que les brins se font entre eux est calculée une fois, dans une grille, dans six directions ; elle suit donc la lumière quand la tête tourne.
   Rien ici ne touche à l'écran : ce fichier tourne aussi à part, pour ne pas bloquer la page. */
import { semeBarbe, semeSourcils, brins as duvet } from './semis.js';
import { ss, deforme, transforme } from './forme.js';
import { base } from './muscles.js';
import { tour, serre } from './bandeau.js';
const PI2 = Math.PI * 2;
export const hasard = (g) => () => {
  g = (g + 0x6d2b79f5) | 0;
  let t = Math.imul(g ^ (g >>> 15), 1 | g);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
export const LB = 4e-6; /* un pas de largeur : 4 millièmes de mm */
/* ---------- la grille des densités */
export class Nuage {
  constructor(lo, hi, c) {
    this.c = c;
    this.o = lo.map((v) => v - 3 * c);
    this.n = [0, 1, 2].map((i) => Math.ceil((hi[i] - lo[i]) / c) + 7);
    const N = (this.N = this.n[0] * this.n[1] * this.n[2]);
    this.s = new Float32Array(N);
    this.d = new Float32Array(N);
  }
  pose(A, x, y, z, a) {
    const { c, o, n } = this,
      X = (x - o[0]) / c,
      Y = (y - o[1]) / c,
      Z = (z - o[2]) / c,
      i = Math.floor(X),
      j = Math.floor(Y),
      k = Math.floor(Z);
    if (i < 0 || j < 0 || k < 0 || i > n[0] - 2 || j > n[1] - 2 || k > n[2] - 2) return;
    const u = X - i,
      v = Y - j,
      w = Z - k,
      sx = 1,
      sy = n[0],
      sz = n[0] * n[1],
      q = i + j * sy + k * sz;
    A[q] += a * (1 - u) * (1 - v) * (1 - w);
    A[q + sx] += a * u * (1 - v) * (1 - w);
    A[q + sy] += a * (1 - u) * v * (1 - w);
    A[q + sx + sy] += a * u * v * (1 - w);
    A[q + sz] += a * (1 - u) * (1 - v) * w;
    A[q + sx + sz] += a * u * (1 - v) * w;
    A[q + sy + sz] += a * (1 - u) * v * w;
    A[q + sx + sy + sz] += a * u * v * w;
  }
  /* k : opacité ; après, V[0..5] = épaisseur traversée en venant de +x -x +y -y +z -z */
  finit(k) {
    const { n, s, d, c, N } = this,
      [X, Y, Z] = n,
      m = k / (c * c),
      t = new Float32Array(N);
    for (let i = 0; i < N; i++) t[i] = s[i] * m + d[i];
    this.V = [0, 1, 2, 3, 4, 5].map(() => new Float32Array(N));
    const pas = [1, X, X * Y];
    for (let a = 0; a < 3; a++) {
      const p = pas[a],
        L = n[a],
        A = n[(a + 1) % 3],
        B = n[(a + 2) % 3],
        pa = pas[(a + 1) % 3],
        pb = pas[(a + 2) % 3],
        P = this.V[a * 2],
        M = this.V[a * 2 + 1];
      for (let i = 0; i < A; i++)
        for (let j = 0; j < B; j++) {
          const q = i * pa + j * pb;
          let e = 0;
          for (let l = L - 1; l >= 0; l--) {
            const w = q + l * p;
            P[w] = e + t[w] * 0.5;
            e += t[w];
          }
          e = 0;
          for (let l = 0; l < L; l++) {
            const w = q + l * p;
            M[w] = e + t[w] * 0.5;
            e += t[w];
          }
        }
    }
    /* densité adoucie, pour l'orientation de la masse */ let f = s.slice(),
      g = new Float32Array(N);
    for (let r = 0; r < 2; r++)
      for (let a = 0; a < 3; a++) {
        const p = pas[a];
        for (let i = p; i < N - p; i++) g[i] = 0.25 * f[i - p] + 0.5 * f[i] + 0.25 * f[i + p];
        [f, g] = [g, f];
      }
    this.f = f;
  }
  lit(A, x, y, z) {
    const { c, o, n } = this,
      X = Math.max(0, Math.min(n[0] - 1.001, (x - o[0]) / c)),
      Y = Math.max(0, Math.min(n[1] - 1.001, (y - o[1]) / c)),
      Z = Math.max(0, Math.min(n[2] - 1.001, (z - o[2]) / c)),
      i = X | 0,
      j = Y | 0,
      k = Z | 0,
      u = X - i,
      v = Y - j,
      w = Z - k,
      sy = n[0],
      sz = n[0] * n[1],
      q = i + j * sy + k * sz;
    return (
      ((A[q] * (1 - u) + A[q + 1] * u) * (1 - v) + (A[q + sy] * (1 - u) + A[q + sy + 1] * u) * v) * (1 - w) +
      ((A[q + sz] * (1 - u) + A[q + sz + 1] * u) * (1 - v) + (A[q + sz + sy] * (1 - u) + A[q + sz + sy + 1] * u) * v) *
        w
    );
  }
  vis(x, y, z, O) {
    for (let a = 0; a < 6; a++) O[a] = Math.exp(-this.lit(this.V[a], x, y, z));
    return O;
  }
  sens(x, y, z, O) {
    const e = this.c * 1.2,
      f = this.f;
    O[0] = this.lit(f, x - e, y, z) - this.lit(f, x + e, y, z);
    O[1] = this.lit(f, x, y - e, z) - this.lit(f, x, y + e, z);
    O[2] = this.lit(f, x, y, z - e) - this.lit(f, x, y, z + e);
    return O;
  }
}
/* ---------- les racines communes */
export function racines(t) {
  if (t.R) return t;
  const { n, lo, hi } = t,
    R = t.rac,
    q = (t.R = new Float32Array(n * 3));
  for (let i = 0; i < n * 3; i++) q[i] = lo[i % 3] + (R[i] / 65535) * (hi[i % 3] - lo[i % 3]);
  t.N = t.nor;
  t.S = t.sens;
  t.B = t.bord;
  return t;
}
/* ---------- déplier des guides : n trajets de nt points */
export function deplie(c) {
  if (c.P) return c;
  const { n, nt, lo, hi, ec } = c,
    R = c.rac,
    d = c.d,
    P = new Float32Array(n * nt * 3);
  for (let i = 0; i < n; i++) {
    let a = i * nt * 3,
      b = i * (nt - 1) * 3;
    for (let k = 0; k < 3; k++) P[a + k] = lo[k] + (R[i * 3 + k] / 65535) * (hi[k] - lo[k]);
    for (let j = 1; j < nt; j++, a += 3, b += 3) for (let k = 0; k < 3; k++) P[a + 3 + k] = P[a + k] + d[b + k] * ec;
  }
  c.P = P;
  c.den = c.den && c.den;
  /* casier des racines, pour trouver vite les guides voisins ; pas = écart moyen entre guides */
  const C = (c.cel = 0.011),
    G = (c.cas = new Map());
  for (let i = 0; i < n; i++) {
    const a = i * nt * 3,
      k = (Math.floor(P[a] / C) + 50) * 40000 + (Math.floor(P[a + 1] / C) + 50) * 200 + Math.floor(P[a + 2] / C) + 50;
    let l = G.get(k);
    if (!l) G.set(k, (l = []));
    l.push(i);
  }
  const D = (c.dir = new Float32Array(n * 3));
  for (let i = 0; i < n; i++) {
    const a = i * nt * 3,
      b = a + Math.max(1, Math.round((nt - 1) * 0.6)) * 3,
      x = P[b] - P[a],
      y = P[b + 1] - P[a + 1],
      z = P[b + 2] - P[a + 2],
      l = Math.hypot(x, y, z) || 1;
    D[i * 3] = x / l;
    D[i * 3 + 1] = y / l;
    D[i * 3 + 2] = z / l;
  }
  return c;
}
/* les trois guides les plus proches d'un point */
const V3 = [-1, -1, -1],
  E3 = [9, 9, 9];
function voisins(c, x, y, z) {
  const { cas, cel: C, P, nt } = c;
  V3[0] = V3[1] = V3[2] = -1;
  E3[0] = E3[1] = E3[2] = 9;
  const i = Math.floor(x / C) + 50,
    j = Math.floor(y / C) + 50,
    k = Math.floor(z / C) + 50;
  for (let a = -1; a <= 1; a++)
    for (let b = -1; b <= 1; b++)
      for (let e = -1; e <= 1; e++) {
        const l = cas.get((i + a) * 40000 + (j + b) * 200 + k + e);
        if (!l) continue;
        for (const g of l) {
          const q = g * nt * 3,
            dx = P[q] - x,
            dy = P[q + 1] - y,
            dz = P[q + 2] - z,
            d = dx * dx + dy * dy + dz * dz;
          if (d < E3[0]) {
            E3[2] = E3[1];
            V3[2] = V3[1];
            E3[1] = E3[0];
            V3[1] = V3[0];
            E3[0] = d;
            V3[0] = g;
          } else if (d < E3[1]) {
            E3[2] = E3[1];
            V3[2] = V3[1];
            E3[1] = d;
            V3[1] = g;
          } else if (d < E3[2]) {
            E3[2] = d;
            V3[2] = g;
          }
        }
      }
  return V3[0];
}
/* ---------- faire pousser les brins d'une couche entre ses guides
   o : n (combien), w [min,max] mm, a [force, départ] mèche, b [combien par petite mèche, force, départ], fou (mm au bout), fris [mm, tours], ep [part, mm], dl (longueurs inégales), loin (mm : au-delà, pas de guide, pas de brin), boucle [rayon mm, tours, serrage], s graine */
export function pousse(o, g, t) {
  deplie(g);
  racines(t);
  const frac = o.frac || 1;
  const { nt, P: G, dir: D, den } = g,
    { R, N, B } = t,
    h = hasard((o.s || 1) * 7919),
    n = Math.max(4, Math.round(o.n * frac)),
    nr = t.n,
    Q = new Float32Array(n * nt * 3),
    W = new Uint8Array(n),
    H = new Uint8Array(n),
    qui = new Int32Array(n),
    rac = new Float32Array(n * 3),
    nor = new Float32Array(n * 3),
    loin = ((o.loin ?? 9) * 1e-3) ** 2,
    mg = o.marge ?? -9,
    seul = new Uint8Array(n);
  let m = 0;
  const ga = () => {
      let a = 0;
      for (let i = 0; i < 4; i++) a += h();
      return (a - 2) * 1.7;
    },
    A = o.a || [0.7, 0.1],
    Bb = o.b || [5, 0.4, 0.25],
    nb = Math.max(1, Math.round(n / Bb[0])),
    fou = (o.fou ?? 0.8) * 1e-3,
    fr = o.fris || [0.12, 2],
    ep = o.ep || [0.04, 3],
    dl = o.dl ?? 0.1,
    w0 = o.w || [0.4, 0.55],
    tonG = new Uint8Array(g.n).map(() => h() * 256),
    bc = o.boucle,
    phG = new Float32Array(g.n).map(() => h() * PI2),
    seG = new Float32Array(g.n).map(() => (h() < 0.5 ? -1 : 1)),
    faG = new Float32Array(g.n).map(() => 0.55 + 0.75 * h()),
    loG = new Float32Array(g.n).map(() => 1 - 0.16 * h() * h()),
    chef = new Map(),
    dens = o.dens ?? 1,
    bd = o.bd,
    bl = o.bl;
  for (let p = 0; p < (o.passes || 6) && m < n; p++)
    for (let i = 0; i < nr && m < n; i++) {
      const s = (B[i] - (t.dz || 8)) / 8;
      if (s < mg) continue;
      if (bd && h() > ss(bd[0], bd[1], s)) continue;
      const a = i * 3;
      let x = R[a],
        y = R[a + 1],
        z = R[a + 2];
      if (p) {
        x += (h() - 0.5) * 0.0026;
        y += (h() - 0.5) * 0.0026;
        z += (h() - 0.5) * 0.0026;
      }
      const k0 = voisins(g, x, y, z);
      if (k0 < 0 || E3[0] > loin) continue;
      const hz = h();
      if (den && hz > (den[k0] / 255) * dens) continue;
      const k1 = V3[1],
        k2 = V3[2],
        e = 2e-6;
      let a0 = 1 / (E3[0] + e),
        a1 = k1 < 0 ? 0 : 1 / (E3[1] + e),
        a2 = k2 < 0 ? 0 : 1 / (E3[2] + e);
      const sim = (k) =>
        ss(0.35, 0.8, D[k0 * 3] * D[k * 3] + D[k0 * 3 + 1] * D[k * 3 + 1] + D[k0 * 3 + 2] * D[k * 3 + 2]);
      if (a1) a1 *= sim(k1);
      if (a2) a2 *= sim(k2);
      const S = a0 + a1 + a2;
      a0 /= S;
      a1 /= S;
      a2 /= S;
      qui[m] = k0;
      rac[m * 3] = x;
      rac[m * 3 + 1] = y;
      rac[m * 3 + 2] = z;
      nor[m * 3] = N[a] / 127;
      nor[m * 3 + 1] = N[a + 1] / 127;
      nor[m * 3 + 2] = N[a + 2] / 127;
      /* la petite mèche : le chef le plus proche dans la même grande mèche */ let ch = -1;
      if (m >= nb) {
        const l = chef.get(k0);
        if (l) {
          let b = 1;
          for (const c of l) {
            const d = (rac[c * 3] - x) ** 2 + (rac[c * 3 + 1] - y) ** 2 + (rac[c * 3 + 2] - z) ** 2;
            if (d < b) {
              b = d;
              ch = c;
            }
          }
        }
      } else {
        let l = chef.get(k0);
        if (!l) chef.set(k0, (l = []));
        l.push(m);
      }
      const sl = h() < ep[0];
      seul[m] = sl ? 1 : 0;
      const L = Math.max(
          0.2,
          Math.min(1, (1 - Math.abs(ga()) * dl) * loG[k0] * (bl ? bl[2] + (1 - bl[2]) * ss(bl[0], bl[1], s) : 1)),
        ),
        f = fou * (sl ? 2.6 : 1),
        rx = ga() * f,
        ry = ga() * f,
        rz = ga() * f,
        q1 = h() * PI2,
        q2 = h() * PI2,
        q3 = h() * PI2,
        am = fr[0] * 1e-3 * (0.4 + 1.2 * h()),
        om = fr[1] * PI2 * (0.7 + 0.6 * h()),
        li = sl ? ep[1] * 1e-3 * h() : 0,
        nx = nor[m * 3],
        ny = nor[m * 3 + 1],
        nz = nor[m * 3 + 2],
        fa = sl ? 0.25 : 1,
        g0 = k0 * nt * 3,
        g1 = k1 * nt * 3,
        g2 = k2 * nt * 3,
        O = m * nt * 3;
      const t0 = q1,
        rb = bc ? bc[0] * 1e-3 * (0.75 + 0.5 * h()) : 0;
      for (let j = 0; j < nt; j++) {
        const X = j / (nt - 1),
          u = X * L * (nt - 1),
          i0 = Math.min(nt - 2, Math.floor(u)),
          v = u - i0,
          b = j * 3 + O,
          c0 = g0 + i0 * 3;
        let px = x,
          py = y,
          pz = z;
        const ad = (gk, w) => {
          if (!w) return;
          const c = gk + i0 * 3;
          px += w * (G[c] + (G[c + 3] - G[c]) * v - G[gk]);
          py += w * (G[c + 1] + (G[c + 4] - G[c + 1]) * v - G[gk + 1]);
          pz += w * (G[c + 2] + (G[c + 5] - G[c + 2]) * v - G[gk + 2]);
        };
        ad(g0, a0);
        ad(g1, a1);
        ad(g2, a2);
        /* vers le cœur de la grande mèche */ const kA =
            Math.min(0.96, A[0] * faG[k0]) * ss(A[1], 1, X) * (sl ? 0.25 : 1),
          cx = G[c0] + (G[c0 + 3] - G[c0]) * v,
          cy = G[c0 + 1] + (G[c0 + 4] - G[c0 + 1]) * v,
          cz = G[c0 + 2] + (G[c0 + 5] - G[c0 + 2]) * v;
        px += (cx - px) * kA;
        py += (cy - py) * kA;
        pz += (cz - pz) * kA;
        if (ch >= 0) {
          const kB = Bb[1] * ss(Bb[2], 1, X) * fa,
            c = (ch * nt + j) * 3;
          px += (Q[c] - px) * kB;
          py += (Q[c + 1] - py) * kB;
          pz += (Q[c + 2] - pz) * kB;
        }
        const x3 = X * X * (1.6 - 0.6 * X);
        px += rx * x3 + nx * li * x3;
        py += ry * x3 + ny * li * x3;
        pz += rz * x3 + nz * li * x3;
        const af = am * ss(0, 0.25, X);
        px += af * Math.sin(om * X + q1);
        py += af * Math.sin(om * X * 1.13 + q2);
        pz += af * Math.sin(om * X * 0.91 + q3);
        Q[b] = px;
        Q[b + 1] = py;
        Q[b + 2] = pz;
      }
      if (bc) {
        /* chaque grande mèche s'enroule sur elle-même */ const T_ = bc[1],
          se = seG[k0],
          p0 = phG[k0] + (h() - 0.5) * (bc[2] ?? 0.8);
        let ax = 0,
          ay = 0,
          az = 0,
          bx,
          by,
          bz;
        for (let j = 0; j < nt; j++) {
          const X = j / (nt - 1),
            b = O + j * 3,
            a_ = Math.max(0, j - 1) * 3 + O,
            d_ = Math.min(nt - 1, j + 1) * 3 + O;
          let tx = G[g0 + Math.min(nt - 1, j + 1) * 3] - G[g0 + Math.max(0, j - 1) * 3],
            ty = G[g0 + Math.min(nt - 1, j + 1) * 3 + 1] - G[g0 + Math.max(0, j - 1) * 3 + 1],
            tz = G[g0 + Math.min(nt - 1, j + 1) * 3 + 2] - G[g0 + Math.max(0, j - 1) * 3 + 2],
            l = Math.hypot(tx, ty, tz) || 1;
          tx /= l;
          ty /= l;
          tz /= l;
          if (!j) {
            ax = ny * tz - nz * ty;
            ay = nz * tx - nx * tz;
            az = nx * ty - ny * tx;
          }
          const d = ax * tx + ay * ty + az * tz;
          ax -= d * tx;
          ay -= d * ty;
          az -= d * tz;
          l = Math.hypot(ax, ay, az) || 1;
          ax /= l;
          ay /= l;
          az /= l;
          bx = ty * az - tz * ay;
          by = tz * ax - tx * az;
          bz = tx * ay - ty * ax;
          const an = p0 + se * X * L * T_ * PI2,
            r = rb * ss(0, 0.22, X) * (1 - 0.35 * X),
            c = Math.cos(an) * r,
            s = Math.sin(an) * r;
          Q[b] += ax * c + bx * s;
          Q[b + 1] += ay * c + by * s;
          Q[b + 2] += az * c + bz * s;
        }
      }
      W[m] = Math.max(1, Math.min(255, ((w0[0] + (w0[1] - w0[0]) * h()) * (sl ? 0.6 : 1) * 1e-3) / LB));
      H[m] = Math.max(0, Math.min(255, tonG[k0] * 0.55 + h() * 255 * 0.45));
      m++;
    }
  return {
    frac,
    n: m,
    nt,
    P: Q.subarray(0, m * nt * 3),
    W,
    H,
    pointe: o.pointe,
    bout: o.bout,
    rac: rac.slice(0, m * 3),
    nor: nor.slice(0, m * 3),
  };
}
/* des cheveux le long d'un cordon : boucle, vanille, tresse, lock, queue. g = les cordons ; o : par (cheveux par cordon), r (rayon en mm, du départ au bout), grp (torons), tours, nt, part (longueur d'un cheveu sur celle du cordon), fris [mm, tours], ep [part, mm] */
export function gaine(o, g) {
  deplie(g);
  const { n: nc, nt: ng, P: G } = g,
    h = hasard((o.s || 1) * 7919),
    n = Math.max(nc, Math.round(nc * o.par * (o.frac || 1))),
    nt = o.nt || ng,
    Q = new Float32Array(n * nt * 3),
    W = new Uint8Array(n),
    H = new Uint8Array(n),
    qui = new Int32Array(n),
    /* rond : le cordon s'éclaire comme un cordon, pas comme une nappe */ Nr = o.rond
      ? new Float32Array(n * nt * 3)
      : null,
    rr = o.r || [2],
    w0 = o.w || [0.4, 0.55],
    fr = o.fris || [0.12, 1.5],
    ep = o.ep || [0.04, 2],
    grp = o.grp || 1,
    to = o.tours || 0,
    part = o.part || 1,
    plat = o.plat ?? 1,
    /* bosse : [force, combien] renflements le long du cordon */ bs = o.bosse || [0, 0],
    ga = () => {
      let a = 0;
      for (let i = 0; i < 4; i++) a += h();
      return (a - 2) * 1.7;
    };
  /* un repère qui glisse le long de chaque cordon sans tourner */
  const A = new Float32Array(nc * ng * 3),
    B = new Float32Array(nc * ng * 3);
  for (let c = 0; c < nc; c++) {
    let ax = 0,
      ay = 0,
      az = 0;
    for (let j = 0; j < ng; j++) {
      const e = (c * ng + j) * 3,
        a = j ? e - 3 : e,
        b = j < ng - 1 ? e + 3 : e;
      let x = G[b] - G[a],
        y = G[b + 1] - G[a + 1],
        z = G[b + 2] - G[a + 2],
        l = Math.hypot(x, y, z) || 1;
      x /= l;
      y /= l;
      z /= l;
      if (!j) {
        ax = G[e];
        ay = G[e + 1] - 0.045;
        az = G[e + 2] + 0.022;
        if (Math.abs(ax * x + ay * y + az * z) > 0.92 * Math.hypot(ax, ay, az)) {
          ax = 0.3;
          ay = 1;
          az = 0.2;
        }
      }
      let d = ax * x + ay * y + az * z;
      ax -= d * x;
      ay -= d * y;
      az -= d * z;
      l = Math.hypot(ax, ay, az) || 1;
      ax /= l;
      ay /= l;
      az /= l;
      A[e] = ax;
      A[e + 1] = ay;
      A[e + 2] = az;
      B[e] = y * az - z * ay;
      B[e + 1] = z * ax - x * az;
      B[e + 2] = x * ay - y * ax;
    }
  }
  const ph = new Float32Array(nc).map(() => h() * PI2),
    se = new Float32Array(nc).map(() => o.sens || (h() < 0.5 ? -1 : 1)),
    tonG = new Uint8Array(nc * grp).map(() => h() * 256),
    et = o.et ?? 0.12,
    gr = new Float32Array(nc).map(() => 1 + et * ga());
  for (let i = 0; i < n; i++) {
    const c = i % nc,
      k = ((i / nc) | 0) % grp,
      sl = h() < ep[0],
      l =
        part < 1 ? Math.min(1, part * (0.7 + 0.6 * h())) : 1 - Math.max(0, ga() * (o.dl ?? 0.1) + (o.dl ?? 0.1) * 0.3),
      t0 = part < 1 ? Math.max(-0.04, h() * (1.06 - l) - 0.02) : 0,
      a0 = (k / grp) * PI2 + ph[c],
      th = h() * PI2,
      ro = Math.sqrt(0.12 + 0.88 * h()),
      rs = grp > 1 ? 0.56 : 1,
      rg = grp > 1 ? 0.5 : 0,
      q1 = h() * PI2,
      q2 = h() * PI2,
      q3 = h() * PI2,
      am = fr[0] * 1e-3 * (0.4 + 1.2 * h()),
      om = fr[1] * PI2 * (0.7 + 0.6 * h()),
      li = sl ? ep[1] * 1e-3 * (0.4 + h()) : 0,
      tw = (o.vrille || 0) * PI2;
    qui[i] = c;
    for (let j = 0; j < nt; j++) {
      const X = j / (nt - 1),
        t = Math.max(0, Math.min(1, t0 + X * l)),
        u = t * (ng - 1),
        i1 = Math.min(ng - 2, Math.floor(u)),
        v = u - i1,
        e = (c * ng + i1) * 3,
        em = i1 > 0 ? e - 3 : e,
        ep_ = i1 < ng - 2 ? e + 6 : e + 3,
        v2 = v * v,
        v3 = v2 * v,
        b = (i * nt + j) * 3;
      const f = t * (rr.length - 1),
        f0 = Math.min(rr.length - 2, Math.floor(f)),
        R =
          (rr.length > 1
            ? rr[Math.max(0, f0)] + (rr[Math.max(0, f0) + 1] - rr[Math.max(0, f0)]) * (f - Math.max(0, f0))
            : rr[0]) *
          1e-3 *
          gr[c] *
          (1 + bs[0] * Math.sin(t * bs[1] * PI2 + ph[c] * 3)),
        an = a0 + se[c] * to * PI2 * t,
        at = th + se[c] * (to * PI2 * t + tw * t),
        C = rg * R * Math.cos(an) + rs * R * ro * Math.cos(at) * plat,
        S = rg * R * Math.sin(an) + rs * R * ro * Math.sin(at),
        x3 = X * X,
        af = am * ss(0, 0.2, X),
        oc = li * x3 * Math.cos(at),
        os = li * x3 * Math.sin(at);
      for (let d = 0; d < 3; d++) {
        const p =
            0.5 *
            (2 * G[e + d] +
              (G[e + 3 + d] - G[em + d]) * v +
              (2 * G[em + d] - 5 * G[e + d] + 4 * G[e + 3 + d] - G[ep_ + d]) * v2 +
              (3 * G[e + d] - G[em + d] - 3 * G[e + 3 + d] + G[ep_ + d]) * v3),
          a = A[e + d] + (A[e + 3 + d] - A[e + d]) * v,
          bb = B[e + d] + (B[e + 3 + d] - B[e + d]) * v;
        Q[b + d] = p + a * (C + oc) + bb * (S + os);
        if (Nr) {
          const gc = grp > 1 ? 0.62 : 0;
          Nr[b + d] = a * (gc * Math.cos(an) + Math.cos(at) * ro) + bb * (gc * Math.sin(an) + Math.sin(at) * ro);
        }
      }
      Q[b] += af * Math.sin(om * X + q1);
      Q[b + 1] += af * Math.sin(om * X * 1.13 + q2);
      Q[b + 2] += af * Math.sin(om * X * 0.91 + q3);
    }
    W[i] = Math.max(1, Math.min(255, ((w0[0] + (w0[1] - w0[0]) * h()) * (sl ? 0.6 : 1) * 1e-3) / LB));
    H[i] = Math.max(0, Math.min(255, tonG[c * grp + k] * 0.55 + h() * 255 * 0.45));
  }
  return { frac: n / Math.round(nc * o.par), n, nt, P: Q, W, H, pointe: o.pointe, bout: o.bout, Nr, rond: o.rond };
}
/* les cheveux ras des côtés, tirés des racines communes : profil = [[hauteur, mm]…], du bas vers le haut */
export function ras(t, o) {
  racines(t);
  const { R, N, S, B, n } = t,
    h = hasard(o.graine || 7),
    pr = o.profil,
    al = o.arriere ?? 0.3,
    L = [],
    W = [],
    H = [],
    nt = 3,
    lev = o.lever || [0.62, 0.34],
    frac = o.frac || 1,
    nr = Math.round(n * frac);
  for (let p = 0; p < (o.passes || 1); p++)
    for (let i = 0; i < nr; i++) {
      const a = i * 3,
        j_ = p ? 0.0024 : 0,
        x = R[a] + (h() - 0.5) * j_,
        y = R[a + 1] + (h() - 0.5) * j_,
        z = R[a + 2] + (h() - 0.5) * j_,
        r = h(),
        r2 = h(),
        r3 = h(),
        r4 = h(),
        hh = y + al * Math.max(0, -z - 0.03) + (r - 0.5) * 0.006;
      let l = pr[0][1];
      if (hh > pr[pr.length - 1][0]) l = pr[pr.length - 1][1];
      else
        for (let k = 1; k < pr.length; k++)
          if (hh <= pr[k][0]) {
            if (hh < pr[k - 1][0]) break;
            const u = (hh - pr[k - 1][0]) / (pr[k][0] - pr[k - 1][0]);
            l = pr[k - 1][1] + (pr[k][1] - pr[k - 1][1]) * u;
            break;
          }
      const s = (B[i] - 8) / 8;
      l *= 0.75 + 0.5 * r2;
      l *= 0.45 + 0.55 * ss(-0.4, 5, s);
      if (s < -0.1 && r3 > 0.35) continue;
      if (l < (o.min ?? 0.45) || hh > (o.haut ?? 9)) continue;
      l *= 0.001;
      const g = (r3 - 0.5) * (o.fou ?? 0.7),
        c = Math.cos(g),
        q = Math.sin(g),
        nx = N[a] / 127,
        ny = N[a + 1] / 127,
        nz = N[a + 2] / 127,
        sx = S[a] / 127,
        sy = S[a + 1] / 127,
        sz = S[a + 2] / 127,
        bx = ny * sz - nz * sy,
        by = nz * sx - nx * sz,
        bz = nx * sy - ny * sx,
        dx = sx * c + bx * q,
        dy = sy * c + by * q,
        dz = sz * c + bz * q;
      let X = x - nx * 0.0003,
        Y = y - ny * 0.0003,
        Z = z - nz * 0.0003;
      L.push(X, Y, Z);
      for (let j = 0; j < 2; j++) {
        const e = lev[j] + (r4 - 0.5) * 0.25,
          ce = Math.cos(e) * l * 0.5,
          se = Math.sin(e) * l * 0.5;
        X += dx * ce + nx * se;
        Y += dy * ce + ny * se;
        Z += dz * ce + nz * se;
        L.push(X, Y, Z);
      }
      const w = o.w || [0.2, 0.3];
      W.push(((w[0] + (w[1] - w[0]) * r4) * (0.35 + 0.65 * ss(0.0006, 0.0032, l)) * 1e-3) / LB);
      H.push(r * 255);
    }
  return { n: W.length, nt, P: new Float32Array(L), W: new Uint8Array(W), H: new Uint8Array(H), ras: 1, frac };
}
const C0 = [0, 0.045, -0.022];
/* ---------- tisser : donne une forme à dessiner par couche. f = forme du visage ; solide = points de peau qui arrêtent la lumière */
export function tisse(L, f, o = {}) {
  const lo = [9, 9, 9],
    hi = [-9, -9, -9],
    D = L.map((c) => {
      const P = c.P,
        Q = f ? new Float32Array(P.length) : P;
      for (let i = 0; i < P.length; i += 3) {
        if (f) {
          const q = f(P[i], P[i + 1], P[i + 2]);
          Q[i] = q[0];
          Q[i + 1] = q[1];
          Q[i + 2] = q[2];
        }
        for (let k = 0; k < 3; k++) {
          const v = Q[i + k];
          if (v < lo[k]) lo[k] = v;
          if (v > hi[k]) hi[k] = v;
        }
      }
      return Q;
    });
  const N = new Nuage(lo, hi, o.maille || 0.0042);
  L.forEach((c, k) => {
    const Q = D[k],
      nt = c.nt;
    for (let i = 0; i < c.n; i++) {
      const w = (c.W[i] * LB * 0.8) / (c.frac || 1);
      for (let j = 0; j < nt - 1; j++) {
        const a = (i * nt + j) * 3,
          x = Q[a + 3] - Q[a],
          y = Q[a + 4] - Q[a + 1],
          z = Q[a + 5] - Q[a + 2],
          l = Math.hypot(x, y, z);
        N.pose(N.s, Q[a] + x * 0.5, Q[a + 1] + y * 0.5, Q[a + 2] + z * 0.5, l * w);
      }
    }
  });
  if (o.solide) {
    const S = o.solide;
    for (let i = 0; i < S.length; i += 3) N.pose(N.d, S[i], S[i + 1], S[i + 2], 1.2);
  }
  N.finit(o.opacite ?? 1);
  const V = [0, 0, 0, 0, 0, 0],
    G = [0, 0, 0],
    q8 = (v) => Math.max(-127, Math.min(127, Math.round(v * 127)));
  const formes = L.map((c, k) => {
    /* pointe : la largeur du bout, comparée au reste */ let tm = 1;
    if (c.pointe && !c.ras) {
      const y = Math.max(0, Math.min(1, (1 - c.pointe) / 0.85));
      tm = 0.45 + 0.55 * (0.5 - Math.sin(Math.asin(1 - 2 * y) / 3));
    }
    const Q = D[k],
      { n, nt } = c,
      m = n * nt,
      p = new Float32Array(m * 6),
      no = new Int8Array(m * 8),
      tg = new Int8Array(m * 8),
      vi = new Uint8Array(m * 8),
      vj = new Uint8Array(m * 8),
      la = new Uint8Array(m * 2),
      I = new Uint32Array(n * (nt - 1) * 6);
    for (let i = 0; i < n; i++)
      for (let j = 0; j < nt; j++) {
        const e = i * nt + j,
          a = e * 3,
          b = j ? a - 3 : a,
          d = j < nt - 1 ? a + 3 : a,
          x = Q[a],
          y = Q[a + 1],
          z = Q[a + 2];
        let tx = Q[d] - Q[b],
          ty = Q[d + 1] - Q[b + 1],
          tz = Q[d + 2] - Q[b + 2],
          l = Math.hypot(tx, ty, tz) || 1;
        tx /= l;
        ty /= l;
        tz /= l;
        N.vis(x, y, z, V);
        N.sens(x, y, z, G);
        let ox = x - C0[0],
          oy = y - C0[1],
          oz = z - C0[2];
        l = Math.hypot(ox, oy, oz) || 1;
        ox /= l;
        oy /= l;
        oz /= l;
        /* la tête arrête la lumière qui vient de l'autre côté */ V[0] *= ss(-0.8, 0.1, ox);
        V[1] *= ss(-0.8, 0.1, -ox);
        V[2] *= ss(-0.8, 0.1, oy);
        V[3] *= ss(-0.8, 0.1, -oy);
        V[4] *= ss(-0.8, 0.1, oz);
        V[5] *= ss(-0.8, 0.1, -oz);
        const g = Math.hypot(G[0], G[1], G[2]),
          w = g / (g + (o.g0 || 6e-6));
        let nx = ox * (1 - w) + (G[0] / (g || 1)) * w,
          ny = oy * (1 - w) + (G[1] / (g || 1)) * w,
          nz = oz * (1 - w) + (G[2] / (g || 1)) * w;
        l = Math.hypot(nx, ny, nz) || 1;
        if (c.Nr) {
          const R = c.Nr,
            k = c.rond / l,
            q = 1 - c.rond * 0.5;
          nx = (nx / l) * q + R[a] * c.rond;
          ny = (ny / l) * q + R[a + 1] * c.rond;
          nz = (nz / l) * q + R[a + 2] * c.rond;
          l = Math.hypot(nx, ny, nz) || 1;
        }
        const x_ = j / (nt - 1),
          bo = c.bout,
          t = Math.round(
            (bo ? (x_ < 1 - bo ? (x_ * 0.45) / (1 - bo) : 0.45 + ((tm - 0.45) * (x_ - 1 + bo)) / bo) : x_ * tm) * 255,
          );
        for (let s = 0; s < 2; s++) {
          const v = e * 2 + s,
            v3 = v * 3,
            v4 = v * 4;
          p[v3] = x;
          p[v3 + 1] = y;
          p[v3 + 2] = z;
          no[v4] = q8(nx / l);
          no[v4 + 1] = q8(ny / l);
          no[v4 + 2] = q8(nz / l);
          tg[v4] = q8(tx);
          tg[v4 + 1] = q8(ty);
          tg[v4 + 2] = q8(tz);
          tg[v4 + 3] = s ? 127 : -127;
          for (let r = 0; r < 4; r++) vi[v4 + r] = V[r] * 255;
          vj[v4] = V[4] * 255;
          vj[v4 + 1] = V[5] * 255;
          vj[v4 + 2] = t;
          vj[v4 + 3] = c.H[i];
          la[v] = c.W[i];
        }
        if (j < nt - 1) {
          const u = e * 2,
            h = (i * (nt - 1) + j) * 6;
          I[h] = u;
          I[h + 1] = u + 1;
          I[h + 2] = u + 2;
          I[h + 3] = u + 1;
          I[h + 4] = u + 3;
          I[h + 5] = u + 2;
        }
      }
    let lm = 0;
    for (let i = 0; i < n; i++) lm += c.W[i];
    return {
      p,
      no,
      tg,
      vi,
      vj,
      la,
      I,
      n,
      nt,
      ras: +!!c.ras,
      l: (lm / Math.max(1, n) / 255) * 510e-6 * 0.92,
      f: c.frac || 1,
    };
  });
  return { formes, nuage: N };
}
/* la longueur des côtés quand on choisit un dégradé : [[hauteur, mm]…] */
export const COTES = {
  bas: [
    [-0.09, 0.2],
    [-0.065, 0.4],
    [-0.045, 0.8],
    [-0.015, 1.7],
    [0.02, 3.3],
    [0.05, 5.4],
    [0.08, 8.5],
    [0.12, 11],
  ],
  haut: [
    [-0.09, 0],
    [-0.005, 0.25],
    [0.015, 0.5],
    [0.045, 1.3],
    [0.068, 3.4],
    [0.09, 7.5],
    [0.12, 11],
  ],
  blanc: [
    [-0.09, 0],
    [0.036, 0],
    [0.05, 0.55],
    [0.068, 2.4],
    [0.09, 7],
    [0.12, 11],
  ],
};
/* dégradé haut ou à blanc : les cheveux longs plantés trop bas sont coupés ; h = la hauteur où ils commencent */
const SEUIL = { haut: 0.06, blanc: 0.067 };
function seuil(c, h0) {
  const h = hasard(77),
    I = [],
    { n, nt, P } = c;
  for (let i = 0; i < n; i++) {
    const a = i * nt * 3;
    if (P[a + 1] + 0.3 * Math.max(0, -P[a + 2] - 0.03) > h0 + (h() - 0.5) * 0.012) I.push(i);
  }
  const m = I.length,
    Q = new Float32Array(m * nt * 3),
    W = new Uint8Array(m),
    H = new Uint8Array(m);
  I.forEach((i, k) => {
    Q.set(P.subarray(i * nt * 3, (i + 1) * nt * 3), k * nt * 3);
    W[k] = c.W[i];
    H[k] = c.H[i];
  });
  return { ...c, n: m, P: Q, W, H };
}
/* tout ce qu'une coiffure demande : ses couches, puis le ras des côtés */
export function coiffe(K, t, cotes = '', frac = 1) {
  const C_ = K.C || (K.C = {}),
    c = C_[frac] || (C_[frac] = {}),
    v =
      c.v || (c.v = (K.c || []).map((o) => (o.par ? gaine : pousse)(frac < 1 ? { ...o, frac } : o, K.g[o.g || 0], t)));
  if (!K.ras) return v;
  const q = COTES[cotes] ? cotes : '',
    w = SEUIL[q] ? c['v' + q] || (c['v' + q] = v.map((x) => seuil(x, SEUIL[q]))) : v;
  return [...w, c['r' + q] || (c['r' + q] = ras(t, { ...K.ras, frac, ...(q ? { profil: COTES[q] } : {}) }))];
}
/* une barbe : les racines communes, et la distance au contour de cette barbe-là */
export function barbe(K, t, frac = 1) {
  const C = K.C || (K.C = {});
  if (C[frac]) return C[frac];
  const z = { ...racines(t), B: K.zone, dz: 16 };
  return (C[frac] = K.c.map((o) => pousse(frac < 1 ? { ...o, frac } : o, K.g[o.g || 0], z)));
}
/* l'ombre des cheveux sur la peau, point par point : [creux, distance aux cheveux, ombre portée] sur 255. G = la grille des cheveux, P et N = la tête au repos, D = la forme du visage */
export function ombreTete(G, P, N, D, k = 1) {
  const {
      n: [X, Y, Z],
      c,
      s,
      N: nb,
    } = G,
    E = new Float32Array(nb).fill(1),
    m = k / (c * c);
  for (let i = 0; i < nb; i++) if (s[i] * m > 0.3) E[i] = 0;
  /* la distance à la masse la plus proche, de case en case, dans un sens puis dans l'autre */ const V = [];
  for (let a = -1; a <= 1; a++)
    for (let b = -1; b <= 1; b++)
      for (let e = -1; e <= 1; e++) {
        const q = a + b * X + e * X * Y;
        if (q < 0) V.push([a, b, e, q, Math.hypot(a, b, e) * c]);
      }
  for (let z = 1; z < Z - 1; z++)
    for (let y = 1; y < Y - 1; y++)
      for (let x = 1, i = 1 + y * X + z * X * Y; x < X - 1; x++, i++) {
        let d = E[i];
        if (d)
          for (const v of V) {
            const w = E[i + v[3]] + v[4];
            if (w < d) d = w;
          }
        E[i] = d;
      }
  for (let z = Z - 2; z > 0; z--)
    for (let y = Y - 2; y > 0; y--)
      for (let x = X - 2, i = x + y * X + z * X * Y; x > 0; x--, i--) {
        let d = E[i];
        if (d)
          for (const v of V) {
            const w = E[i - v[3]] + v[4];
            if (w < d) d = w;
          }
        E[i] = d;
      }
  const R = new Uint8Array(P.length),
    q = [0, 0, 0, 0, 0, 0],
    L = [0.133, 0.277, 0.623],
    [o0, o1, o2] = G.o;
  R.fill(255);
  for (let i = 0; i < P.length; i += 3) {
    const p = D(P[i], P[i + 1], P[i + 2]),
      a = N[i],
      b = N[i + 1],
      e = N[i + 2],
      x = p[0] + a * 0.003,
      y = p[1] + b * 0.003,
      z = p[2] + e * 0.003;
    /* hors de la grille : on ajoute le chemin jusqu'à elle */ const gx = Math.max(
        o0 + c,
        Math.min(o0 + (X - 2) * c, x),
      ),
      gy = Math.max(o1 + c, Math.min(o1 + (Y - 2) * c, y)),
      gz = Math.max(o2 + c, Math.min(o2 + (Z - 2) * c, z)),
      d = G.lit(E, gx, gy, gz) + Math.hypot(x - gx, y - gy, z - gz);
    if (d > 0.05) continue;
    R[i + 1] = Math.min(255, 14 + d * 5400);
    const pr = 1 - ss(0.002, 0.016, d);
    if (pr <= 0) continue;
    G.vis(x, y, z, q);
    const w0 = a > 0 ? a * a : 0,
      w1 = a < 0 ? a * a : 0,
      w2 = b > 0 ? b * b : 0,
      w3 = b < 0 ? b * b : 0,
      w4 = e > 0 ? e * e : 0,
      w5 = e < 0 ? e * e : 0,
      cr = w0 * q[0] + w1 * q[1] + w2 * q[2] + w3 * q[3] + w4 * q[4] + w5 * q[5],
      po = (L[0] * q[0] + L[1] * q[2] + L[2] * q[4]) / 1.033;
    R[i] = 255 * (1 - pr * (1 - Math.min(1, cr * 1.15 + 0.12)));
    R[i + 2] = 255 * (1 - pr * (1 - Math.min(1, po * 1.5 + 0.1)));
  }
  return R;
}
/* ---------- le travail complet : q = {genre, nom, cotes, f (mesures du visage), B (la bouche), frac, bandeau (l'épaisseur de cheveux dessous)}, K = la coupe, ou la tête au repos {P,N,I}, t = les racines communes. Rend des tableaux neufs, prêts à dessiner */
/* le tracé d'une barbe sert deux fois : on garde le dernier */ const semis = (nom, t) =>
  t.semis && t.semis.nom === nom ? t.semis.S : (t.semis = { nom, S: semeBarbe(nom, t) }).S;
export function travail(q, K, t, tete) {
  const neuf = (n) => new Float32Array(n);
  /* la barbe et les sourcils : des poils tracés à plat sur la peau au repos, les mêmes pour tous les visages */ if (
    q.genre === 'barbe' ||
    q.genre === 'sourcils'
  ) {
    const S = q.genre === 'barbe' ? semis(q.nom, tete) : semeSourcils(q.nom, tete);
    return { L: S.L.slice(), n: S.n, Z: S.Z ? S.Z.slice() : null };
  }
  const D = deforme(q.f);
  /* les quelques brins en relief d'une barbe, posés sur ce visage-là, et ce que les muscles leur font */ if (
    q.genre === 'duvet'
  ) {
    const c = duvet(semis(q.nom, tete), LB);
    if (!c.n) return { formes: [] };
    const n = c.n * 3,
      P = c.rac.slice(),
      N = c.nor.slice();
    return {
      formes: tisse([c], D, { opacite: 0.8, maille: 0.0032 }).formes,
      rac: [{ n: c.n, nt: c.nt, rac: c.rac, nor: c.nor }],
      ...transforme(P, N, D, neuf(n), neuf(n)),
      b: base(P, 0, q.B, D),
    };
  }
  if (q.genre === 'peau') {
    const n = K.P.length,
      r = transforme(K.P, K.N, D, neuf(n), neuf(n));
    return { ...r, b: base(K.P, 0, q.B, D) };
  }
  let L = coiffe(K, t, q.cotes || '', q.frac);
  /* sous un bandeau, les cheveux s'aplatissent */
  if (q.bandeau) L = serre(L, tete.tour || (tete.tour = tour(tete.P)), q.bandeau);
  const { formes, nuage } = tisse(L, D, { opacite: K.opacite, g0: K.g0 });
  return { formes, omt: tete ? ombreTete(nuage, tete.P, tete.N, D) : null };
}
/* tous les tableaux d'un résultat, pour les passer d'un calcul à l'autre sans les recopier */
export function tableaux(o, L = []) {
  if (o && o.buffer) L.push(o.buffer);
  else if (o && typeof o === 'object') for (const v of Object.values(o)) tableaux(v, L);
  return L;
}
