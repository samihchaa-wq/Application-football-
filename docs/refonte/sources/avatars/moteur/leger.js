/* Des choix d'un joueur aux volumes et à l'image de son personnage vu en petit. Que du calcul, rien à l'écran : tourne à côté, dans equipier.js.
   Tout est gardé dans l'état d'avant la forme du visage (cuisson/volumes.mjs) ; la forme choisie s'applique ici, la même que sur l'avatar complet. */
import { deforme, transforme } from './forme.js';
import { mesures } from './mesures.js';
import { deroule } from './deroule.js';
import { bande, serre } from './bandeau.js';
import { Peintre } from './peint.js';

const lisse = (a, b, x) => {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
  },
  metres = ({ lo, hi, q }) => {
    const k = lo.length,
      e = lo.map((v, c) => (hi[c] - v) / 65535);
    return Float32Array.from(q, (v, i) => lo[i % k] + v * e[i % k]);
  },
  sens = (a) => Float32Array.from(a, (v) => v / 127),
  colle = (Type, ...L) => {
    const o = new Type(L.reduce((s, a) => s + a.length, 0));
    let d = 0;
    for (const a of L) {
      o.set(a, d);
      d += a.length;
    }
    return o;
  };

export class Fabrique {
  /* D : la pièce « equipe » */
  constructor(D) {
    this.D = D;
    this.T0 = D.os.tete;
    this.os = ['tete', 'cou', 'buste'].map((n) => D.os.noms.indexOf(n));
    this.peintre = new Peintre(D.visage);
    this.tour = metres(D.tete.bandeau);
    this.tetes = {};
    this.vues = new Map();
  }

  /* ce que l'écran garde pour tous les joueurs */
  commun() {
    const { os, lumieres, corps, tete } = this.D;
    return {
      os,
      lumieres,
      relief: { ...tete.relief, z: metres(tete.relief.z) },
      corps: corps.map((p) => {
        const P = metres(p.p);
        return { ...p, p: P, r: p.r ? metres(p.r) : P };
      }),
    };
  }

  /* ---------- la tête et un nez, au repos, avec leur place dans l'image ; gardée d'un joueur à l'autre */
  _tete(k) {
    if (this.tetes[k]) return this.tetes[k];
    const { tete: h } = this.D,
      { rangs, tour: pt } = h.nez,
      m = rangs * pt,
      { p, no } = h.nez;
    let P = colle(Float32Array, metres(h.p), metres({ ...p, q: p.q.subarray(k * m * 3, (k + 1) * m * 3) })),
      N = colle(Float32Array, sens(h.no), sens(no.subarray(k * m * 3, (k + 1) * m * 3)));
    const I = [...h.i];
    for (let j = 0; j < rangs - 1; j++)
      for (let i = 0; i < pt; i++) {
        const a = h.n + j * pt + i,
          b = h.n + j * pt + ((i + 1) % pt);
        I.push(a, a + pt, b, b, a + pt, b + pt);
      }
    /* où tombe chaque point dans l'image, peinte sur un visage ovale */
    const { p: O } = transforme(P, N, deforme({}), new Float32Array(P.length), new Float32Array(N.length)),
      U = [],
      double = new Map();
    for (let v = 0; v < P.length; v += 3) U.push(deroule(O[v], O[v + 1], O[v + 2]));
    /* derrière la tête, un triangle à cheval sur le bord de l'image garde ses points du même côté */
    const n = U.length;
    for (let t = 0; t < I.length; t += 3) {
      const u = Math.max(U[I[t]][0], U[I[t + 1]][0], U[I[t + 2]][0]);
      for (let q = t; q < t + 3; q++) {
        const v = I[q];
        if (u - U[v][0] <= 0.5) continue;
        if (!double.has(v)) {
          double.set(v, U.length);
          U.push([U[v][0] + 1, U[v][1]]);
        }
        I[q] = double.get(v);
      }
    }
    /* le point d'origine de chaque point */
    const d = Uint16Array.from({ length: U.length }, (_, i) => i);
    for (const [v, i] of double) d[i] = v;
    const suit = (a) => Float32Array.from({ length: d.length * 3 }, (_, i) => a[d[(i / 3) | 0] * 3 + (i % 3)]);
    P = suit(P);
    N = suit(N);
    /* la peau du cou suit le cou et le buste ; le nez, la tête seule */
    const SI = new Uint8Array(d.length * 4),
      SW = new Uint8Array(d.length * 4);
    for (let i = 0; i < d.length; i++) {
      const y = P[i * 3 + 1],
        z = P[i * 3 + 2],
        a = d[i] >= h.n ? 1 : lisse(-0.196, -0.13, y + Math.max(0, z + 0.01) * 0.5),
        b = lisse(-0.245, -0.195, y),
        w = [Math.round(a * 255), Math.round((1 - a) * b * 255)];
      SI.set(this.os, i * 4);
      SW.set([w[0], w[1], 255 - w[0] - w[1]], i * 4);
    }
    return (this.tetes[k] = {
      n: d.length,
      seul: h.n,
      d,
      P,
      N,
      U: Float32Array.from(U.flat()),
      SI,
      SW,
      I: Uint16Array.from(I),
    });
  }
  /* la tête d'un joueur. K : la pièce de sa coupe, ou rien */
  tete(c, K) {
    const { D, T0 } = this,
      B = this._tete(D.ordre.nez.indexOf(c.nez)),
      { p, n } = transforme(B.P, B.N, deforme(mesures(c).t), new Float32Array(B.n * 3), new Float32Array(B.n * 3)),
      ba = D.ordre.barbe.indexOf(c.barbe),
      nb = D.ordre.barbe.length * 2,
      f = K && K.fond;
    for (let i = 0; i < B.n; i++) {
      const v = B.d[i];
      let e = 0,
        y = 0;
      if (v < B.seul) {
        /* sous les cheveux, le crâne se retire de trois millimètres */
        if (f && f[0] > 0) {
          const h = B.P[i * 3 + 1] + f[4] * Math.max(0, -B.P[i * 3 + 2] - 0.03);
          e -= (0.003 * lisse(f[1] + (f[2] - f[1]) * 0.7, f[2] + 0.02, h) * D.tete.lis[v]) / 255;
        }
        /* la barbe a une épaisseur : la peau se gonfle d'autant */
        if (ba >= 0) {
          e += D.tete.barbe[v * nb + ba * 2] / 8000;
          y = D.tete.barbe[v * nb + ba * 2 + 1] / 8000;
        }
      }
      for (let q = 0; q < 3; q++) p[i * 3 + q] += n[i * 3 + q] * e + T0[q];
      p[i * 3 + 1] -= y;
    }
    return { n: B.n, P: p, N: n, U: B.U, SI: B.SI, SW: B.SW, I: B.I };
  }

  /* ---------- les cheveux : chaque brin est un ruban, tourné vers l'œil au moment du dessin */
  _brins(K) {
    if (K.lu) return K.lu;
    const { n, nt, lo, hi, pas, rac, d, no, om, lar, lg } = K.brins,
      m = n * nt,
      P = new Float32Array(m * 3),
      N = new Float32Array(m * 3),
      vi = new Uint8Array(m * 4),
      vj = new Uint8Array(m * 4),
      la = new Uint8Array(n),
      /* l'ordre du fichier est celui qui se compresse le mieux ; ici on mélange, pour que les premiers couvrent toute la tête */
      o = Array.from({ length: n }, (_, i) => i);
    let g = 7;
    for (let i = n - 1; i > 0; i--) {
      g = (g * 1103515245 + 12345) & 0x7fffffff;
      const j = g % (i + 1);
      [o[i], o[j]] = [o[j], o[i]];
    }
    const t3 = [0, nt >> 1, nt - 1];
    o.forEach((s, i) => {
      const x = [0, 1, 2].map((c) => lo[c] + (rac[s * 3 + c] / 4095) * (hi[c] - lo[c])),
        e = [0, 0, 0],
        q = [],
        b = [0, 0, 0, 0, 0, 0];
      for (let k = 0; k < 3; k++) {
        let u = no[s * 6 + k * 2] / 31,
          v = no[s * 6 + k * 2 + 1] / 31;
        const z = 1 - Math.abs(u) - Math.abs(v);
        if (z < 0) [u, v] = [(1 - Math.abs(v)) * (u < 0 ? -1 : 1), (1 - Math.abs(u)) * (v < 0 ? -1 : 1)];
        const l = Math.hypot(u, v, z) || 1;
        for (let c = 0; c < 6; c++) b[c] = (b[c] + om[s * 18 + k * 6 + c]) & 255;
        q.push([u / l, v / l, z / l, ...b.map((w) => w * 17)]);
      }
      la[i] = lar[s];
      /* chaque cheveu a sa nuance */
      const nuance = ((s * 0.61803 + 0.37) % 1) * 255;
      for (let j = 0; j < nt; j++) {
        const h = i * nt + j;
        if (j)
          for (let c = 0; c < 3; c++) {
            e[c] = ((e[c] + d[s * (nt - 1) * 3 + (j - 1) * 3 + c]) << 24) >> 24;
            x[c] += e[c] * pas;
          }
        P.set(x, h * 3);
        const a = j > t3[1] ? 1 : 0,
          f = (j - t3[a]) / (t3[a + 1] - t3[a] || 1),
          r = q[a].map((v, c) => v + (q[a + 1][c] - v) * f);
        N.set(r.slice(0, 3), h * 3);
        vi.set(r.slice(3, 7), h * 4);
        vj.set([r[7], r[8], lg ? lg[s * nt + j] : (j / (nt - 1)) * 255, nuance], h * 4);
      }
    });
    return (K.lu = { P, N, vi, vj, la });
  }
  cheveux(c, K) {
    if (!K || !K.brins) return null;
    const { n, nt, l } = K.brins,
      b = this._brins(K),
      m = n * nt,
      P0 = c.bandeau ? serre([{ P: b.P, n, nt }], this.tour, 0.0042)[0].P : b.P,
      { p: P, n: N } = transforme(P0, b.N, deforme(mesures(c).c), new Float32Array(m * 3), new Float32Array(m * 3)),
      o = {
        n,
        nt,
        l,
        p: new Float32Array(m * 6),
        no: new Int8Array(m * 8),
        tg: new Int8Array(m * 8),
        vi: new Uint8Array(m * 8),
        vj: new Uint8Array(m * 8),
        la: new Uint8Array(m * 8),
        I: new Uint16Array(n * (nt - 1) * 6),
      };
    for (let i = 0, t = 0; i < n; i++)
      for (let j = 0; j < nt; j++) {
        const h = i * nt + j,
          a = (j ? h - 1 : h) * 3,
          z = (j < nt - 1 ? h + 1 : h) * 3,
          T = [P[z] - P[a], P[z + 1] - P[a + 1], P[z + 2] - P[a + 2]],
          lg = Math.hypot(...T) || 1;
        for (let s = 0; s < 2; s++) {
          const v = h * 2 + s;
          for (let q = 0; q < 3; q++) {
            o.p[v * 3 + q] = P[h * 3 + q];
            o.no[v * 4 + q] = Math.round(N[h * 3 + q] * 127);
            o.tg[v * 4 + q] = Math.round((T[q] / lg) * 127);
          }
          o.tg[v * 4 + 3] = s ? 127 : -127;
          for (let q = 0; q < 4; q++) {
            o.vi[v * 4 + q] = b.vi[h * 4 + q];
            o.vj[v * 4 + q] = b.vj[h * 4 + q];
          }
          o.la[v * 4] = b.la[i];
        }
        if (j < nt - 1) {
          const v = h * 2;
          o.I.set([v, v + 1, v + 2, v + 1, v + 3, v + 2], t);
          t += 6;
        }
      }
    return o;
  }

  /* ---------- ce qui s'ajoute autour de la tête : {P, N, I, z : sa matière}. Même repère que la tête */
  objets(c, K) {
    const L = [],
      { T0 } = this,
      pose = (P, N, I, D, z) => {
        const { p, n } = transforme(P, N, D, new Float32Array(P.length), new Float32Array(N.length));
        for (let i = 0; i < p.length; i++) p[i] += T0[i % 3];
        L.push({ P: p, N: n, I: Uint16Array.from(I), z });
      },
      me = mesures(c),
      M = K && K.masse;
    if (M) {
      const P = metres(M.p);
      pose(
        c.bandeau ? serre([{ P, n: M.n, nt: 1 }], this.tour, 0.003)[0].P : P,
        sens(M.no),
        M.i,
        deforme(me.c),
        'masse',
      );
    }
    if (c.bandeau) {
      const { P, I } = bande(
        this.tour,
        K && K.brins ? 0.0042 : c.coupe === 'aucune' ? 0.0004 : 0.0016,
        48,
        [0, 2, 4, 5, 7, 9],
      );
      pose(P, orientations(P, I), I, deforme(me.t), 'bandeau');
    }
    if (c.casquette) {
      const { P, I, R } = casquette();
      pose(P, orientations(P, I), I, deforme(me.c), 'casquette');
      L.at(-1).R = R;
    }
    return L;
  }

  /* ---------- le visage peint. coul : les couleurs, en [rouge, vert, bleu] */
  image(c, coul, K) {
    const { ordre: O, teintes: T } = this.D;
    return this.peintre.peint(
      {
        peau: c.peau,
        nez: O.nez.indexOf(c.nez),
        yeux: O.yeux.indexOf(c.yeux),
        longs: c.aile ? 1 : 0,
        ecart: c.ecart,
        marques: O.marques.indexOf(c.marques),
        barbe: O.barbe.indexOf(c.barbe),
        bouche: O.bouche.indexOf(c.bouche),
        levres: O.levres.indexOf(c.levres),
        sourcils: O.sourcils.indexOf(c.sourcils),
        teinte: { brins: T.brins[c.cheveuxC], ras: T.ras[c.cheveuxC] },
        teinteB: T.barbe[c.barbeC == null ? c.cheveuxC : c.barbeC + 9],
        ...coul,
      },
      K && this._peint(K),
    );
  }
  _peint(K) {
    const n = K.peint.length / 3;
    return [0, 1, 2].map((i) => K.peint.subarray(i * n, (i + 1) * n));
  }
}
/* une casquette : la calotte, sept millimètres au-dessus du crâne, puis la visière, un peu tombante sur les côtés.
   R dit à la matière où elle est : le panneau, la hauteur, et 1 sur la visière */
function casquette() {
  const T = 30,
    R = 6,
    V = 12,
    /* le crâne, avant la forme du visage : son milieu, et ses demi-tailles */
    [Y0, Z0, X, Z, H] = [0.036, 0.005, 0.135, 0.14, 0.169],
    P = [],
    I = [],
    re = [],
    /* le bord : au-dessus des sourcils devant, sur la nuque derrière */
    bord = (a) => 0.044 + 0.018 * Math.cos(a) + 0.006 * Math.cos(2 * a),
    point = (a, k) => {
      /* le devant est plus droit que l'arrière */
      const d = Math.max(0, Math.cos(a)) ** 2,
        n = 0.8 - 0.2 * d,
        e0 = Math.asin(Math.max(0, (bord(a) - Y0) / H) ** (1 / n)),
        e = e0 + (Math.PI / 2 - e0) * k,
        c = Math.cos(e) ** n;
      return [X * c * Math.sin(a), Y0 + H * Math.sin(e) ** n, Z0 + (Z + 0.005 * d) * c * Math.cos(a)];
    };
  for (let j = 0; j <= R; j++)
    for (let i = 0; i <= T; i++) {
      P.push(...point((i / T) * 2 * Math.PI, j / R));
      re.push((i / T) * 6, j / R, 0);
    }
  for (let j = 0; j < R; j++)
    for (let i = 0; i < T; i++) {
      const a = j * (T + 1) + i,
        h = a + T + 1;
      I.push(a, a + 1, h);
      if (j < R - 1) I.push(a + 1, h + 1, h);
    }
  const v0 = P.length / 3;
  for (let j = 0; j < 4; j++)
    for (let i = 0; i <= V; i++) {
      const u = (i / V) * 2 - 1,
        r = point(u * 0.92, 0.02),
        f = j / 3;
      P.push(
        r[0] * (1 - 0.14 * f),
        r[1] + 0.002 - f * (0.002 + 0.02 * u * u) - 0.004 * f * f,
        r[2] - 0.002 + f * (0.072 * Math.sqrt(1 - u * u * 0.97) + 0.002),
      );
      re.push(u, f, 1);
    }
  for (let j = 0; j < 3; j++)
    for (let i = 0; i < V; i++) {
      const a = v0 + j * (V + 1) + i;
      I.push(a, a + V + 1, a + 1, a + 1, a + V + 1, a + V + 2);
    }
  return { P: Float32Array.from(P), I, R: Float32Array.from(re) };
}
/* l'orientation de chaque point d'une surface */
function orientations(P, I) {
  const N = new Float32Array(P.length);
  for (let t = 0; t < I.length; t += 3) {
    const [a, b, c] = [I[t] * 3, I[t + 1] * 3, I[t + 2] * 3],
      u = [P[b] - P[a], P[b + 1] - P[a + 1], P[b + 2] - P[a + 2]],
      v = [P[c] - P[a], P[c + 1] - P[a + 1], P[c + 2] - P[a + 2]],
      n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
    for (const i of [a, b, c]) for (let q = 0; q < 3; q++) N[i + q] += n[q];
  }
  for (let i = 0; i < N.length; i += 3) {
    const l = Math.hypot(N[i], N[i + 1], N[i + 2]) || 1;
    for (let q = 0; q < 3; q++) N[i + q] /= l;
  }
  return N;
}
