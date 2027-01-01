/* Le nez : une arête, un bout et deux ailes, fondus dans la peau. Chaque modèle tient en quelques mesures (mètres).
   yt : hauteur du bout, s : avancée, t : rayons du bout, r : départ de l'arête [hauteur, demi-largeur], a : arête à mi-chemin [hauteur, demi-largeur, avancée], w : ailes [écart, hauteur, avancée], e : rayons des ailes, n : narines, m : fondus */
import * as T from 'three';
const lim = (x, a, b) => Math.max(a, Math.min(b, x)),
  mix = (a, b, t) => a + (b - a) * t,
  ss = (a, b, x) => {
    const t = lim((x - a) / (b - a), 0, 1);
    return t * t * (3 - 2 * t);
  };
const smin = (a, b, k) => {
    const h = Math.max(k - Math.abs(a - b), 0) / k;
    return Math.min(a, b) - h * h * k * 0.25;
  },
  smax = (a, b, k) => -smin(-a, -b, k);
export const NEZ = {
  droit: {
    yt: -0.0456,
    s: 0.0136,
    t: [0.0172, 0.0165, 0.017],
    r: [0.032, 0.0104],
    p: 0.25,
    a: [-0.025, 0.0142, 0.0128],
    w: [0.0126, -0.0474, 0.0108],
    e: [0.009, 0.0093, 0.0096],
    n: 0.86,
    m: [0, 0.00891, 0.01, 0.019],
  },
  petit: {
    yt: -0.0438,
    s: 0.0086,
    t: [0.015, 0.0128, 0.014],
    r: [0.014, 0.008],
    a: [-0.025, 0.009, 0.004],
    w: [0.0108, -0.0456, 0.0052],
    e: [0.0074, 0.0072, 0.0084],
    n: 0.82,
  },
  rond: {
    yt: -0.045,
    s: 0.0118,
    t: [0.0216, 0.018, 0.0182],
    r: [0.018, 0.0088],
    a: [-0.025, 0.0108, 0.0056],
    w: [0.0158, -0.0476, 0.007],
    e: [0.0098, 0.0094, 0.0104],
    n: 0.98,
  },
  large: {
    yt: -0.045,
    s: 0.0092,
    t: [0.02, 0.0142, 0.015],
    r: [0.02, 0.0095],
    a: [-0.025, 0.0116, 0.0056],
    w: [0.0192, -0.0474, 0.007],
    e: [0.0112, 0.0096, 0.0108],
    n: 1.15,
  },
  retrousse: {
    yt: -0.0392,
    s: 0.0142,
    t: [0.0162, 0.0136, 0.015],
    r: [0.016, 0.008],
    a: [-0.023, 0.01, 0.0036],
    w: [0.0122, -0.0452, 0.0066],
    e: [0.0084, 0.0084, 0.0092],
    n: 1,
  },
  long: {
    yt: -0.0496,
    s: 0.014,
    t: [0.0176, 0.0156, 0.0168],
    p: 0.6,
    r: [0.031, 0.009],
    a: [-0.029, 0.0122, 0.0148],
    w: [0.0132, -0.052, 0.008],
    e: [0.0088, 0.0088, 0.01],
    n: 1,
  },
  busque: {
    yt: -0.048,
    s: 0.0128,
    t: [0.0172, 0.015, 0.0162],
    p: 0.75,
    r: [0.029, 0.0084],
    a: [-0.017, 0.0116, 0.018],
    w: [0.0128, -0.0502, 0.0076],
    e: [0.0088, 0.0088, 0.0098],
    n: 1,
  },
};
/* contour de la pièce : une poire, entre les yeux et la bouche */
export const CN = {
  yb: -0.0684,
  h: 0.103,
  W: 0.0372,
  s0: 0.21,
  a: 0.4,
  b: 1.62,
  c: 5,
}; /* c : le haut de la pièce reste assez large pour que l'arête se perde entre les yeux */
const larg = (y) => {
  const s = (y - CN.yb) / CN.h;
  return s <= 0 || s >= 1
    ? 0
    : CN.W * Math.pow(s / CN.s0, CN.a) * Math.pow((1 - s) / (1 - CN.s0), CN.b) * (1 + CN.c * Math.pow(s, 8));
};
export const TROU_NEZ = `if(uTrou.z>.5){float s=((P.y-(${CN.yb}))/${CN.h}-.5)*1.075+.5;if(s>0.&&s<1.&&ax<${(CN.W * 0.93).toFixed(5)}*pow(s/${CN.s0},${CN.a})*pow((1.-s)/${1 - CN.s0},${CN.b})*(1.+${CN.c.toFixed(1)}*pow(s,8.)))return true;}`;
const NT = 68,
  NR = 46,
  CY = -0.0445;
const contour = (() => {
  const L = [];
  for (let i = 0; i <= 600; i++) {
    const s = 0.5 - 0.5 * Math.cos((Math.PI * i) / 600),
      y = CN.yb + CN.h * s;
    L.push([larg(y), y]);
  }
  const D = [0];
  for (let i = 1; i < L.length; i++) D.push(D[i - 1] + Math.hypot(L[i][0] - L[i - 1][0], L[i][1] - L[i - 1][1]));
  const H = D[600],
    C = [];
  const lit = (d) => {
    let i = 1;
    while (i < 600 && D[i] < d) i++;
    const t = (d - D[i - 1]) / (D[i] - D[i - 1] || 1);
    return [mix(L[i - 1][0], L[i][0], t), mix(L[i - 1][1], L[i][1], t)];
  };
  /* on part du bas, on monte à gauche du personnage, on redescend de l'autre côté */ for (let k = 0; k < NT; k++) {
    const d = (k / NT) * 2 * H;
    if (d <= H) C.push(lit(d));
    else {
      const q = lit(2 * H - d);
      C.push([-q[0], q[1]]);
    }
  }
  return C;
})();
/* la forme : f<0 dedans. avec : nez compris */
export const FONDU = [0, 0.0095, 0.01, 0.019];
/* m = [arrondi de l'arête, fondu des ailes, fondu de la boule sur les joues, fondu de la boule sur l'arête] */
export function champNez(n, R) {
  const M = n.m || FONDU,
    b0 = R.z(0, n.yt),
    zb = b0 + n.s,
    zw = R.z(n.w[0], n.w[1]) + n.w[2],
    [tx, ty, tz] = n.t,
    [ex, ey, ez] = n.e;
  const ell = (x, y, z, a, b, c) => {
    const p = Math.sqrt((x * x) / (a * a) + (y * y) / (b * b) + (z * z) / (c * c)),
      q = Math.sqrt((x * x) / (a * a * a * a) + (y * y) / (b * b * b * b) + (z * z) / (c * c * c * c));
    return q < 1e-9 ? -a : (p * (p - 1)) / q;
  };
  /* l'arête : une crête douce posée sur la peau, sans bord. hauteur nulle entre les sourcils, elle monte vers la boule. r = [départ (hauteur), largeur], a = [hauteur du passage, largeur, avancée] */
  const y0 = n.r[0],
    y1 = n.a[0],
    y2 = n.yt,
    h1 = n.a[2],
    h2 = n.s + n.t[2] * 0.34,
    H = (y) => {
      if (y >= y0) return 0;
      const t = (y0 - y) / (y0 - y1);
      const e = n.p || 0;
      if (y >= y1) return h1 * mix(t * t * (1.55 - 0.55 * t), ss(0, 1, t) * 0.35 + t * 0.65, e);
      const u0 = (y1 - y) / (y1 - y2),
        u = smin(u0, 1, 0.6) /* au bout, l'arête s'arrête en douceur */,
        d0 = (h1 * mix(1.45, 0.65, e) * (y1 - y2)) / (y0 - y1);
      return h1 + d0 * u + (h2 - h1 - d0) * u * u;
    };
  const cr = (x, y, b = 1) => {
    const h = H(y);
    if (h <= 0) return 0;
    const l = mix(n.a[1], n.r[1], lim((y - y1) / (y0 - y1), 0, 1)),
      a = x / l;
    return h * Math.exp(-a * a) * (b ? ss(-0.06, n.yt, y) : 1);
  };
  const boule = (x, y, z) =>
    smin(ell(x, y - n.yt, z - zb, tx, ty, tz), ell(Math.abs(x) - n.w[0], y - n.w[1], z - zw, ex, ey, ez), M[1]);
  const nx = n.w[0] * 1.03,
    ny = n.w[1] - n.e[1] * 1.13,
    na = 0.0043 * n.n,
    nb = 0.0013 * n.n;
  const base = (x, y, z) => (z - R.z(x, y)) * 0.96,
    dos = (x, y, z) => {
      const c = cr(x, y);
      if (c < 1e-6) return base(x, y, z);
      const e = 3e-4,
        gx = (cr(x + e, y) - cr(x - e, y)) / (2 * e),
        gy =
          (cr(x, y + e, 0) - cr(x, y - e, 0)) /
          (2 * e); /* sans la coupe du bas : elle est cachée dans la boule et ferait une bosse */
      return (z - R.z(x, y) - c) / Math.sqrt(1.085 + gx * gx + gy * gy);
    };
  /* presque net sur les côtés et dessous : c'est ce bord qui dessine la boule ; très large vers l'arête */ const tout =
    (x, y, z) =>
      smin(dos(x, y, z), boule(x, y, z), mix(M[2], M[3], ss(n.yt + 0.002, n.yt + 0.02, y - 0.3 * Math.abs(x))));
  return { base, dos, tout, seul: boule, nar: [nx, ny, na, nb], narZ: zw + 0.003 };
}
/* ombre douce au point p, orientation q : [creux, ciel, clé] */
const PAS = [
    [0.0022, 0.3],
    [0.005, 0.28],
    [0.01, 0.24],
    [0.018, 0.18],
  ],
  LX = 0.481,
  LY = 0.469,
  LZ = 0.74;
function ombre(f, x, y, z, a, b, c) {
  let o = 0;
  for (const [h, w] of PAS) o += w * lim((h - f(x + a * h, y + b * h, z + c * h)) / h, 0, 1);
  let r = 1;
  const e = 0.0012;
  let X = x + a * e,
    Y = y + b * e,
    Z = z + c * e,
    t = 0.0025;
  for (let i = 0; i < 9; i++) {
    const d = f(X + LX * t, Y + LY * t, Z + LZ * t);
    r = Math.min(r, mix(0.5 + 0.5 * lim(d / (0.42 * t), -1, 1), 1, ss(0.009, 0.031, t)));
    t += lim(d, 0.0022, 0.009);
    if (t > 0.031 || r <= 0) break;
  }
  return [1 - o * mix(1, 0.42, ss(-0.004, 0.012, x)), r];
}
/* ---------- */
export class Nez {
  constructor(V, mat) {
    this.V = V;
    const n = (this.n = NT * NR),
      g = (this.g = new T.BufferGeometry());
    const f = (k) => new T.BufferAttribute(new Float32Array(n * k), k);
    g.setAttribute('position', f(3));
    g.setAttribute('normal', f(3));
    g.setAttribute('oc', f(3));
    g.setAttribute('aRepos', f(3));
    g.setAttribute('aH', f(1));
    g.setAttribute('aBar', f(1));
    const I = [];
    for (let j = 0; j < NR - 1; j++)
      for (let i = 0; i < NT; i++) {
        const a = j * NT + i,
          b = j * NT + ((i + 1) % NT),
          c = a + NT,
          d = b + NT;
        I.push(a, c, b, b, c, d);
      }
    g.setIndex(I);
    this.m = new T.Mesh(g, mat);
    this.m.frustumCulled = false;
    V.g.add(this.m);
  }
  /* calcule la forme dans le visage de base */
  forme(nom, R) {
    const n = (this.fo = typeof nom === 'object' ? nom : NEZ[nom] || NEZ.droit),
      F = (this.F = champNez(n, R)),
      g = this.g,
      P = new Float32Array(this.n * 3),
      N = new Float32Array(this.n * 3),
      f = F.tout,
      h = 4e-4;
    /* un anneau par petit pas de contour : on mesure le profil (haut et bas), puis on répartit */
    const jet = (gx, gy, r) => {
      const u = Math.pow(r, 1 / 0.92),
        de = 0.62 * Math.sin(Math.PI * Math.min(1, Math.pow(u, 0.8))) * Math.max(0, 1 - u * 0.35),
        x1 = gx * r,
        y1 = CY + gy * r,
        l = Math.hypot(gx, gy) || 1,
        dx = (gx / l) * de,
        dy = (gy / l) * de,
        z0 = R.z(x1, y1) + 0.004,
        L = Math.hypot(dx, dy, 1);
      let t = 0.045;
      for (let q = 0; q < 24; q++) {
        const d = f(x1 + dx * (t - 0.012), y1 + dy * (t - 0.012), z0 - 0.012 + t);
        if (d < 5e-5) break;
        t -= (d * 0.9) / L;
        if (t < -0.02) break;
      }
      return [x1 + dx * (t - 0.012), y1 + dy * (t - 0.012), z0 - 0.012 + t];
    };
    const RJ = (() => {
      const n = 90,
        rs = [],
        C = [0];
      for (let i = 0; i <= n; i++) rs.push(0.963 * Math.pow(i / n, 1.7));
      const dirs = [0, (NT / 4) | 0, (NT / 2) | 0].map((i) => [contour[i][0], contour[i][1] - CY]);
      let av = dirs.map((d) => jet(d[0], d[1], rs[0]));
      for (let i = 1; i <= n; i++) {
        let m = (rs[i] - rs[i - 1]) * 0.012;
        const b = dirs.map((d) => jet(d[0], d[1], rs[i]));
        b.forEach((q, k) => {
          m = Math.max(m, Math.hypot(q[0] - av[k][0], q[1] - av[k][1], q[2] - av[k][2]) * (k === 1 ? 0.55 : 1));
        });
        av = b;
        C.push(C[i - 1] + m);
      }
      const L = [];
      let i = 0;
      for (let j = 0; j < NR - 1; j++) {
        const c = (C[n] * j) / (NR - 2);
        while (i < n - 1 && C[i + 1] < c) i++;
        const t = lim((c - C[i]) / (C[i + 1] - C[i] || 1), 0, 1);
        L.push(mix(rs[i], rs[i + 1], t));
      }
      L.push(1);
      return L;
    })();
    for (let j = 0; j < NR; j++) {
      const r = RJ[j],
        u = Math.pow(r, 1 / 0.92),
        /* serrés au bout, là où ça tourne */ de =
          0.62 * Math.sin(Math.PI * Math.min(1, Math.pow(u, 0.8))) * Math.max(0, 1 - u * 0.35);
      for (let i = 0; i < NT; i++) {
        const k = (j * NT + i) * 3,
          G = contour[i],
          gx = G[0],
          gy = G[1] - CY,
          x1 = gx * r,
          y1 = CY + gy * r;
        let x = x1,
          y = y1,
          z = R.z(x1, y1);
        if (j < NR - 1) {
          const l = Math.hypot(gx, gy) || 1,
            dx = (gx / l) * de,
            dy = (gy / l) * de,
            z0 = R.z(x1, y1) + 0.004;
          /* le rayon passe par (x1,y1,z0), il s'écarte vers l'extérieur */ const L = Math.hypot(dx, dy, 1);
          let t = 0.045;
          const X = (t) => x1 + dx * (t - 0.012),
            Y = (t) => y1 + dy * (t - 0.012),
            Z = (t) => z0 - 0.012 + t;
          for (let q = 0; q < 30; q++) {
            const d = f(X(t), Y(t), Z(t));
            if (d < 2e-5) break;
            t -= (d * 0.9) / L;
            if (t < -0.02) break;
          }
          /* on affine */ let a = t - 0.0006,
            b = t + 0.0006;
          for (let q = 0; q < 7; q++) {
            const c = (a + b) / 2;
            f(X(c), Y(c), Z(c)) < 0 ? (a = c) : (b = c);
          }
          t = (a + b) / 2;
          x = X(t);
          y = Y(t);
          z = Z(t);
        }
        P[k] = x;
        P[k + 1] = y;
        P[k + 2] = z;
        const e0 = f(x + h, y, z) - f(x - h, y, z),
          e1 = f(x, y + h, z) - f(x, y - h, z),
          e2 = f(x, y, z + h) - f(x, y, z - h),
          L = Math.hypot(e0, e1, e2) || 1;
        N[k] = e0 / L;
        N[k + 1] = e1 / L;
        N[k + 2] = e2 / L;
        /* au bord de la pièce, on rejoint exactement la peau */ const w = ss(0.76, 0.97, u);
        if (w > 0) {
          const zb = R.z(x, y),
            b = R.n(x, y);
          P[k + 2] = mix(z, zb, w);
          const X = mix(N[k], b.x, w),
            Y = mix(N[k + 1], b.y, w),
            Z = mix(N[k + 2], b.z, w),
            l = Math.hypot(X, Y, Z) || 1;
          N[k] = X / l;
          N[k + 1] = Y / l;
          N[k + 2] = Z / l;
        }
      }
    }
    g.userData.p0 = P;
    g.userData.n0 = N;
    this.C = null;
    for (let k = 0; k < this.n; k++) {
      const b = R.n(P[k * 3], P[k * 3 + 1]),
        e = Math.hypot(N[k * 3] - b.x, N[k * 3 + 1] - b.y, N[k * 3 + 2] - b.z);
      g.attributes.aH.array[k] = Math.max(
        ss(0.0012, 0.006, F.base(P[k * 3], P[k * 3 + 1], P[k * 3 + 2])),
        ss(0.05, 0.34, e),
      );
    }
    g.attributes.aH.needsUpdate = true;
    g.attributes.aRepos.array.set(P);
    g.attributes.aRepos.needsUpdate = true;
    this.V._zoneNez();
    /* attaches sur la peau */ const A = this.V.anc;
    this.A = [];
    this.B = [];
    this.An = [];
    for (let i = 0; i < NT; i++) {
      const G = contour[i],
        q = (w) => A.trouve(G[0] * w, CY + (G[1] - CY) * w);
      this.B.push(q(1));
      this.A.push(q(0.965));
    }
    for (let j = 0; j < NR; j++)
      for (let i = 0; i < NT; i++) {
        const k = (j * NT + i) * 3;
        this.An.push(j > NR - 7 ? A.trouve(P[k], P[k + 1]) : null);
      }
  }
  /* ombres : celles de la tête, creusées par le nez */
  ombres(lu) {
    const O = this.g.attributes.oc.array,
      P = this.g.userData.p0,
      N = this.g.userData.n0,
      t = [0, 0, 0];
    /* C : ce que le nez se fait à lui-même, gardé tant qu'il ne change pas */ if (!this.C) {
      const C = (this.C = new Float32Array(P.length));
      for (let k = 0; k < P.length; k += 3) {
        const [a, s] = ombre(this.F.tout, P[k], P[k + 1], P[k + 2], N[k], N[k + 1], N[k + 2]),
          q = ss(0.0008, 0.0055, this.F.base(P[k], P[k + 1], P[k + 2]));
        C[k] = mix(mix(0.25, 1, a), 1, q * 0.75);
        C[k + 2] = mix(s, 1, q);
      }
    }
    const C = this.C;
    for (let k = 0; k < P.length; k += 3) {
      lu(P[k], P[k + 1], t);
      O[k] = t[0] * C[k];
      O[k + 1] = t[1];
      O[k + 2] = t[2] * C[k + 2];
    }
    {
      const W = new Float32Array(O.length);
      for (let q = 0; q < 2; q++) {
        W.set(O);
        for (let j = 0; j < NR; j++)
          for (let i = 0; i < NT; i++)
            for (const c of [0, 2]) {
              const at = (a, b) => W[(Math.max(0, Math.min(NR - 1, b)) * NT + ((a + NT) % NT)) * 3 + c],
                k = (j * NT + i) * 3 + c;
              if (j === 0) {
                let m = 0;
                for (let a = 0; a < NT; a += 4) m += W[(NT + a) * 3 + c];
                O[k] = m / (NT / 4);
              } else if (j < NR - 2)
                O[k] = 0.4 * at(i, j) + 0.15 * (at(i - 1, j) + at(i + 1, j) + at(i, j - 1) + at(i, j + 1));
            }
      }
    }
    this.g.attributes.oc.needsUpdate = true;
  }
  /* ce que le nez assombrit autour de lui : rend [creux, clé] pour un point de peau */
  autour(x, y, z, a, b, c) {
    if (Math.abs(x) > 0.055 || y > 0.02 || y < -0.1 || z < 0.09) return null;
    const [a1, s1] = ombre(this.F.tout, x, y, z, a, b, c),
      [a0, s0] = ombre(this.F.base, x, y, z, a, b, c);
    const q = ss(0.055, 0.036, Math.abs(x));
    return [
      mix(1, lim((0.25 + 0.75 * a1) / (0.25 + 0.75 * a0), 0, 1), q),
      mix(1, lim((0.02 + 0.98 * s1) / (0.02 + 0.98 * s0), 0, 1), q),
    ];
  }
  /* après chaque expression */
  pose() {
    const V = this.V,
      G = V.av.tete.geometry,
      p = this.g.attributes.position.array,
      q = this.g.attributes.normal.array,
      Q = G.attributes.position.array,
      M = G.attributes.normal.array,
      T0 = V.T0,
      v = [0, 0, 0],
      lit = (A, q, o) => {
        for (let c = 0; c < 3; c++) o[c] = A[q[0] + c] * q[3] + A[q[1] + c] * q[4] + A[q[2] + c] * q[5];
      };
    for (const [j, L, e] of [
      [NR - 2, this.A, -0.0001],
      [NR - 1, this.B, 0.00015],
    ])
      for (let i = 0; i < NT; i++) {
        const a = L[i];
        if (!a) continue;
        const k = (j * NT + i) * 3;
        lit(Q, a, v);
        const x = v[0],
          y = v[1],
          z = v[2];
        lit(M, a, v);
        p[k] = x - T0.x - v[0] * e;
        p[k + 1] = y - T0.y - v[1] * e;
        p[k + 2] = z - T0.z - v[2] * e;
      }
    for (let j = NR - 6; j < NR; j++) {
      const w = ss(NR - 7, NR - 2, j);
      for (let i = 0; i < NT; i++) {
        const a = this.An[j * NT + i];
        if (!a) continue;
        const k = (j * NT + i) * 3;
        lit(M, a, v);
        const x = mix(q[k], v[0], w),
          y = mix(q[k + 1], v[1], w),
          z = mix(q[k + 2], v[2], w),
          l = Math.hypot(x, y, z) || 1;
        q[k] = x / l;
        q[k + 1] = y / l;
        q[k + 2] = z / l;
      }
    }
    this.g.attributes.position.needsUpdate = this.g.attributes.normal.needsUpdate = true;
  }
}
