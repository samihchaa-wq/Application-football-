/* Le visage vivant : paupières, globes, cils, lèvres, dents et muscles.
   Repère de la tête : x vers la gauche du personnage, y vers le haut, z vers l'avant, en mètres. */
import * as T from 'three';
import { mat, ocle } from './matiere.js';
import { YEUX, SOURCILS, appliqueForme } from './traits.js';
import { Nez, TROU_NEZ } from './nez.js';
import * as Br from './brins.js';
import { ss, g2, mix, lim, smax, MUSCLES, REGL, ELL, ligneBouche, champ, base } from './muscles.js';
export * from './muscles.js';
/* ---------- repère un point (x,y) du visage sur la maille de la tête */
export class Ancre {
  constructor(P, I) {
    this.P = P;
    this.I = I;
    const c = (this.c = 0.006),
      G = (this.G = new Map());
    for (let t = 0; t < I.length; t += 3) {
      const a = I[t] * 3,
        b = I[t + 1] * 3,
        d = I[t + 2] * 3;
      if (P[a + 2] < 0.03 || P[b + 2] < 0.03 || P[d + 2] < 0.03) continue;
      const ar = (P[b] - P[a]) * (P[d + 1] - P[a + 1]) - (P[b + 1] - P[a + 1]) * (P[d] - P[a]);
      if (ar <= 1e-9) continue;
      const x0 = Math.floor(Math.min(P[a], P[b], P[d]) / c),
        x1 = Math.floor(Math.max(P[a], P[b], P[d]) / c),
        y0 = Math.floor(Math.min(P[a + 1], P[b + 1], P[d + 1]) / c),
        y1 = Math.floor(Math.max(P[a + 1], P[b + 1], P[d + 1]) / c);
      for (let i = x0; i <= x1; i++)
        for (let j = y0; j <= y1; j++) {
          const k = i * 1000 + j;
          let L = G.get(k);
          if (!L) G.set(k, (L = []));
          L.push(t);
        }
    }
  }
  trouve(x, y) {
    const { P, I, c, G } = this,
      L = G.get(Math.floor(x / c) * 1000 + Math.floor(y / c)) || [];
    let best = null,
      bz = -1;
    for (const t of L) {
      const a = I[t] * 3,
        b = I[t + 1] * 3,
        d = I[t + 2] * 3,
        ar = (P[b] - P[a]) * (P[d + 1] - P[a + 1]) - (P[b + 1] - P[a + 1]) * (P[d] - P[a]),
        v = ((x - P[a]) * (P[d + 1] - P[a + 1]) - (y - P[a + 1]) * (P[d] - P[a])) / ar,
        w = ((P[b] - P[a]) * (y - P[a + 1]) - (P[b + 1] - P[a + 1]) * (x - P[a])) / ar,
        u = 1 - v - w;
      if (u < -1e-4 || v < -1e-4 || w < -1e-4) continue;
      const z = u * P[a + 2] + v * P[b + 2] + w * P[d + 2];
      if (z > bz) {
        bz = z;
        best = [a, b, d, u, v, w, z];
      }
    }
    return best;
  }
}
const Q3 = [0, 0, 0],
  lit3 = (A, q, o, k) => {
    for (let c = 0; c < 3; c++) o[k + c] = A[q[0] + c] * q[3] + A[q[1] + c] * q[4] + A[q[2] + c] * q[5];
  };
/* ---------- une nappe de nu × nv points dont on recalcule la forme à chaque image */
export class Nappe {
  constructor(nu, nv, inv, extra = {}, ferme = 0) {
    this.ferme = ferme;
    this.nu = nu;
    this.nv = nv;
    this.n = nu * nv;
    this.inv = inv ? -1 : 1;
    const g = (this.g = new T.BufferGeometry()),
      n = this.n;
    this.p = new Float32Array(n * 3);
    this.q = new Float32Array(n * 3);
    g.setAttribute('position', new T.BufferAttribute(this.p, 3).setUsage(T.DynamicDrawUsage));
    g.setAttribute('normal', new T.BufferAttribute(this.q, 3).setUsage(T.DynamicDrawUsage));
    this.oc = new Float32Array(n * 3).fill(1);
    g.setAttribute('oc', new T.BufferAttribute(this.oc, 3));
    this.r = new Float32Array(n * 3);
    g.setAttribute('aRepos', new T.BufferAttribute(this.r, 3));
    for (const k in extra) {
      this[k] = new Float32Array(n * extra[k]);
      g.setAttribute(k, new T.BufferAttribute(this[k], extra[k]));
    }
    const I = [];
    for (let j = 0; j < nv - 1; j++)
      for (let i = 0; i < nu - 1; i++) {
        const a = j * nu + i,
          b = a + 1,
          c = a + nu,
          d = c + 1;
        inv ? I.push(a, c, b, b, c, d) : I.push(a, b, c, b, d, c);
      }
    g.setIndex(I);
  }
  normales() {
    const { nu, nv, p, q, inv, ferme: fe } = this;
    for (let j = 0; j < nv; j++)
      for (let i = 0; i < nu; i++) {
        const a = (j * nu + (fe && !i ? nu - 2 : Math.max(0, i - 1))) * 3,
          b = (j * nu + (fe && i === nu - 1 ? 1 : Math.min(nu - 1, i + 1))) * 3,
          c = (Math.max(0, j - 1) * nu + i) * 3,
          d = (Math.min(nv - 1, j + 1) * nu + i) * 3,
          ux = p[b] - p[a],
          uy = p[b + 1] - p[a + 1],
          uz = p[b + 2] - p[a + 2],
          vx = p[d] - p[c],
          vy = p[d + 1] - p[c + 1],
          vz = p[d + 2] - p[c + 2];
        const x = (uy * vz - uz * vy) * inv,
          y = (uz * vx - ux * vz) * inv,
          z = (ux * vy - uy * vx) * inv,
          l = Math.hypot(x, y, z) || 1,
          k = (j * nu + i) * 3;
        q[k] = x / l;
        q[k + 1] = y / l;
        q[k + 2] = z / l;
      }
  }
  maj() {
    this.g.attributes.position.needsUpdate = this.g.attributes.normal.needsUpdate = true;
  }
}
/* ---------- l'œil : un ellipsoïde un peu tourné vers l'extérieur */
const GL = { a: 0.0365, b: 0.035, c: 0.0205, tilt: 0.52, z: 0.1122 };
const ballZ = (a, b) => {
  const k = 1 - (a / GL.a) ** 2 - (b / GL.b) ** 2;
  return k <= 0.0004 ? -1 : GL.z - GL.c * (1 - Math.sqrt(k)) - a * GL.tilt;
};
export const formeOeil = (f, k) => ({ ...f, w: f.w * k, hu: f.hu * k, hl: f.hl * k });
const kr = (f, x) => (x > 0 ? f.ke : f.ki),
  arcH = (f, x) => f.hu * Math.pow(Math.max(0, 1 - Math.pow(Math.abs(x), f.pu)), kr(f, x)),
  arcB = (f, x) => -f.hl * Math.pow(Math.max(0, 1 - Math.pow(Math.abs(x), f.pl)), f.kb ?? kr(f, x));
/* bords des paupières au point x de -1 (coin du nez) à 1 (tempe). h : ouverture du haut, b : montée du bas */
export function bords(f, x, h, b) {
  const H = arcH(f, x),
    B0 = arcB(f, x),
    m = 1 - x * x,
    ar = Math.max(0, b - 0.75),
    bas = B0 * (1 - 0.6 * Math.min(1, b)) + ar * 0.015 * m,
    ferme = 1 - Math.min(1, h),
    bb = bas + ferme * Math.max(0, 1 - b) * -B0 * 0.22;
  return [h <= 1 ? mix(bb - 0.0003, H, Math.max(0, h)) : H * (1 + (h - 1) * 0.55) + (h - 1) * 0.001 * m, bb];
}
/* ---------- découpes : là où la peau de la tête laisse la place aux paupières et à la bouche */
const ZO = { xi: 0.03, xe: 0.039, yh: 0.033, yb: 0.029, e: 2.3 },
  ZB = { ax: 0.06, bu: 0.015, bd: 0.035, e: 2.2 };
export const DECOUPE = `uniform vec4 uTrou;/* écart des yeux, hauteur de bouche, œil, bouche */
 bool troue(vec3 P){if(P.z<.045)return false;float ax=abs(P.x);${TROU_NEZ}vec2 q=vec2(ax-uTrou.x,P.y);q.x/=q.x<0.?${ZO.xi.toFixed(4)}:${ZO.xe.toFixed(4)};q.y/=q.y>0.?${ZO.yh.toFixed(4)}:${ZO.yb.toFixed(4)};if(pow(abs(q.x),${ZO.e})+pow(abs(q.y),${ZO.e})<.90)return true;
 vec2 m=vec2(ax/${ZB.ax},(P.y-uTrou.y)/(P.y>uTrou.y?${ZB.bu}:${ZB.bd.toFixed(4)}));return pow(m.x,${ZB.e})+pow(abs(m.y),${ZB.e})<.90;}`;
const superE = (t, xi, xe, yh, yb, e) => {
  const c = Math.cos(t),
    s = Math.sin(t),
    k = Math.pow(Math.pow(Math.abs(c), e) + Math.pow(Math.abs(s), e), -1 / e);
  return [c * k * (c < 0 ? xi : xe), s * k * (s > 0 ? yh : yb)];
};
/* anneaux des paupières : bord, épaisseur, plaque, pli, puis la peau jusqu'à l'orbite */
/* rangées de peau autour des lèvres : serrées, pour un contour lisse de profil */ const SB = [
    0.05, 0.11, 0.18, 0.26, 0.35, 0.45, 0.55, 0.65, 0.75, 0.84, 0.92, 1,
  ],
  NVB = 10 + SB.length + 1;
const SK = [0.07, 0.17, 0.3, 0.46, 0.64, 0.82, 1],
  PL = [0, 0.3, 0.62, 0.86],
  AP = [0.06, 0.13, 0.24, 0.38, 0.54, 0.7, 0.85, 1];
const NVP = 2 + PL.length + 3 + AP.length + 1,
  NUP = 27,
  ANN = 0.885;
const FEN = (() => {
  const L = [];
  for (let i = 0; i < NUP; i++) L.push(-Math.cos((Math.PI * i) / (NUP - 1)));
  return L;
})();
/* ---------- */
export class Visage {
  constructor(av) {
    this.av = av;
    this.K = MUSCLES;
    this.w = {};
    for (const m of MUSCLES) this.w[m] = 0;
    this.et = { hG: 0.9, hD: 0.9, bG: 0, bD: 0, gx: 0, gy: 0, dil: 1 };
    this.g = new T.Group();
    av.gt.add(this.g);
    /* la tête, dans son repère, avant toute forme */ const G = av.tete.geometry;
    this.P0 = G.userData.p0 || G.attributes.position.array.slice();
    this.N0 = G.userData.n0 || G.attributes.normal.array.slice();
    this.anc = new Ancre(this.P0, G.index.array);
    const M = av.M;
    this.pau = [1, -1].map((s) => ({
      s,
      haut: new Nappe(NUP, NVP, s < 0, { aLev: 2 }),
      bas: new Nappe(NUP, NVP, s > 0, { aLev: 2 }),
    }));
    for (const o of this.pau)
      for (const n of [o.haut, o.bas]) {
        n.m = new T.Mesh(n.g, M.peauP);
        n.m.frustumCulled = false;
        this.g.add(n.m);
      }
    this.lev = [1, -1].map((c) => {
      const n = new Nappe(41, NVB, c > 0, { aLev: 2, aTr: 1, aCo: 1, aBar: 1 });
      n.c = c;
      n.m = new T.Mesh(n.g, M.peauB);
      n.m.frustumCulled = false;
      this.g.add(n.m);
      return n;
    });
    this.cil = [1, -1].map((s) => {
      const n = new Nappe(49, 4, s < 0, { aLev: 2 });
      n.s = s;
      n.m = new T.Mesh(n.g, M.cil);
      n.m.frustumCulled = false;
      this.g.add(n.m);
      return n;
    });
    this.J = new Float32Array(0);
  }
  /* tout ce qui dépend des réglages (forme du visage, yeux, bouche…). On ne refait que ce que le réglage touché change ; o.sF = la forme du visage en toutes lettres, o.cuit = les muscles de la tête, s'ils ont été calculés à part */
  regle(c, fF, o) {
    this.c = c;
    this.F = fF;
    const { R, ec, B, forme, lip } = o,
      s = {
        F: o.sF ?? String(Math.random()),
        B: JSON.stringify(B),
        fo: JSON.stringify(forme) + ec,
        lip: JSON.stringify(lip),
        nez: JSON.stringify(c.nez || 'droit'),
        kr: +!!(c.barbe && c.barbe !== 'aucune'),
      },
      v = this.s || {},
      n = (...k) => k.some((q) => v[q] !== s[q]);
    this.s = s;
    this.R = R;
    this.ec = ec;
    this.B = B;
    this.fo = forme;
    this.av.U.trou.value.set(ec, B.y, 1, 0);
    this.av.U.coin.value.set(B.w, ligneBouche(B.w, B));
    this.av.U.bou.value.set(B.w, B.y - REGL.b * 0.35, REGL.b, REGL.b);
    const Fw = fF || ((x, y, z) => [x, y, z]),
      e = 8e-4;
    this.Fw = Fw;
    /* jacobienne de la forme du visage en un point */ const jac = (x, y, z, J, k) => {
      const a = Fw(x, y, z),
        p = Fw(x + e, y, z),
        q = Fw(x, y + e, z),
        r = Fw(x, y, z + e);
      J[k] = a[0];
      J[k + 1] = a[1];
      J[k + 2] = a[2];
      for (let i = 0; i < 3; i++) {
        J[k + 3 + i] = (p[i] - a[i]) / e;
        J[k + 6 + i] = (q[i] - a[i]) / e;
        J[k + 9 + i] = (r[i] - a[i]) / e;
      }
    };
    this.jac = jac;
    const nT = (this.nT = n('F', 'B')),
      nN = n('nez'),
      nP = n('F', 'fo'),
      nL = n('F', 'B', 'lip', 'kr');
    if (nT) this._tete(o.cuit);
    if (!this.nez) this.nez = new Nez(this, this.av.M.peauN);
    if (nN) {
      this.nez.forme(c.nez || 'droit', R);
      this.av.U.nar.value.set(...this.nez.F.nar);
      this.av.U.narZ.value = this.nez.F.narZ;
      this.auT = null;
      for (const q of [...this.pau.flatMap((p) => [p.haut, p.bas]), ...this.lev]) q.au = null;
    }
    if (nN || nT) {
      appliqueForme(this.nez.g, fF);
      this.aN = this.attache(this.nez.g);
    }
    if (nP) {
      this._paupieres(jac);
      for (const p of this.pau) p.haut.au = p.bas.au = p.haut.tr = p.bas.tr = null;
    }
    if (nL) {
      this._levres(jac, lip);
      for (const q of this.lev) q.au = q.tr = null;
    }
    if (!nN && nT) this._zoneNez();
    this.ombres();
  }
  _joue(b, w, p, q) {
    for (const k of b) {
      const v = w[k.m];
      if (!v) continue;
      const { I, D } = k;
      for (let j = 0; j < I.length; j++) {
        const i = I[j] * 3,
          d = j * 3;
        p[i] += D[d] * v;
        p[i + 1] += D[d + 1] * v;
        p[i + 2] += D[d + 2] * v;
      }
    }
    /* normale : n' = n - (gradient)ᵀ n, au premier ordre */ for (const k of b) {
      const v = w[k.m];
      if (!v) continue;
      const { I, G, n0 } = k;
      for (let j = 0; j < I.length; j++) {
        const i = I[j] * 3,
          d = j * 9,
          x = n0[j * 3],
          y = n0[j * 3 + 1],
          z = n0[j * 3 + 2];
        q[i] -= (G[d] * x + G[d + 1] * y + G[d + 2] * z) * v;
        q[i + 1] -= (G[d + 3] * x + G[d + 4] * y + G[d + 5] * z) * v;
        q[i + 2] -= (G[d + 6] * x + G[d + 7] * y + G[d + 8] * z) * v;
      }
    }
  }
  _norme(b, q) {
    const vu = this._vu || (this._vu = new Uint8Array(70000));
    for (const k of b) {
      for (const i of k.I)
        if (!vu[i]) {
          vu[i] = 1;
          const j = i * 3,
            l = Math.hypot(q[j], q[j + 1], q[j + 2]) || 1;
          q[j] /= l;
          q[j + 1] /= l;
          q[j + 2] /= l;
        }
    }
    for (const k of b) for (const i of k.I) vu[i] = 0;
  }
  attache(geo, cote = 0, cuit = null) {
    /* une pièce qui suit la peau : tête ou barbe */ const { L: b, t } =
        cuit || base(geo.userData.p0, cote, this.B, this.Fw),
      p = geo.attributes.position.array,
      q = geo.attributes.normal.array;
    for (const k of b) {
      k.n0 = new Float32Array(k.I.length * 3);
      for (let j = 0; j < k.I.length; j++) for (let c = 0; c < 3; c++) k.n0[j * 3 + c] = q[k.I[j] * 3 + c];
    }
    const p0 = p.slice();
    return { geo, b, p0, q0: p0, n0: q.slice(), t };
  }
  _anime(a) {
    const p = a.geo.attributes.position.array,
      q = a.geo.attributes.normal.array,
      { p0, n0, t } = a;
    for (const i of t) {
      const j = i * 3;
      p[j] = p0[j];
      p[j + 1] = p0[j + 1];
      p[j + 2] = p0[j + 2];
      q[j] = n0[j];
      q[j + 1] = n0[j + 1];
      q[j + 2] = n0[j + 2];
    }
    this._joue(a.b, this.w, p, q);
    this._norme(a.b, q);
    a.geo.attributes.position.needsUpdate = a.geo.attributes.normal.needsUpdate = true;
  }
  /* remet la peau au repos : à faire avant tout changement de réglage */
  repos() {
    for (const a of [this.aT, this.aN, ...(this.aB || [])])
      if (a) {
        a.geo.attributes.position.array.set(a.q0 || a.p0);
        a.geo.attributes.normal.array.set(a.n0);
      }
  }
  _tete(cuit) {
    this.aT = this.attache(this.av.tete.geometry, 0, cuit);
    this.T0 = this.av.T0;
    this.aB = [];
  }
  barbe(L) {
    /* une barbe suit la peau, posée juste au-dessus */ this.aB = L.map((m) => {
      const g = m.geometry,
        a = this.attache(g, 0, g.userData.cuit);
      a.q0 = a.p0.slice();
      for (let i = 0; i < a.p0.length; i++)
        a.p0[i] += a.n0[i] * 0.0007 * ss(0.03, 0.085, g.userData.p0[i - (i % 3) + 2]);
      return a;
    });
  }
  /* la barbe a changé, pas le visage : la zone de poils de la bouche et du nez */
  zones() {
    for (const n of this.lev) this._zoneLevre(n);
    this._zoneNez();
  }
  _zoneNez() {
    const g = this.nez.g;
    this.barbeSur(g, g.userData.p0, (k) => g.attributes.aH.array[k] > 0.75);
    const A = g.attributes.aBar.array;
    for (let k = 0; k < A.length; k++) A[k] = Math.max(0, A[k] - (globalThis.NZ ?? 0.04));
  }
  _zoneLevre(n) {
    const p = n.r;
    this.barbeSur(n.g, n.r, (q) => n.aLev[q * 2] <= 0);
    /* la barbe s'arrête au ras des lèvres, et se resserre aux coins */ const A = n.g.attributes.aBar.array;
    for (let k = 0; k < n.n; k++) {
      const x = p[k * 3],
        s =
          (n.c > 0 ? 3 - 0.8 * g2(x / 0.012) : 2.8 + 3.4 * g2(x / 0.021)) *
          (1 - 0.62 * ss(0.66, 1.02, Math.abs(x) / this.B.w));
      A[k] = Math.min(A[k], Math.max(0, 0.5 + (n.aTr[k] - s) * 0.025));
    }
    n.g.attributes.aBar.needsUpdate = true;
  }
  /* -------- paupières */
  _paupieres(jac) {
    const { ec } = this;
    for (const o of this.pau) {
      const s = o.s;
      for (const [n, cote] of [
        [o.haut, 1],
        [o.bas, -1],
      ]) {
        n.J = new Float32Array(n.n * 12);
        n.B = [];
        n.zA = [];
        n.nA = [];
        n.bx = new Float32Array(NUP);
        n.by = new Float32Array(NUP);
        n.A = [];
        for (let i = 0; i < NUP; i++) {
          const th = Math.PI * (1 - i / (NUP - 1)) * cote,
            [bx, by] = superE(th, ZO.xi, ZO.xe, ZO.yh, ZO.yb, ZO.e);
          n.bx[i] = bx * ANN;
          n.by[i] = by * ANN;
          n.B.push(this.anc.trouve(s * (ec + bx), by));
          const q = this.anc.trouve(s * (ec + bx * ANN), by * ANN);
          n.A.push(q);
          const nn = [0, 0, 1];
          if (q) lit3(this.N0, q, nn, 0);
          n.zA.push(q ? q[6] : this.R.z(s * (ec + bx * ANN), by * ANN));
          n.nA.push(nn);
        }
        this._formePau(o, n, cote, 1, 0, 0);
        const p = n.p,
          r = n.r;
        r.set(p);
        for (let k = 0; k < n.n; k++) jac(p[k * 3], p[k * 3 + 1], p[k * 3 + 2], n.J, k * 12);
        n.p0 = p.slice();
        this._fond(
          n,
          NUP,
          NVP,
          Array.from({ length: NVP }, (_, j) => {
            const J = j - 2 - PL.length;
            if (cote > 0)
              return j < 2
                ? 0
                : J < 0
                  ? 0.72 + 0.2 * PL[j - 2]
                  : J < 3
                    ? 0.9 + 0.03 * J
                    : mix(0.8, 1, ss(0, 0.55, AP[J - 3] ?? 1));
            return j < 2 ? 0 : J < 0 ? ss(-0.1, 0.6, PL[j - 2]) : 1;
          }),
          FEN.map((x) => 0.9 * ss(0.6, 0.1, Math.sqrt(1 - x * x))),
        );
      }
    }
  }
  /* oc : on reprend les ombres cuites de la tête, et on creuse le pli et le bord */
  ombres() {
    const G = this.av.tete.geometry,
      O = this.av.oc0,
      k = 1 / 255,
      t = [0, 0, 0],
      nz = this.nez && this.nez.F ? this.nez : null,
      R = this.R,
      AT = G.attributes.oc.array;
    /* où tombe chaque point d'une nappe sur la tête (tr), et ce que le nez y assombrit (au) : gardés tant que rien ne bouge */
    const pre = (n) => {
      const r = n.r;
      if (!n.tr) {
        n.tr = [];
        for (let i = 0; i < n.n; i++) n.tr.push(this.anc.trouve(r[i * 3], r[i * 3 + 1]));
      }
      if (!n.au) {
        n.au = new Float32Array(n.n * 2).fill(1);
        if (nz)
          for (let i = 0; i < n.n; i++) {
            const x = r[i * 3],
              y = r[i * 3 + 1],
              N = R.n(x, y),
              a = nz.autour(x, y, R.z(x, y), N.x, N.y, N.z);
            if (a) {
              n.au[i * 2] = a[0];
              n.au[i * 2 + 1] = a[1];
            }
          }
      }
    };
    const lu = (A, q, o) => {
      if (!q) {
        o[0] = o[1] = o[2] = 0.9;
        return;
      }
      for (let c = 0; c < 3; c++)
        o[c] = (A[(q[0] / 3) * 3 + c] * q[3] + A[(q[1] / 3) * 3 + c] * q[4] + A[(q[2] / 3) * 3 + c] * q[5]) * k;
    };
    if (nz) {
      nz.ombres((x, y, o) => lu(O, this.anc.trouve(x, y), o));
      const A = G.attributes.oc,
        P = this.P0,
        N = this.N0;
      if (!this.auT) {
        const L = [];
        for (let i = 0; i < P.length; i += 3) {
          const a = nz.autour(P[i], P[i + 1], P[i + 2], N[i], N[i + 1], N[i + 2]);
          if (a) L.push(i, a[0], a[1]);
        }
        this.auT = L;
      }
      A.array.set(O);
      const L = this.auT;
      for (let j = 0; j < L.length; j += 3) {
        const i = L[j];
        A.array[i] = O[i] * L[j + 1];
        A.array[i + 2] = O[i + 2] * L[j + 2];
      }
      A.needsUpdate = true;
    }
    const point = (n, i, w) => {
      const q = n.tr[i];
      lu(O, q, t);
      t[0] *= n.au[i * 2];
      t[2] *= n.au[i * 2 + 1];
      if (w > 0 && q)
        for (let c = 0; c < 3; c++)
          t[c] = mix(t[c], (AT[q[0] + c] * q[3] + AT[q[1] + c] * q[4] + AT[q[2] + c] * q[5]) * k, w);
    };
    for (const o of this.pau)
      for (const [n, cote] of [
        [o.haut, 1],
        [o.bas, -1],
      ]) {
        pre(n);
        for (let j = 0; j < NVP; j++)
          for (let i = 0; i < NUP; i++) {
            const a = (j * NUP + i) * 3;
            point(n, j * NUP + i, j >= NVP - 2 ? 1 : j === NVP - 3 ? 0.5 : 0);
            const m = 1 - FEN[i] * FEN[i];
            let f = 1;
            const J = j - 2 - PL.length;
            if (j < 2) f = cote > 0 ? 0.72 : 0.92;
            else if (cote < 0) f = 1;
            else if (j < 2 + PL.length) f = mix(0.92, 1, PL[j - 2]);
            else if (J < 3) f = cote > 0 ? mix(1, [0.99, 0.94, 0.99][J], Math.sqrt(m)) : 1;
            else f = cote > 0 ? mix(1, mix(0.94, 1, ss(0, 0.35, AP[J - 3] ?? 1)), Math.sqrt(m)) : 1;
            n.oc[a] = t[0] * f;
            n.oc[a + 1] = t[1];
            n.oc[a + 2] = t[2] * mix(1, f, 0.5);
            n.aLev[(j * NUP + i) * 2] =
              j < 2 ? j : j < 2 + PL.length ? 1 + PL[j - 2] : J < 3 ? 2 + (J - 1) * 0.12 : 2.2 + (AP[J - 3] ?? 1);
            n.aLev[(j * NUP + i) * 2 + 1] = cote;
          }
        n.g.attributes.oc.needsUpdate = n.g.attributes.aLev.needsUpdate = true;
      }
    if (this.lev && this.lev[0].J)
      for (const n of this.lev) {
        pre(n);
        for (let k = 0; k < n.n; k++) {
          const a = k * 3,
            q = n.aLev[k * 2],
            J = (k / 41) | 0;
          point(n, k, J >= 16 ? 1 : J === 15 ? 0.55 : 0);
          const f =
            q < 0
              ? 0.05 + 0.25 * ss(-1, 0, q)
              : q < 1
                ? mix(this.levN ? 0.66 : 0.55, 1, ss(0, this.levN ? 0.55 : 0.3, q))
                : this.levN
                  ? 1
                  : mix(n.c < 0 ? 0.93 : 0.98, 1, ss(1, 1.45, q));
          n.oc[a] = t[0] * f;
          n.oc[a + 1] = t[1];
          n.oc[a + 2] = t[2] * mix(1, f, 0.75);
        }
        n.g.attributes.oc.needsUpdate = true;
      }
  }
  /* la forme des paupières dans le visage de base */
  _formePau(o, n, cote, h, b) {
    const { ec, fo: f, R } = this,
      s = o.s,
      p = n.p,
      ci = Math.cos(f.inc),
      si = Math.sin(f.inc),
      th = 0.0015;
    for (let i = 0; i < NUP; i++) {
      const x = FEN[i],
        m = 1 - x * x,
        rm = Math.sqrt(m),
        [ht, bs] = bords(f, x, h, b),
        y = cote > 0 ? ht : bs,
        ref = cote > 0 ? arcH(f, x) : arcB(f, x),
        u = x * f.w,
        mx = ci * u - si * y,
        my = si * u + ci * y + (f.oy || 0),
        dx = n.bx[i] - mx,
        dy = n.by[i] - my,
        lg = Math.hypot(dx, dy),
        ouvre = cote > 0 ? Math.max(0, ref - ht) : Math.max(0, bs - ref);
      const cd = (cote > 0 ? mix(0.0043, 0.0066, rm) : mix(0.0043, 0.0088, rm)) + ouvre * 0.93,
        gc = Math.min(0.66, cd / lg),
        Z = (g) => R.z(s * (ec + mx + dx * g), my + dy * g),
        L = (g) => ballZ(mx + dx * g, my + dy * g);
      /* courbe la plus simple entre le bord de la paupière et l'orbite : une seule courbure, donc ni cerne ni marche */
      const z1 = n.zA[i],
        nA = n.nA[i],
        m1 = -(nA[0] * s * dx + nA[1] * dy) / Math.max(0.35, nA[2]),
        ecz = z1 - Z(1),
        ze = Math.max(L(0), 0.09) + th,
        q2 = m1 - (z1 - ze),
        q1 = 2 * (z1 - ze) - m1,
        lc = L(gc),
        l0 = lc < 0 ? 0 : lc + th,
        z0 = smax(l0, Z(gc) + ecz, 0.0012) - 0.0006,
        n1 = m1 * (1 - gc),
        k2 = n1 - (z1 - z0),
        k1 = 2 * (z1 - z0) - n1,
        saut = lc < 0 ? 0 : z0 - l0,
        w = cote > 0 ? ss(0.15, 0.75, rm) : 0;
      for (let j = 0; j < NVP; j++) {
        let g;
        const J = j - 2 - PL.length;
        if (j < 2) g = 0;
        else if (J < 0) g = gc * PL[j - 2] * 0.92;
        else if (J < 3) {
          g = gc + (J - 1) * Math.min(0.0011 / lg, (1 - gc) * 0.1);
        } else {
          const e = Math.min(0.002 / lg, (1 - gc) * 0.18);
          g = gc + e + (1 - gc - e) * (AP[J - 3] ?? 1);
        }
        const ox = mx + dx * g,
          oy = my + dy * g + (j === 1 ? (cote > 0 ? 0.0004 : -0.001) * rm : 0);
        let z;
        if (j < 2) z = j ? ze : ze - th + 0.0001;
        else {
          z = ze + q1 * g + q2 * g * g;
          if (w) {
            const t = (g - gc) / (1 - gc);
            let a;
            if (t <= 0) {
              const zb = ballZ(ox, oy);
              a = zb < 0 ? z0 : zb + th + saut * ss(0.35, 1, g / gc);
            } else a = z0 + k1 * t + k2 * t * t;
            z = mix(z, a, w);
          } else {
            z += (0.0012 * b + 0.0002) * g2((g * lg - 0.0045) / 0.0036) * m;
            const zb = ballZ(ox, oy);
            if (zb > 0) z = smax(z, zb + th, 0.0008);
          }
        }
        const k = (j * NUP + i) * 3;
        if (j === NVP - 1) {
          const X = s * (ec + n.bx[i] / ANN),
            Y = n.by[i] / ANN;
          p[k] = X;
          p[k + 1] = Y;
          p[k + 2] = R.z(X, Y);
        } else {
          p[k] = s * (ec + ox);
          p[k + 1] = oy;
          p[k + 2] = z;
        }
      }
    }
  }
  /* -------- bouche : lèvres, coins, fond ; chaque muscle donne une position complète, on mélange ensuite */
  _levres(jac, lip) {
    this.levN = !lip.c;
    const B = this.B,
      R = this.R,
      NU = 41,
      U = this.w,
      o1 = [0, 0, 0],
      o2 = [0, 0, 0],
      Q = [0, 0.1, 0.26, 0.46, 0.68, 0.87, 1],
      S = SB,
      kr_ = this.av.choix.barbe && this.av.choix.barbe !== 'aucune' ? 0.35 : 1;
    /* le relief des lèvres, celui qu'on voit de profil */ const rel = (X, Y, c, yl) => {
      const d = Y - yl;
      return (
        kr_ *
        g2(X / 0.0185) *
        (1 - g2(d / 0.003)) *
        (c > 0 ? 0.0022 * g2((d - 0.0052) / 0.0056) : 0.0018 * g2((d + 0.0064) / 0.0052))
      );
    };
    const HU = lip.h[0],
      HL = lip.h[1],
      hau = (u, c) =>
        c > 0
          ? HU *
            Math.pow(Math.max(0, 1 - u * u), 0.62) *
            (1 - 0.2 * g2(u / 0.13) + 0.07 * g2((Math.abs(u) - 0.27) / 0.17))
          : HL * Math.pow(Math.max(0, 1 - u * u), 0.52),
      sec = (q) =>
        q <= 0 ? -0.002 : -0.002 * Math.pow(1 - q, 5) + Math.pow(Math.sin(Math.PI * Math.min(1, q * 0.86 + 0.12)), 1.1);
    const pose = (n, m, out) => {
      const c = n.c;
      for (let i = 0; i < NU; i++) {
        const ph = (Math.PI * i) / (NU - 1),
          x = B.w * Math.cos(ph),
          u = x / B.w,
          yl = ligneBouche(x, B),
          h = hau(u, c),
          bo =
            (c > 0 ? 0.0004 + 0.42 * (HU - 0.004) : 0.0004 + 0.5 * (HL - 0.006)) *
            Math.pow(Math.max(0, 1 - u * u), 0.55);
        const zl = R.z(x, yl);
        if (m) champ(m, x, yl, zl, c, B, o1);
        else o1[0] = o1[1] = o1[2] = 0; /* la lèvre bouge d'un bloc */
        const k0 =
            (m &&
              (m.startsWith('sou')
                ? -0.2
                : m === 'jaw'
                  ? -0.14
                  : m === 'moue'
                    ? 0.32
                    : m === 'lev' || m === 'lab'
                      ? -0.1
                      : 0)) ||
            0,
          hh = h * (1 + k0 * (m && m.startsWith('sou') ? 0.9 : 1)),
          bb = bo * (1 + k0 * 0.9);
        const [ex, ey] = superE(((Math.PI * i) / (NU - 1)) * c, ZB.ax, ZB.ax, ZB.bu, ZB.bd, ZB.e),
          bx = ex * ANN,
          by = B.y + ey * ANN,
          ki = 0.12 + 0.88 * Math.sqrt(Math.max(0, 1 - u * u));
        for (let j = 0; j < NVB; j++) {
          let X,
            Y,
            Z,
            q,
            dx = o1[0],
            dy = o1[1],
            dz = o1[2];
          if (j === 0) {
            q = -1;
            X = x * 0.3;
            Y = yl;
            Z = zl - 0.052;
            dy *= 0.8;
          } else if (j === 1) {
            q = -0.6;
            X = x * 0.93;
            Y = yl + c * 0.0075 * ki;
            Z = zl - 0.026;
          } else if (j === 2) {
            q = -0.2;
            X = x * 0.995;
            Y = yl + c * 0.005 * ki;
            Z = zl - 0.0085;
          } else if (j < 10) {
            q = Q[j - 3];
            X = x;
            Y = yl + c * hh * q;
            Z = R.z(X, yl + c * h * q) + bb * sec(q);
          } else if (j === NVB - 1) {
            q = 2.1;
            X = ex;
            Y = B.y + ey;
            Z = R.z(X, Y);
            if (m) {
              champ(m, X, Y, Z, c, B, o2);
              dx = o2[0];
              dy = o2[1];
              dz = o2[2];
            }
          } else {
            const g = S[j - 10];
            q = 1 + g;
            const x0 = x,
              y0 = yl + c * h,
              X0 = mix(x0, bx, g),
              Y0 = mix(y0, by, g);
            X = X0;
            Y = Y0 + (1 - ss(0, 0.45, g)) * c * (hh - h);
            Z = R.z(X0, Y0);
            if (m) {
              champ(m, X0, Y0, Z, c, B, o2);
              const t = m.startsWith('sou') ? 1 : ss(0, m === 'jaw' || m === 'lab' || m === 'lev' ? 1 : 0.42, g);
              dx = mix(o1[0], o2[0], t);
              dy = mix(o1[1], o2[1], t);
              dz = mix(o1[2], o2[2], t);
            }
          }
          if (j > 2 && j < NVB - 1) Z += rel(X, j < 10 ? yl + c * h * Q[j - 3] : Y, c, ligneBouche(X, B));
          const k = (j * NU + i) * 3;
          out[k] = X + dx;
          out[k + 1] = Y + dy;
          out[k + 2] = Z + dz;
          if (!m) ((n.aLev[(j * NU + i) * 2] = q), (n.aLev[(j * NU + i) * 2 + 1] = u));
        }
      }
    };
    const LB = [];
    for (let i = 0; i <= 60; i++) {
      const x = (i / 30 - 1) * B.w;
      LB.push([x, ligneBouche(x, B)]);
    }
    const Fw = this.Fw;
    for (const n of this.lev) {
      const w = (a) => {
        for (let k = 0; k < a.length; k += 3) {
          const v = Fw(a[k], a[k + 1], a[k + 2]);
          a[k] = v[0];
          a[k + 1] = v[1];
          a[k + 2] = v[2];
        }
        return a;
      };
      const p = new Float32Array(n.n * 3);
      pose(n, null, p);
      n.r.set(p);
      for (let k = 0; k < n.n; k++) {
        const x = p[k * 3],
          y = p[k * 3 + 1],
          q = n.aLev[k * 2];
        let d = 0;
        if (q > 0) {
          d = 1;
          for (let i = 0; i < 60; i++) {
            const a = LB[i],
              c = LB[i + 1],
              ux = c[0] - a[0],
              uy = c[1] - a[1],
              t = lim(((x - a[0]) * ux + (y - a[1]) * uy) / (ux * ux + uy * uy), 0, 1);
            d = Math.min(d, Math.hypot(x - a[0] - ux * t, y - a[1] - uy * t));
          }
        }
        n.aTr[k] = d * 1000;
        n.aCo[k] = Math.min(1.2, Math.abs(x) / B.w);
      }
      n.g.attributes.aCo.needsUpdate = true;
      this._zoneLevre(n);
      n.g.attributes.aTr.needsUpdate = n.g.attributes.aRepos.needsUpdate = n.g.attributes.aLev.needsUpdate = true;
      n.b0 = w(p.slice());
      n.bk = this.K.map((m) => {
        const a = new Float32Array(n.n * 3);
        pose(n, m, a);
        let t = 0;
        for (let k = 0; k < a.length; k++) t = Math.max(t, Math.abs(a[k] - p[k]));
        if (t < 1e-5) return null;
        w(a);
        for (let k = 0; k < a.length; k++) a[k] -= n.b0[k];
        return a;
      });
      n.J = 1;
      /* sans rouge à lèvres, la lèvre n'est qu'un trait sur une peau lisse */ const nu_ = lip.c ? 0.15 : 0.92;
      this._fond(
        n,
        NU,
        NVB,
        Array.from({ length: NVB }, (_, j) =>
          j < 3 ? 0 : j < 10 ? nu_ : j === NVB - 1 ? 1 : mix(Math.max(0.35, nu_), 1, ss(0, 0.38, SB[j - 10])),
        ),
      );
      n.B = [];
      n.A = [];
      for (let i = 0; i < NU; i++) {
        const [ex, ey] = superE(((Math.PI * i) / (NU - 1)) * n.c, ZB.ax, ZB.ax, ZB.bu, ZB.bd, ZB.e);
        n.B.push(this.anc.trouve(ex, B.y + ey));
        n.A.push(this.anc.trouve(ex * ANN, B.y + ey * ANN));
      }
    }
  }
  /* la zone de barbe naissante, reprise de la tête pour la bouche et le nez */
  barbeSur(g, r, nu) {
    const Z = this.av.tete.geometry.attributes.aZo,
      A = g.attributes.aBar;
    if (!Z || !A) return;
    const z = Z.array,
      s = Z.itemSize / 3;
    for (let k = 0; k < A.count; k++) {
      const q = nu && nu(k) ? null : this.anc.trouve(r[k * 3], r[k * 3 + 1]);
      A.array[k] = q ? (z[q[0] * s] * q[3] + z[q[1] * s] * q[4] + z[q[2] * s] * q[5]) / 255 : 0;
    }
    A.needsUpdate = true;
  }
  /* bord extérieur : exactement la peau de la tête, telle qu'elle est maintenant */
  _bord(n, j, NU, L, e) {
    const G = this.av.tete.geometry,
      P = G.attributes.position.array,
      N = G.attributes.normal.array,
      T0 = this.T0;
    for (let i = 0; i < NU; i++) {
      const q = L[i];
      if (!q) continue;
      const k = (j * NU + i) * 3;
      lit3(P, q, n.p, k);
      lit3(N, q, Q3, 0);
      n.p[k] -= T0.x + Q3[0] * e;
      n.p[k + 1] -= T0.y + Q3[1] * e;
      n.p[k + 2] -= T0.z + Q3[2] * e;
    }
  }
  /* l'orientation se fond dans celle de la tête, qui est parfaitement lisse. n.fo[j] : part de la tête, rangée par rangée */
  _fond(n, NU, nv, part, coin) {
    n.fo = part;
    n.fc = coin;
    n.An = [];
    for (let j = 0; j < nv; j++)
      for (let i = 0; i < NU; i++) {
        const k = (j * NU + i) * 3;
        n.An.push(part[j] > 0 ? this.anc.trouve(n.r[k], n.r[k + 1]) : null);
      }
  }
  _bordN(n, NU, nv) {
    const N = this.av.tete.geometry.attributes.normal.array;
    for (let j = 0; j < nv; j++) {
      const w0 = n.fo[j];
      if (!w0) continue;
      for (let i = 0; i < NU; i++) {
        const q = n.An[j * NU + i];
        if (!q) continue;
        const k = (j * NU + i) * 3,
          w = n.fc ? mix(w0, 1, n.fc[i]) : w0;
        lit3(N, q, Q3, 0);
        const x = mix(n.q[k], Q3[0], w),
          y = mix(n.q[k + 1], Q3[1], w),
          z = mix(n.q[k + 2], Q3[2], w),
          l = Math.hypot(x, y, z) || 1;
        n.q[k] = x / l;
        n.q[k + 1] = y / l;
        n.q[k + 2] = z / l;
      }
    }
  }
  /* -------- applique l'expression du moment */
  applique(tout = true) {
    const w = this.w,
      E = this.et;
    if (tout) {
      this._anime(this.aT);
      if (this.aN) {
        this._anime(this.aN);
        this.nez.pose();
      }
      for (const a of this.aB) this._anime(a);
      /* bouche */ for (const n of this.lev) {
        const p = n.p;
        p.set(n.b0);
        this.K.forEach((m, k) => {
          const v = w[m],
            a = n.bk[k];
          if (!v || !a) return;
          for (let i = 0; i < p.length; i++) p[i] += a[i] * v;
        });
        const a0 = (NVB - 2) * 41 * 3,
          av = p.slice(a0, a0 + 123);
        this._bord(n, NVB - 2, 41, n.A, -0.0001);
        this._bord(n, NVB - 1, 41, n.B, 0.00012);
        /* l'écart se répartit sur la peau */ for (let i = 0; i < 41; i++)
          for (let c = 0; c < 3; c++) {
            const e = p[a0 + i * 3 + c] - av[i * 3 + c];
            for (let j = 11; j < NVB - 2; j++) {
              const g = SB[j - 10];
              p[(j * 41 + i) * 3 + c] += e * g * g * (3 - 2 * g);
            }
          }
        n.normales();
      }
      this._coins(this.lev[0], this.lev[1], 41, NVB);
      for (const n of this.lev) {
        this._bordN(n, 41, NVB);
        n.maj();
      }
    }
    /* paupières */ for (const o of this.pau) {
      const G = o.s > 0 ? 'G' : 'D',
        h = E['h' + G] + E.gy * 28,
        b = lim(E['b' + G] + w['sou' + G] * 0.24 + w['jou' + G] * 0.28 - E.gy * 10, 0, 1.6);
      for (const [n, cote] of [
        [o.haut, 1],
        [o.bas, -1],
      ]) {
        this._formePau(o, n, cote, h, b);
        const p = n.p,
          p0 = n.p0,
          J = n.J;
        for (let k = 0; k < n.n; k++) {
          const a = k * 3,
            c = k * 12,
            x = p[a] - p0[a],
            y = p[a + 1] - p0[a + 1],
            z = p[a + 2] - p0[a + 2];
          p[a] = J[c] + J[c + 3] * x + J[c + 6] * y + J[c + 9] * z;
          p[a + 1] = J[c + 1] + J[c + 4] * x + J[c + 7] * y + J[c + 10] * z;
          p[a + 2] = J[c + 2] + J[c + 5] * x + J[c + 8] * y + J[c + 11] * z;
        }
        /* la peau autour suit la pommette et le front */ const j1 = (NVP - 2) * NUP,
          av = new Float32Array(NUP * 3);
        for (let i = 0; i < NUP * 3; i++) av[i] = p[j1 * 3 + i];
        this._bord(n, NVP - 2, NUP, n.A, -0.0001);
        this._bord(n, NVP - 1, NUP, n.B, 0.0005);
        for (let i = 0; i < NUP; i++) {
          const dx = p[(j1 + i) * 3] - av[i * 3],
            dy = p[(j1 + i) * 3 + 1] - av[i * 3 + 1],
            dz = p[(j1 + i) * 3 + 2] - av[i * 3 + 2];
          for (let j = cote > 0 ? 3 + PL.length : 3; j < NVP - 2; j++) {
            const J = j - 2 - PL.length,
              g =
                cote > 0
                  ? (AP[J - 3] ?? 0)
                  : J < 0
                    ? 0.46 * PL[j - 2]
                    : J < 3
                      ? 0.48 + 0.02 * J
                      : 0.52 + 0.48 * AP[J - 3],
              f = g * g * (3 - 2 * g),
              k = (j * NUP + i) * 3;
            p[k] += dx * f;
            p[k + 1] += dy * f;
            p[k + 2] += dz * f;
          }
        }
        n.normales();
      }
      this._coins(o.haut, o.bas, NUP, NVP);
      for (const n of [o.haut, o.bas]) {
        this._bordN(n, NUP, NVP);
        n.maj();
      }
      this._cils(o, h, b);
    }
    if (this.suite) this.suite(w, E, tout);
  }
  _coins(a, b, NU, nv) {
    for (const i of [0, NU - 1])
      for (let j = 0; j < nv; j++) {
        const k = (j * NU + i) * 3,
          x = a.q[k] + b.q[k],
          y = a.q[k + 1] + b.q[k + 1],
          z = a.q[k + 2] + b.q[k + 2],
          l = Math.hypot(x, y, z) || 1;
        a.q[k] = b.q[k] = x / l;
        a.q[k + 1] = b.q[k + 1] = y / l;
        a.q[k + 2] = b.q[k + 2] = z / l;
      }
  }
  /* -------- cils du haut : un trait net et effilé, posé au bord de la paupière */
  _cils(o, h, b) {
    const n = this.cil[o.s > 0 ? 0 : 1],
      { fo: f, ec } = this,
      s = o.s,
      NU = 49,
      p = n.p,
      ep = f.cil * (this.c.cils ?? 1),
      aile = this.c.aile || 0,
      ci = Math.cos(f.inc),
      si = Math.sin(f.inc),
      H = lim(h, 0, 1.1),
      o1 = ss(0, 0.35, H),
      bord = (x) => {
        const v = bords(f, x, h, b)[0];
        return [x * f.w, v];
      };
    /* la ligne : le bord de la paupière, puis l'aile qui file vers la tempe */
    const C = [],
      xa = aile ? 0.7 : 1,
      A = bord(xa),
      K = bord(xa - 0.05),
      F = [f.w * 1.02 + 0.0058 * aile, mix(-0.0022, f.hu * 0.3 + 0.0016 * aile, o1)];
    for (let i = 0; i < NU; i++) {
      const t = i / (NU - 1);
      if (!aile) {
        C.push(bord(-Math.cos(Math.PI * t)));
        continue;
      }
      const tc = 0.8;
      if (t <= tc) {
        const a0 = (Math.PI * (t / tc) * Math.acos(-xa)) / Math.PI;
        C.push(bord(-Math.cos(a0)));
      } else {
        const q = (t - tc) / (1 - tc),
          u = 1 - q,
          tx = A[0] - K[0],
          ty = A[1] - K[1],
          tl = Math.hypot(tx, ty) || 1,
          lf = Math.hypot(F[0] - A[0], F[1] - A[1]) * 0.45,
          kx = A[0] + (tx / tl) * lf,
          ky = A[1] + (ty / tl) * lf;
        C.push([u * u * A[0] + 2 * u * q * kx + q * q * F[0], u * u * A[1] + 2 * u * q * ky + q * q * F[1]]);
      }
    }
    const c = mix(0.88, REGL.c[4], o1);
    for (let i = 0; i < NU; i++) {
      const t = i / (NU - 1),
        a = C[Math.max(0, i - 1)],
        d = C[Math.min(NU - 1, i + 1)],
        tx = d[0] - a[0],
        ty = d[1] - a[1],
        tl = Math.hypot(tx, ty) || 1,
        e =
          (ep + 0.0008) *
            REGL.c[3] *
            Math.pow(ss(-0.02, REGL.c[0], t), REGL.c[2]) *
            (aile
              ? Math.pow(Math.max(0, 1 - ss(0.62, 1.04, t)), 0.8)
              : Math.pow(ss(1.01, 1.01 - REGL.c[1], t), REGL.c[2])) *
            mix(0.52, 1, o1) +
          0.0002;
      for (let j = 0; j < 4; j++) {
        const g = (j / 3 - c) * e,
          U = C[i][0] - (ty / tl) * g,
          V = C[i][1] + (tx / tl) * g,
          ox = ci * U - si * V,
          oy = si * U + ci * V + (f.oy || 0),
          zb = ballZ(ox, oy),
          X = s * (ec + ox),
          z = smax(zb + 0.0021, this.R.z(X, oy) - 0.0004, 0.0006) + 0.0007 + 0.0018 * Math.min(1, b) * (1 - 0.6 * o1),
          q = this.Fw(X, oy, z),
          k = (j * NU + i) * 3;
        p[k] = q[0];
        p[k + 1] = q[1];
        p[k + 2] = q[2];
        n.aLev[(j * NU + i) * 2] = j / 3;
        n.aLev[(j * NU + i) * 2 + 1] = t;
      }
    }
    n.g.attributes.aLev.needsUpdate = true;
    n.normales();
    n.maj();
  }
}

/* ========================================================================= globes, dents, langue, sourcils */
const globe0 = `varying vec2 vPl;varying vec3 vTu,vTv;uniform vec4 uF,uG;uniform vec2 uK;uniform vec3 uIris,uBlanc;uniform vec2 uReg,uHB;uniform float uCote,uRi,uDil;float eclat=0.;`;
const globeFrag = `{float ci=cos(uG.x),si=sin(uG.x);vec2 v0=vPl-vec2(0.,uK.y),p=vec2(ci*v0.x+si*v0.y,-si*v0.x+ci*v0.y);float x=clamp(p.x/uF.x,-1.1,1.1),ax=min(abs(x),1.),kr=mix(uF.w,uG.w,step(0.,x)),m=max(0.,1.-x*x);
 float H=uF.y*pow(max(0.,1.-pow(ax,uG.y)),kr),B0=-uF.z*pow(max(0.,1.-pow(ax,uG.z)),uK.x),bas=B0*(1.-.60*min(1.,uHB.y))+max(0.,uHB.y-.75)*.0150*m;bas+=(1.-min(1.,uHB.x))*max(0.,1.-uHB.y)*(-B0)*.22;float haut=uHB.x<=1.?mix(bas,H,max(0.,uHB.x)):H*(1.+(uHB.x-1.)*.55);
 /* iris et pupille un peu plus hauts que larges, tournés vers celui qui regarde */vec2 q=vec2((vPl.x+.0027)*uCote-uReg.x,vPl.y-.0012-uReg.y);float px=max(fwidth(q.x),fwidth(q.y)),aa=px*.75+.00022;vec2 qi=vec2(q.x*1.145,q.y+.0003);float d=length(qi),dp=length(vec2(q.x*1.11,q.y-.0005));
 float sous=haut-p.y,omb=smoothstep(-.0010,.0085,sous),coin=smoothstep(1.06,.60,ax);
 vec3 bl=uBlanc*mix(vec3(.70,.62,.58),vec3(1.),omb)*mix(vec3(.90,.84,.80),vec3(1.),coin);
 bl*=mix(vec3(.62,.50,.42),vec3(1.),smoothstep(-.0002,.0011,p.y-bas));float ir=smoothstep(uRi+aa,uRi-aa,d),pu=smoothstep(.00885*uDil+aa*1.2,.00885*uDil-aa*1.2,dp);
 vec3 cc=uIris*mix(.34,.90,smoothstep(.75,-.75,q.y/uRi));cc*=mix(1.,.30,smoothstep(uRi*.90-aa,uRi*.955+aa*.5,d));cc*=mix(.55,1.,smoothstep(-.0010,.0060,sous));cc=mix(cc,vec3(.0062,.0052,.0036),pu);
 vec3 co=mix(bl,cc,ir);
 vec3 E=normalize(vVue),h1=normalize(normalize(vec3(.34,.60,.80))+E),u=normalize(vTu),v=normalize(vTv);
 /* le reflet reste du côté de la lumière quand la tête tourne */vec2 a1=vec2(clamp(dot(h1,u)*.040,-.0082,.0082),clamp(dot(h1,v)*.0200,-.0074,.0076));
 float vis=smoothstep(.0,.0012,sous)*smoothstep(.0,.0010,p.y-bas)*smoothstep(.0045,.0085,haut-bas);vec2 qe=q-a1;eclat=smoothstep(.0036+aa,.0036-aa,length(vec2(qe.x*1.16,qe.y)))*vis*ir;
 diffuseColor.rgb=co;}`;
export const matGlobe = () => {
  const u = {
    uF: { value: new T.Vector4() },
    uG: { value: new T.Vector4() },
    uK: { value: new T.Vector2(0.52, 0) },
    uIris: { value: new T.Color('#6a4130') },
    uBlanc: { value: new T.Color('#fbeddb') },
    uReg: { value: new T.Vector2() },
    uHB: { value: new T.Vector2(0.9, 0) },
    uCote: { value: 1 },
    uRi: { value: 0.016 },
    uDil: { value: 1 },
  };
  const m = mat({
    c: '#ffffff',
    cl: 'neutre',
    g: 0.62,
    cle: 'globe',
    u,
    vtx0: 'attribute vec3 aRepos;varying vec2 vPl;varying vec3 vTu,vTv;',
    vtx: 'vPl=aRepos.xy;vTu=normalize(normalMatrix*vec3(1.,0.,0.));vTv=normalize(normalMatrix*vec3(0.,1.,0.));',
    frag0: globe0,
    frag: globeFrag,
    fin: 'outgoingLight=mix(outgoingLight,vec3(.760,.700,.590),min(1.,eclat));',
  });
  m.userData.u = u;
  return m;
};
const cree = (V) => {
  /* un sourcil : un coussin lisse, suivi au millimètre */
  const itp = (L, x) => {
    const n = L.length;
    if (x <= L[0][0]) return L[0][1];
    if (x >= L[n - 1][0]) return L[n - 1][1];
    let i = 1;
    while (L[i][0] < x) i++;
    const a = L[Math.max(0, i - 2)],
      b = L[i - 1],
      c = L[i],
      d = L[Math.min(n - 1, i + 1)],
      t = (x - b[0]) / (c[0] - b[0]),
      w = c[0] - b[0],
      m0 = ((c[1] - a[1]) / (c[0] - a[0] || 1)) * w,
      m1 = ((d[1] - b[1]) / (d[0] - b[0] || 1)) * w,
      t2 = t * t,
      t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * b[1] + (t3 - 2 * t2 + t) * m0 + (3 * t2 - 2 * t3) * c[1] + (t3 - t2) * m1;
  };
  const poilSourcil = (f, u, a, t0, R, e) => {
    const s = e.s,
      cap = (q, L, p) => (q >= L ? 1 : Math.pow(Math.max(0, 1 - Math.pow(1 - q / L, p)), 1 / p)),
      t = 0.5 - 0.5 * Math.cos(t0 * Math.PI),
      rg = e.rogne || 0,
      X0 = f.x0 + rg + (f.x1 - f.x0 - rg * 1.6) * t,
      k = Math.max(0, (t - 0.42) / 0.58),
      int = Math.pow(1 - t, 1.6),
      ext = ss(0.15, 0.75, t),
      M = 0.001;
    const yc =
        itp(f.c, X0) * M +
        u.soh * (0.004 + 0.0072 * ext - 0.002 * k * k) +
        u.soi * (0.01 * int - 0.0016 * ext) -
        u.sof * (0.0088 * int + 0.0012),
      dx = e.ec - 0.0487 - u.sof * 0.0046 * int;
    const pente = (itp(f.c, X0 + 0.6) - itp(f.c, X0 - 0.6)) / 1.2,
      co = 1 / Math.hypot(1, pente),
      bout = cap(X0 - f.x0 - rg, f.a, 2.7) * cap(f.x1 - rg * 0.6 - X0, f.b, 2.2),
      h = itp(f.h, X0) * (e.plat ?? 1) * M * bout * (1 + 0.1 * u.sof * int),
      d =
        f.d *
        (e.mince ?? 1) *
        0.62 *
        M *
        Math.pow(bout, 0.7) *
        (0.72 + (0.28 * h) / (itp(f.h, f.x0 + (f.x1 - f.x0) * 0.3) * M)),
      an = a * Math.PI * 2,
      c = Math.cos(an),
      n_ = Math.sin(an),
      pw = 0.74;
    const v = Math.sign(c) * Math.pow(Math.abs(c), pw) * h,
      Z = Math.sign(n_) * Math.pow(Math.abs(n_), pw) * d,
      x = s * (X0 * M + dx - v * pente * co),
      y = yc + v * co,
      n = R.n(x, y, 0.004),
      b = 0.0002,
      U = (t * 2 - 1) * 0.035,
      al = mix(0.95, 0.16, ss(0, 0.75, t)),
      /* le coussin a une épaisseur : on recule son axe pour que le contour vu de face reste celui du dessin */ px =
        x - n.x * d * 0.8,
      py = y - n.y * d * 0.8;
    return [
      px + n.x * (Z + b),
      py + n.y * (Z + b),
      R.z(px, py) + n.z * (Z + b),
      v * Math.cos(al) - U * Math.sin(al),
      t,
      /* sens du poil : dressé côté nez, couché vers la tempe ; distance au contour */ v -
        (f.x1 - f.x0) * M * (1.3 * t - 1.05 * t * t + 0.3 * t * t * t),
      (X0 - f.x0) * M + v * 0.4,
      (1 - Math.abs(c)) * h * 1.5 + 0.00035,
    ];
  };
  /* un poil de sourcil : planté en (t le long, c en travers de -1 à 1) ; droit côté nez, puis couché vers la tempe ; ceux du haut et du bas se rejoignent sur l'arête */
  const NTS = 5,
    brinsSourcil = (f, R, e, n, F) => {
      const h = Br.hasard(e.s > 0 ? 41 : 42),
        P = new Float32Array(n * NTS * 3),
        W = new Uint8Array(n),
        H = new Uint8Array(n),
        rac = new Float32Array(n * 3),
        nor = new Float32Array(n * 3),
        par = [],
        L = f.x1 - f.x0,
        Z = { soh: 0, soi: 0, sof: 0 };
      let m = 0;
      /* la ligne du sourcil continue tout droit après son bout : les derniers poils filent vers la tempe au lieu de remonter */ const x1 =
          f.x1 - 1.2,
        p1 = (itp(f.c, x1) - itp(f.c, x1 - 1.2)) / 1.2,
        ligne = (X) => (X <= x1 ? itp(f.c, X) : itp(f.c, x1) + (X - x1) * p1);
      const lieu = (X0, v, lib) => {
        const M = 0.001,
          y = ligne(X0) * M + v,
          x = e.s * (X0 * M + (e.ec - 0.0487)),
          N = R.n(x, y, 0.004);
        return [x + N.x * lib, y + N.y * lib, R.z(x, y) + N.z * lib, N];
      };
      const cap = (q, L, p) => (q >= L ? 1 : q <= 0 ? 0 : Math.pow(Math.max(0, 1 - Math.pow(1 - q / L, p)), 1 / p)),
        ep = (X) => itp(f.h, X) * 0.001 * cap(X - f.x0, f.a * 1.15, 2.4) * cap(f.x1 - X, f.b * 1.1, 2);
      for (let k = 0; k < n; k++) {
        let X,
          c,
          g = 0;
        do {
          const u = h();
          X = f.x0 + L * (-0.005 + 0.985 * (u < 0.1 ? h() * 0.12 : h()));
          c = h() * 2 - 1;
          g++;
        } while (g < 40 && h() > ep(X) / (itp(f.h, f.x0 + L * 0.35) * 0.001) + 0.1);
        const t = (X - f.x0) / L,
          H0 = ep(Math.max(f.x0 + 0.8, X)),
          r = () => h() - 0.5;
        /* direction : (vers la tempe, vers le haut), qui tourne le long du poil */ const deb = ss(0.42, 0.0, t),
          haut = mix(0.42, 1.25, deb) - c * mix(0.62, 0.3, deb) - 0.1 * ss(0.6, 1, t),
          l = (mix(5.6, 6.8, ss(0, 0.35, t)) - 1.6 * ss(0.72, 1, t)) * (0.78 + 0.44 * h()),
          dev = r() * 0.34;
        let x = X,
          v = c * H0 * 0.96 * (1 - 0.8 * ss(0.76, 0.97, t));
        /* au bout, les poils se rassemblent en pointe */ const v0 = v,
          lo = rac.length;
        let a = Math.atan2(haut, mix(1, 0.42, deb * deb)) + dev;
        for (let j = 0; j < NTS; j++) {
          const q = j / (NTS - 1),
            li =
              (0.0004 +
                0.0011 * Math.sin(Math.PI * Math.min(1, 0.15 + q * 0.75)) * (0.7 + 0.6 * (((k * 7919) % 97) / 97))) *
                (j ? 1 : 0) -
              (j ? 0 : 0.0003),
            p = lieu(x, v, li + f.d * 0.00016),
            w = F(p[0], p[1], p[2]),
            o = (k * NTS + j) * 3;
          P[o] = w[0];
          P[o + 1] = w[1];
          P[o + 2] = w[2];
          if (!j) {
            rac[k * 3] = w[0];
            rac[k * 3 + 1] = w[1];
            rac[k * 3 + 2] = w[2];
            nor[k * 3] = p[3].x;
            nor[k * 3 + 1] = p[3].y;
            nor[k * 3 + 2] = p[3].z;
          }
          const pe = (ligne(x + 0.6) - ligne(x - 0.6)) / 1.2,
            an = a + Math.atan(pe) * 1,
            s_ = l / (NTS - 1);
          x += Math.cos(an) * s_;
          v += (Math.sin(an) * s_ - pe * Math.cos(an) * s_) * 0.001;
          /* le poil se couche vers l'arête */ const bo = H0 * 0.8 + 0.0016 * ss(0.72, 0.95, t);
          a += (-c * 0.55 - (v > bo ? 0.9 : 0) + (v < -bo ? 0.7 : 0) - a * 0.55) * 0.3;
        }
        W[k] = ((0.26 + 0.17 * h()) * (1 - 0.25 * ss(0.6, 1, t)) * 1e-3) / Br.LB;
        H[k] = h() * 255;
        par.push([Math.max(0.001, Math.min(0.999, t)), c]);
        m++;
      }
      return { n, nt: NTS, P, W, H, rac, nor, par };
    };
  V.prototype.sourcils = function (forme) {
    const f = SOURCILS[forme];
    if (this.so)
      for (const n of this.so) {
        this.g.remove(n.m);
        n.g.dispose();
        if (n.pm) {
          this.g.remove(n.pm);
          n.pm.geometry.dispose();
          n.po.fini();
        }
      }
    this.so = [];
    if (!f) return;
    for (const s of [1, -1]) {
      const n = new Nappe(23, 61, s < 0, { aMeche: 2, aFil: 4 }, 1);
      n.s = s;
      const e = { s, ec: this.ec, ...(this.av.leger ? {} : { mince: 0.4, plat: 0.76, rogne: 2.2 }) },
        Z = { soh: 0, soi: 0, sof: 0 },
        calc = (u) => {
          const a = new Float32Array(n.n * 3);
          for (let j = 0; j < 61; j++)
            for (let i = 0; i < 23; i++) {
              const q = poilSourcil(f, u, i / 22, j / 60, this.R, e),
                w = this.Fw(q[0], q[1], q[2]),
                k = j * 23 + i;
              a[k * 3] = w[0];
              a[k * 3 + 1] = w[1];
              a[k * 3 + 2] = w[2];
              if (u === Z) {
                n.aMeche[k * 2] = q[3];
                n.aMeche[k * 2 + 1] = q[4];
                n.aFil[k * 4] = q[5] * 1000 + 50;
                n.aFil[k * 4 + 1] = q[6] * 1000 + 90;
                n.aFil[k * 4 + 2] = q[7] * 1000;
                n.aFil[k * 4 + 3] = 2;
              }
            }
          return a;
        };
      n.b0 = calc(Z);
      n.r.set(n.b0);
      n.bk = ['soh', 'soi', 'sof'].map((m) => {
        const a = calc({ ...Z, [m]: 1 });
        for (let k = 0; k < a.length; k++) a[k] -= n.b0[k];
        return [m + (s > 0 ? 'G' : 'D'), a];
      });
      n.m = new T.Mesh(n.g, this.av.M.sourcil);
      n.m.frustumCulled = false;
      this.g.add(n.m);
      this.so.push(n);
      if (!this.av.leger) {
        const C = brinsSourcil(f, this.R, e, f.n || 560, this.Fw),
          Rc = new Br.Racines([C]),
          F = Br.forme(Br.tisse([C], null, { maille: 0.0028, opacite: 0.8 }).formes[0]),
          ma = s > 0 ? this.av.M.brinsS : this.av.M.brinsS2,
          u = ma.userData.B;
        Rc.repos();
        n.po = Rc;
        const e0 = { s, ec: this.ec };
        n.pk = ['soh', 'soi', 'sof'].map((m) => {
          const a = new Float32Array(C.n * 3);
          C.par.forEach(([t, c], k) => {
            const t0 = Math.acos(Math.max(-1, Math.min(1, 1 - 2 * t))) / Math.PI,
              an = Math.acos(Math.sign(c) * Math.pow(Math.abs(c), 1 / 0.74)) / (Math.PI * 2),
              p = poilSourcil(f, Z, an, t0, this.R, e0),
              q = poilSourcil(f, { ...Z, [m]: 1 }, an, t0, this.R, e0),
              A = this.Fw(p[0], p[1], p[2]),
              B = this.Fw(q[0], q[1], q[2]);
            for (let i = 0; i < 3; i++) a[k * 3 + i] = B[i] - A[i];
          });
          return [m + (s > 0 ? 'G' : 'D'), a];
        });
        n.pm = new T.Mesh(F, ma);
        n.pm.frustumCulled = false;
        n.pm.onBeforeRender = (r, _, cam) => {
          Br.avant.call(n.pm, r, _, cam);
          Rc.suit();
          u.uDep.value = Rc.tex;
          u.uSer.value.set(NTS * 2, 0, Rc.h);
          u.uDg.value = 0;
        };
        this.g.add(n.pm);
      }
    }
  };
  V.prototype._soMaj = function (w) {
    for (const n of this.so || []) {
      const p = n.p;
      p.set(n.b0);
      for (const [m, a] of n.bk) {
        const v = w[m];
        if (v) for (let i = 0; i < p.length; i++) p[i] += a[i] * v;
      }
      n.normales();
      n.maj();
      if (n.po) {
        const A = n.po.geometry.attributes.position,
          q = A.array;
        q.set(n.po.r);
        for (const [m, a] of n.pk) {
          const v = w[m];
          if (v) for (let i = 0; i < q.length; i++) q[i] += a[i] * v;
        }
        A.needsUpdate = true;
      }
    }
  };
  /* les globes */
  V.prototype.globes = function (c, iris) {
    if (!this.gl)
      this.gl = [1, -1].map((s) => {
        const n = new Nappe(25, 19, s < 0);
        n.s = s;
        n.mat = matGlobe();
        n.m = new T.Mesh(n.g, n.mat);
        n.m.frustumCulled = false;
        this.g.add(n.m);
        return n;
      });
    const f = this.fo;
    for (const n of this.gl) {
      const W = f.w * 1.1,
        oy = f.oy || 0,
        h1 = f.hu * 1.3 + oy,
        h0 = -f.hl * 1.35 + oy;
      for (let j = 0; j < 19; j++)
        for (let i = 0; i < 25; i++) {
          const a = mix(-W, W, i / 24),
            b = mix(h0, h1, j / 18),
            k = (j * 25 + i) * 3,
            z = Math.max(ballZ(a, b), 0.09),
            q = this.Fw(n.s * (this.ec + a), b, z);
          n.p[k] = q[0];
          n.p[k + 1] = q[1];
          n.p[k + 2] = q[2];
          n.r[k] = a;
          n.r[k + 1] = b;
          n.r[k + 2] = z;
        }
      n.normales();
      n.maj();
      n.g.attributes.aRepos.needsUpdate = true;
      const u = n.mat.userData.u;
      u.uF.value.set(f.w, f.hu, f.hl, f.ki);
      u.uG.value.set(f.inc, f.pu, f.pl, f.ke);
      u.uK.value.set(f.kb ?? 0.52, f.oy || 0);
      u.uIris.value.set(iris);
      u.uCote.value = n.s;
    }
  };
  /* les dents : une bande blanche toute simple ; la langue : un petit coussin */
  V.prototype.dents = function () {
    if (!this.dh) {
      this.dh = new Nappe(33, 9, 0);
      this.db = new Nappe(33, 9, 0);
      this.la = new Nappe(25, 13, 0);
      this.fd = new Nappe(17, 13, 0);
      for (const [n, m] of [
        [this.dh, 'dent'],
        [this.db, 'dent'],
        [this.la, 'langue'],
        [this.fd, 'fond'],
      ]) {
        n.m = new T.Mesh(n.g, this.av.M[m]);
        n.m.frustumCulled = false;
        this.g.add(n.m);
      }
    }
    const B = this.B,
      arc = (x) => 0.129 - 6.4 * x * x - 1100 * x * x * x * x;
    const bande = (n, haut) => {
      const L = haut ? 0.0385 : 0.027,
        h = haut ? 0.0112 : 0.0085;
      for (let j = 0; j < 9; j++)
        for (let i = 0; i < 33; i++) {
          const t = (i / 32) * 2 - 1,
            x = L * Math.sign(t) * Math.pow(Math.abs(t), 0.9),
            v = j / 8,
            ro = Math.pow(Math.abs(x / L), 5),
            y0 = haut ? B.y - 0.005 + 4.2 * x * x : B.y - 0.0088 + 3.0 * x * x,
            Y = haut ? y0 + v * h + ro * 0.0068 * (1 - v) : y0 - (1 - v) * h - ro * 0.003 * v,
            Z = arc(x) - (haut ? 0 : 0.003) - 0.0016 * Math.pow(Math.abs(v * 2 - 1), 4) - (haut ? v : 1 - v) * 0.0012,
            k = (j * 33 + i) * 3,
            q = this.Fw(x, Y, Z);
          n.p[k] = q[0];
          n.p[k + 1] = q[1];
          n.p[k + 2] = q[2];
          const ao = mix(1, 0.3, ss(0.5, 1, Math.abs(x) / L)) * (haut ? mix(1, 0.72, ss(0.45, 1, v)) : 0.8);
          n.oc[k] = n.oc[k + 1] = n.oc[k + 2] = ao;
        }
      n.normales();
      n.maj();
      n.g.attributes.oc.needsUpdate = true;
    };
    bande(this.dh, 1);
    bande(this.db, 0);
    {
      const n = this.fd;
      for (let j = 0; j < 13; j++)
        for (let i = 0; i < 17; i++) {
          const a = i / 8 - 1,
            v = j / 6 - 1,
            k = (j * 17 + i) * 3,
            l =
              v > 0
                ? Math.pow(Math.max(0, 1 - Math.pow(v, 4) * 0.95), 0.25)
                : Math.pow(Math.max(0, 1 - v * v * 0.97), 0.5),
            q = this.Fw(a * 0.055 * l, B.y - 0.012 + v * 0.04, 0.09 + 0.006 * a * a);
          n.p[k] = q[0];
          n.p[k + 1] = q[1];
          n.p[k + 2] = q[2];
        }
      n.normales();
      n.maj();
    }
    const n = this.la;
    for (let j = 0; j < 13; j++)
      for (let i = 0; i < 25; i++) {
        const a = i / 12 - 1,
          t = j / 12,
          l = Math.sqrt(Math.max(0, 1 - Math.pow(Math.max(0, 1 - t * 2), 2.4))),
          X = a * 0.0215 * l,
          Z = 0.1235 - t * 0.05 - 6 * X * X,
          Y = B.y - 0.0112 + 0.0062 * Math.pow(l, 0.8) * (1 - Math.pow(Math.abs(a), 2.6)) + t * 0.005,
          k = (j * 25 + i) * 3,
          q = this.Fw(X, Y, Z);
        n.p[k] = q[0];
        n.p[k + 1] = q[1];
        n.p[k + 2] = q[2];
        const ao = mix(1, 0.25, ss(0.1, 0.8, t));
        n.oc[k] = n.oc[k + 1] = n.oc[k + 2] = ao;
      }
    n.inv = -1;
    n.normales();
    let up = 0;
    for (let k = 1; k < n.q.length; k += 3) up += n.q[k];
    if (up < 0) for (let k = 0; k < n.q.length; k++) n.q[k] *= -1;
    n.maj();
    n.g.attributes.oc.needsUpdate = true;
  };
  V.prototype.suite = function (w, E, tout) {
    if (tout) {
      this._soMaj(w);
      /* les pommettes poussent un peu les lunettes */ {
        const L = lim((w.souG + w.souD) * 0.3 + (w.jouG + w.jouD) * 0.35, 0, 1.2);
        for (const m of this.av.port.lunettes || []) m.position.set(0, 0.0026 * L, 0.0048 * L);
      }
      if (this.db) {
        const c = [0, 0, 0];
        champ('jaw', 0, this.B.y - 0.012, 0.128, -1, this.B, c);
        const vu = w.jaw > 0.02 || w.lab > 0.05 || w.lev > 0.05;
        for (const n of [this.db, this.la]) {
          n.m.position.set(0, c[1] * w.jaw * 0.96 - 0.0015 * w.lab, c[2] * w.jaw);
          n.m.visible = vu;
        }
        this.dh.m.visible = this.fd.m.visible = vu;
      }
    }
    for (const n of this.gl || []) {
      const G = n.s > 0 ? 'G' : 'D',
        u = n.mat.userData.u;
      u.uReg.value.set(E.gx, E.gy);
      u.uHB.value.set(
        E['h' + G] + E.gy * 28,
        lim(E['b' + G] + w['sou' + G] * 0.24 + w['jou' + G] * 0.28 - E.gy * 10, 0, 1.6),
      );
      u.uDil.value = E.dil;
    }
  };
};
cree(Visage);
