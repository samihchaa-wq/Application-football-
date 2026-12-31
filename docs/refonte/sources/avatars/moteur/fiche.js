/* La fiche d'un joueur léger : tout ce qui sort de cuis(), rangé serré (environ 45 Ko), pour être gardé puis relu par n'importe quel téléphone sans rien recalculer. */
import * as T from 'three';
/* ---------- rangements : un nombre après l'autre se ressemblent, on garde les écarts */
const zig = (d) => (d & 32768 ? ~(d << 1) & 65535 : (d << 1) & 65535),
  zag = (z) => (z & 1 ? ~(z >>> 1) : z >>> 1);
const plans = (Q, n, k) => {
    const o = new Uint8Array(n * k * 2);
    for (let c = 0; c < k; c++) {
      let p = 0;
      for (let i = 0; i < n; i++) {
        const v = Q[i * k + c],
          d = zig((v - p) & 65535);
        p = v;
        o[c * 2 * n + i] = d & 255;
        o[(c * 2 + 1) * n + i] = d >> 8;
      }
    }
    return o;
  },
  unplans = (o, n, k) => {
    const Q = new Uint16Array(n * k);
    for (let c = 0; c < k; c++) {
      let p = 0;
      for (let i = 0; i < n; i++) {
        p = (p + zag(o[c * 2 * n + i] | (o[(c * 2 + 1) * n + i] << 8))) & 65535;
        Q[i * k + c] = p;
      }
    }
    return Q;
  };
const col = (Q, n, k, e) => {
    const o = new Uint8Array(n * k);
    for (let c = 0; c < k; c++) {
      let p = 0;
      for (let i = 0; i < n; i++) {
        const v = Q[i * k + c] & 255;
        o[c * n + i] = e ? (v - p) & 255 : v;
        p = v;
      }
    }
    return o;
  },
  uncol = (o, n, k, e) => {
    const Q = new Uint8Array(n * k);
    for (let c = 0; c < k; c++) {
      let p = 0;
      for (let i = 0; i < n; i++) {
        const v = e ? (o[c * n + i] + p) & 255 : o[c * n + i];
        Q[i * k + c] = v;
        p = v;
      }
    }
    return Q;
  };
const oct = (x, y, z) => {
    const l = Math.abs(x) + Math.abs(y) + Math.abs(z) || 1;
    let a = x / l,
      b = y / l;
    if (z < 0) {
      const t = (1 - Math.abs(b)) * (a < 0 ? -1 : 1);
      b = (1 - Math.abs(a)) * (b < 0 ? -1 : 1);
      a = t;
    }
    return [Math.round(a * 127), Math.round(b * 127)];
  },
  unoct = (a, b, o, k, s) => {
    a = ((a << 24) >> 24) / 127;
    b = ((b << 24) >> 24) / 127;
    let z = 1 - Math.abs(a) - Math.abs(b),
      x = a,
      y = b;
    if (z < 0) {
      x = (1 - Math.abs(b)) * (a < 0 ? -1 : 1);
      y = (1 - Math.abs(a)) * (b < 0 ? -1 : 1);
    }
    const l = Math.hypot(x, y, z) || 1;
    o[k] = (x / l) * s;
    o[k + 1] = (y / l) * s;
    o[k + 2] = (z / l) * s;
  };
const bornes = (P) => {
    const lo = [9, 9, 9],
      hi = [-9, -9, -9];
    for (let i = 0; i < P.length; i++) {
      const c = i % 3;
      if (P[i] < lo[c]) lo[c] = P[i];
      if (P[i] > hi[c]) hi[c] = P[i];
    }
    return [lo, hi];
  },
  q16 = (P, lo, hi) =>
    Uint16Array.from(P, (v, i) => Math.round(((v - lo[i % 3]) / (hi[i % 3] - lo[i % 3] || 1)) * 65535)),
  u16 = (Q, lo, hi) => Float32Array.from(Q, (v, i) => lo[i % 3] + (v / 65535) * (hi[i % 3] - lo[i % 3]));
const nor = (N, n, k) => {
  const o = new Int8Array(n * 2);
  for (let i = 0; i < n; i++) {
    const a = oct(N[i * k], N[i * k + 1], N[i * k + 2]);
    o[i * 2] = a[0];
    o[i * 2 + 1] = a[1];
  }
  return o;
};
/* ---------- ranger. ecrit(octets) rend la place du bloc */
export function plie(q, ecrit) {
  const t = q.tete,
    [lo, hi] = bornes(t.P),
    U = new Uint16Array(t.n * 2),
    W = new Uint8Array(t.n * 2);
  for (let i = 0; i < t.n; i++) {
    for (let c = 0; c < 2; c++) {
      U[i * 2 + c] = Math.round(((t.U[i * 2 + c] + 0.5) / 2.5) * 65535);
      W[i * 2 + c] = t.SI[i * 4 + 1] || !c ? Math.round(t.SW[i * 4 + c] * 255) : 0;
    }
  }
  const F = {
    tete: {
      n: t.n,
      ni: t.I.length,
      lo,
      hi,
      P: ecrit(plans(q16(t.P, lo, hi), t.n, 3)),
      N: ecrit(col(nor(t.N, t.n, 3), t.n, 2, 1)),
      U: ecrit(plans(U, t.n, 2)),
      W: ecrit(col(W, t.n, 2, 1)),
      I: ecrit(plans(t.I, t.I.length, 1)),
      si: Array.from(t.SI.slice(0, 3)),
    },
  };
  for (const k of ['corps', 'ton', 'peau', 'rose', 'chev', 'chevR', 'barbe', 'lun', 'tenue']) F[k] = q[k];
  F.objets = q.objets.map(([g, z]) => {
    const P = g.attributes.position.array,
      n = P.length / 3,
      [lo, hi] = bornes(P),
      I = Uint16Array.from(g.index.array);
    return {
      z,
      n,
      ni: I.length,
      lo,
      hi,
      P: ecrit(plans(q16(P, lo, hi), n, 3)),
      N: ecrit(col(nor(g.attributes.normal.array, n, 3), n, 2, 1)),
      I: ecrit(plans(I, I.length, 1)),
    };
  });
  const b = q.poils;
  if (b) {
    const { n, nt } = b,
      R = new Float32Array(n * 3);
    let e = 0;
    for (let i = 0; i < n; i++)
      for (let j = 0; j < nt; j++)
        for (let c = 0; c < 3; c++) {
          const v = b.p[(i * nt + j) * 6 + c];
          if (!j) R[i * 3 + c] = v;
          else e = Math.max(e, Math.abs(v - b.p[(i * nt + j - 1) * 6 + c]));
        }
    const [lo, hi] = bornes(R),
      pas = (e * 1.02) / 127,
      Q = q16(R, lo, hi),
      R2 = u16(Q, lo, hi),
      D = new Int8Array(n * (nt - 1) * 3),
      m = n * nt,
      NN = new Int8Array(m * 2),
      V = new Uint8Array(m * 3),
      X = new Uint8Array(m),
      S = new Uint8Array(n * 3);
    for (let i = 0; i < n; i++) {
      const p = [R2[i * 3], R2[i * 3 + 1], R2[i * 3 + 2]];
      for (let j = 0; j < nt; j++) {
        const k = i * nt + j,
          v = k * 8;
        if (j)
          for (let c = 0; c < 3; c++) {
            const d = Math.max(-127, Math.min(127, Math.round((b.p[k * 6 + c] - p[c]) / pas)));
            D[(i * (nt - 1) + j - 1) * 3 + c] = d;
            p[c] += d * pas;
          }
        const o = oct(b.no[v], b.no[v + 1], b.no[v + 2]);
        NN[k * 2] = o[0];
        NN[k * 2 + 1] = o[1];
        const w = [b.vi[v], b.vi[v + 1], b.vi[v + 2], b.vi[v + 3], b.vj[v], b.vj[v + 1]].map((x) => Math.round(x / 17));
        V[k * 3] = (w[0] << 4) | w[1];
        V[k * 3 + 1] = (w[2] << 4) | w[3];
        V[k * 3 + 2] = (w[4] << 4) | w[5];
        X[k] = b.vj[v + 2];
      }
      S[i * 3] = b.vj[i * nt * 8 + 3];
      S[i * 3 + 1] = b.la[i * nt * 8];
      S[i * 3 + 2] = b.la[i * nt * 8 + 1];
    }
    F.poils = {
      n,
      nt,
      l: b.l,
      f: b.f,
      gros: b.gros,
      lo,
      hi,
      pas,
      R: ecrit(plans(Q, n, 3)),
      D: ecrit(col(D, n * (nt - 1), 3)),
      N: ecrit(col(NN, m, 2)),
      V: ecrit(col(V, m, 3)),
      X: ecrit(col(X, n, nt).length === m ? col(X, n, nt) : X),
      S: ecrit(col(S, n, 3)),
    };
  }
  return F;
}
/* ---------- relire. lit(place) rend les octets ; image : l'image du visage */
export function deplie(F, lit, image) {
  const t = F.tete,
    n = t.n,
    P = u16(unplans(lit(t.P), n, 3), t.lo, t.hi),
    N8 = uncol(lit(t.N), n, 2, 1),
    N = new Float32Array(n * 3),
    Q = unplans(lit(t.U), n, 2),
    U = new Float32Array(n * 2),
    W = uncol(lit(t.W), n, 2, 1),
    SI = new Uint8Array(n * 4),
    SW = new Float32Array(n * 4);
  for (let i = 0; i < n; i++) {
    unoct(N8[i * 2], N8[i * 2 + 1], N, i * 3, 1);
    for (let c = 0; c < 2; c++) U[i * 2 + c] = (Q[i * 2 + c] / 65535) * 2.5 - 0.5;
    for (let c = 0; c < 3; c++) SI[i * 4 + c] = t.si[c];
    const a = W[i * 2] / 255,
      b = W[i * 2 + 1] / 255;
    SW[i * 4] = a;
    SW[i * 4 + 1] = b;
    SW[i * 4 + 2] = Math.max(0, 1 - a - b);
  }
  const q = {
    image,
    tete: { n, P, N, U, SI, SW, I: unplans(lit(t.I), t.ni, 1) },
    objets: F.objets.map((o) => {
      const G = new T.BufferGeometry(),
        N8 = uncol(lit(o.N), o.n, 2, 1),
        N = new Float32Array(o.n * 3);
      for (let i = 0; i < o.n; i++) unoct(N8[i * 2], N8[i * 2 + 1], N, i * 3, 1);
      G.setAttribute('position', new T.BufferAttribute(u16(unplans(lit(o.P), o.n, 3), o.lo, o.hi), 3));
      G.setAttribute('normal', new T.BufferAttribute(N, 3));
      G.setIndex(new T.BufferAttribute(unplans(lit(o.I), o.ni, 1), 1));
      return [G, o.z];
    }),
    poils: null,
  };
  for (const k of ['corps', 'ton', 'peau', 'rose', 'chev', 'chevR', 'barbe', 'lun', 'tenue']) q[k] = F[k];
  const b = F.poils;
  if (b) {
    const { n, nt } = b,
      m = n * nt * 2,
      R = u16(unplans(lit(b.R), n, 3), b.lo, b.hi),
      D = uncol(lit(b.D), n * (nt - 1), 3),
      NN = uncol(lit(b.N), n * nt, 2),
      V = uncol(lit(b.V), n * nt, 3),
      X = uncol(lit(b.X), n, nt),
      S = uncol(lit(b.S), n, 3),
      p = new Float32Array(m * 3),
      no = new Int8Array(m * 4),
      tg = new Int8Array(m * 4),
      vi = new Uint8Array(m * 4),
      vj = new Uint8Array(m * 4),
      la = new Uint8Array(m * 4),
      I = new (m > 65535 ? Uint32Array : Uint16Array)(n * (nt - 1) * 6),
      w = new Float32Array(nt * 3),
      z = [0, 0, 0];
    for (let i = 0; i < n; i++) {
      for (let c = 0; c < 3; c++) w[c] = R[i * 3 + c];
      for (let j = 1; j < nt; j++)
        for (let c = 0; c < 3; c++)
          w[j * 3 + c] = w[j * 3 - 3 + c] + ((D[(i * (nt - 1) + j - 1) * 3 + c] << 24) >> 24) * b.pas;
      for (let j = 0; j < nt; j++) {
        const k = i * nt + j,
          a = Math.max(0, j - 1) * 3,
          d = Math.min(nt - 1, j + 1) * 3,
          x = w[d] - w[a],
          y = w[d + 1] - w[a + 1],
          e = w[d + 2] - w[a + 2],
          l = Math.hypot(x, y, e) || 1;
        unoct(NN[k * 2], NN[k * 2 + 1], z, 0, 127);
        for (let s = 0; s < 2; s++) {
          const v = k * 2 + s,
            v3 = v * 3,
            v4 = v * 4;
          for (let c = 0; c < 3; c++) {
            p[v3 + c] = w[j * 3 + c];
            no[v4 + c] = Math.round(z[c]);
          }
          tg[v4] = (x / l) * 127;
          tg[v4 + 1] = (y / l) * 127;
          tg[v4 + 2] = (e / l) * 127;
          tg[v4 + 3] = s ? 127 : -127;
          const A = V[k * 3],
            B = V[k * 3 + 1],
            C = V[k * 3 + 2];
          vi[v4] = (A >> 4) * 17;
          vi[v4 + 1] = (A & 15) * 17;
          vi[v4 + 2] = (B >> 4) * 17;
          vi[v4 + 3] = (B & 15) * 17;
          vj[v4] = (C >> 4) * 17;
          vj[v4 + 1] = (C & 15) * 17;
          vj[v4 + 2] = X[k];
          vj[v4 + 3] = S[i * 3];
          la[v4] = S[i * 3 + 1];
          la[v4 + 1] = S[i * 3 + 2];
        }
        if (j < nt - 1) {
          const u = k * 2,
            h = (i * (nt - 1) + j) * 6;
          I[h] = u;
          I[h + 1] = u + 1;
          I[h + 2] = u + 2;
          I[h + 3] = u + 1;
          I[h + 4] = u + 3;
          I[h + 5] = u + 2;
        }
      }
    }
    q.poils = { p, no, tg, vi, vj, la, I, n, nt, l: b.l, f: b.f, gros: b.gros };
  }
  return q;
}
/* l'image du visage, à partir des octets d'un fichier image ; sa première ligne est le bas (v = 0) */
export async function imageVisage(u, type = 'image/webp') {
  const b = new Blob([u], { type });
  let i;
  if (self.createImageBitmap) i = await createImageBitmap(b);
  else {
    i = new Image();
    i.src = await new Promise((r) => {
      const f = new FileReader();
      f.onload = () => r(f.result);
      f.readAsDataURL(b);
    });
    await i.decode();
  }
  const t = new T.Texture(i);
  t.flipY = false;
  t.wrapS = T.RepeatWrapping;
  t.minFilter = T.LinearMipmapLinearFilter;
  t.generateMipmaps = true;
  t.needsUpdate = true;
  return t;
}
/* ---------- un seul fichier pour toute une équipe : [taille de l'entête][entête][blocs] ; deux blocs identiques ne sont écrits qu'une fois */
export class Classeur {
  constructor() {
    this.L = [];
    this.o = 0;
    this.m = new Map();
  }
  ecrit = (u) => {
    const b = new Uint8Array(u.buffer, u.byteOffset, u.byteLength);
    let h = 2166136261;
    for (let i = 0; i < b.length; i++) h = Math.imul(h ^ b[i], 16777619);
    const k = h + '/' + b.length,
      L = this.m.get(k) || [];
    for (const [o, v] of L) if (v.every((x, i) => x === b[i])) return [o, b.length];
    const c = b.slice(),
      o = this.o;
    L.push([o, c]);
    this.m.set(k, L);
    this.L.push(c);
    this.o += c.length;
    return [o, c.length];
  };
  fini(F) {
    const e = new TextEncoder().encode(JSON.stringify(F)),
      r = new Uint8Array(4 + e.length + this.o);
    new DataView(r.buffer).setUint32(0, e.length, true);
    r.set(e, 4);
    let p = 4 + e.length;
    for (const b of this.L) {
      r.set(b, p);
      p += b.length;
    }
    return r;
  }
}
export function ouvreClasseur(u) {
  const n = new DataView(u.buffer, u.byteOffset).getUint32(0, true),
    F = JSON.parse(new TextDecoder().decode(u.subarray(4, 4 + n))),
    d = 4 + n;
  return { F, lit: ([o, l]) => u.subarray(d + o, d + o + l) };
}
