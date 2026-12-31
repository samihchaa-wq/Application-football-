/* Le visage d'un joueur vu en petit, peint à plat en quelques millièmes de seconde : la peau, puis ce qu'on pose dessus, dans l'ordre.
   Les couches viennent de photos de l'avatar complet (cuisson/couches.mjs). Tout se mélange en racine de la couleur, comme dans l'image. */
export const L = 256,
  H = 384;
const D2 = L / 2,
  /* une ombre mange plus de bleu que de rouge */ TEINTE = [0.68, 1.1, 1.22],
  borne = (x, a, b) => (x < a ? a : x > b ? b : x),
  rac = (c) => c.map((x) => Math.sqrt(Math.max(0, x)));
/* d'une grille deux fois plus large à la grille fine, en seizièmes de cran. tour : l'image se referme sur elle-même (le tour de la tête) */
function double(a, d, l, h, tour) {
  const o = new Uint16Array(l * h * 4),
    R = new Uint16Array(l + 2);
  for (let y = 0, k = 0; y < h * 2; y++) {
    const A = d + (y >> 1) * l,
      B = d + borne((y >> 1) + (y & 1 ? 1 : -1), 0, h - 1) * l;
    for (let x = 0; x < l; x++) R[x + 1] = 3 * a[A + x] + a[B + x];
    R[0] = tour ? R[l] : R[1];
    R[l + 1] = tour ? R[1] : R[l];
    for (let x = 1; x <= l; x++) {
      o[k++] = 3 * R[x] + R[x - 1];
      o[k++] = 3 * R[x] + R[x + 1];
    }
  }
  return o;
}
export class Peintre {
  /* V : les couches du visage */
  constructor(V) {
    this.V = V;
    this.peaux = [];
    /* les trois couleurs d'une ombre, seizième de cran par seizième de cran */
    this.om = TEINTE.map((e) => this._table((v) => (v * V.tmax) ** e));
  }
  _table(f) {
    return Float32Array.from({ length: this.V.niv * 16 + 1 }, (_, k) => f(k / (this.V.niv * 16)));
  }
  /* la peau nue d'un teint, gardée d'un joueur à l'autre */
  _peau(k) {
    if (this.peaux[k]) return this.peaux[k];
    const { B, lo, pas, c } = this.V.peau,
      o = new Float32Array(L * L * 3);
    B.forEach((b, r) => {
      const m = double(c, r * D2 * D2, D2, D2, true);
      for (let q = 0; q < 3; q++) {
        const f = b[k * 3 + q],
          g = lo[r] * f,
          p = (pas * f) / 16;
        for (let i = 0; i < L * L; i++) o[i * 3 + q] += g + m[i] * p;
      }
    });
    return (this.peaux[k] = o);
  }
  /* q : {peau, nez, yeux, longs, ecart, iris, marques, barbe, barbeC, bouche, levres, levreC, sourcils, sourcilC, ras, brins, teinte, teinteB} ;
     les choix en rang, les couleurs en [r, v, b]. T : les cheveux peints de la coupe, ou rien */
  peint(q, T) {
    const { V, om } = this,
      niv = V.niv,
      C = this._peau(q.peau).slice(),
      P = new Float32Array(L * L).fill(1),
      boite = (nom, f) => {
        const [x0, y0, l, h] = V.boites[nom];
        for (let y = 0, j = 0; y < h; y++) for (let x = 0; x < l; x++, j++) f(((y0 + y) * L + x0 + x) * 3, j, x);
      },
      taille = (nom) => V.boites[nom][2] * V.boites[nom][3],
      ombre = (nom, k) => {
        const A = V[nom],
          d = k * taille(nom);
        boite(nom, (i, j) => {
          const t = A[d + j] * 16;
          C[i] *= om[0][t];
          C[i + 1] *= om[1][t];
          C[i + 2] *= om[2][t];
        });
      };
    if (q.marques >= 0) ombre('marques', q.marques);
    ombre('nez', q.nez);
    {
      /* les yeux, plus ou moins écartés */
      const l = V.boites.yeux[2],
        n = taille('yeux'),
        d = (q.yeux * 2 + q.longs) * 3 * n,
        A = V.yeux,
        I = rac(q.iris),
        E = (q.ecart || 0) * 1.55;
      boite('yeux', (i, j, x) => {
        const u = borne(x + (x < l / 2 ? E : -E), 0, l - 1.001);
        if (u < l / 2 !== x < l / 2) return;
        const a = Math.floor(u),
          p = u - a,
          k = d + j - x + a,
          t = ((A[k] * (1 - p) + A[k + 1] * p) / niv) * V.tmax,
          b = (A[k + n] * (1 - p) + A[k + n + 1] * p) / niv,
          w = (A[k + 2 * n] * (1 - p) + A[k + 2 * n + 1] * p) / niv;
        for (let c = 0; c < 3; c++) C[i + c] = C[i + c] * t + b * V.creme[c] + w * I[c];
        P[i / 3] *= borne(1 - b - w, 0, 1);
      });
    }
    if (q.barbe >= 0) {
      const [x0, y0, l, h] = V.boites.barbe,
        w = double(V.barbe, (q.barbe * l * h) / 4, l / 2, h / 2),
        [g, e] = q.teinteB,
        s = V.portee[q.barbe],
        /* au cœur de la barbe, le poids dit l'ombre ; sur ses bords, combien de poils. Ils se fondent dans la peau */
        B = q.barbeC.map((x, c) => this._table((k) => x * (g[c] * k * Math.max(k, 0.75) ** (e[c] - 1)) ** 2)),
        R = this._table((k) => Math.max(0, 1 - (k / s) ** 2));
      for (let y = 0, j = 0; y < h; y++)
        for (let x = 0; x < l; x++, j++) {
          const k = w[j];
          if (k < 40) continue;
          const i = (y0 + y) * L + x0 + x,
            r = R[k];
          for (let c = 0; c < 3; c++) C[i * 3 + c] = Math.sqrt((C[i * 3 + c] * r) ** 2 + B[c][k]);
          P[i] *= r;
        }
    }
    {
      /* la bouche ; sous une barbe, elle descend un peu. Le rouge des lèvres se fond dans la peau */
      const n = taille('bouche'),
        d = (q.bouche * 3 + q.levres) * 3 * n,
        A = V.bouche,
        b = q.barbe >= 0 ? 9 * L : 0;
      boite('bouche', (i, j) => {
        const t = A[d + j] * 16,
          k = A[d + n + j] / niv,
          w = (A[d + 2 * n + j] / niv) ** 2;
        i -= b;
        for (let c = 0; c < 3; c++) {
          const v = C[i + c] * om[c][t];
          C[i + c] = (w ? Math.sqrt(v * v + w * q.levreC[c]) : v) + k * V.creme[c];
        }
        P[i / 3] *= borne(1 - 1.15 * k, 0, 1);
      });
    }
    if (q.sourcils >= 0) {
      const d = q.sourcils * taille('sourcils'),
        S = rac(q.sourcilC);
      boite('sourcils', (i, j) => {
        const k = V.sourcils[d + j] / niv;
        if (!k) return;
        for (let c = 0; c < 3; c++) C[i + c] = C[i + c] * (1 - k) + k * S[c];
        P[i / 3] *= 1 - k;
      });
    }
    if (T) {
      const [t, r, b] = T.map((a) => double(a, 0, D2, D2, true)),
        { brins, ras } = q.teinte,
        S = rac(q.brins),
        R = q.ras.map((x, c) => this._table((k) => x * (ras[c] * k) ** 2)),
        /* les cheveux couchés : leur poids dit à la fois combien ils couvrent (1 - u) et à quel point ils sont à l'ombre */
        [g, e] = brins,
        B = S.map((x, c) => this._table((k) => x * g[c] * k ** e[c])),
        U = V.niv * 16,
        plein = Math.round(U / V.tmax);
      for (let i = 0; i < L * L; i++) {
        const u = t[i],
          v = r[i],
          w = b[i];
        if (u === plein && !v && !w) continue;
        const a = (u / U) * V.tmax,
          /* sans cheveux, c'est une ombre sur la peau, et elle se teinte */ o = Math.max(0, 1 - (v + w) / 150),
          k = Math.max(0.02, 1 - a);
        for (let c = 0, j = i * 3; c < 3; c++, j++) {
          let x = C[j] * (a + (om[c][u] - a) * o);
          if (v) x = Math.sqrt(x * x + R[c][v]);
          if (w) {
            /* dans la tonte, seulement quelques poils en plus */
            const f = borne((v / U - 0.3) / 0.3, 0, 1);
            x += f * S[c] * (w / U) + (1 - f) * (u < 24 ? B[c][w] : k * S[c] * g[c] * Math.min(1, w / U / k) ** e[c]);
          }
          C[j] = x;
        }
        P[i] *= borne(1 - (1.1 * (v + w)) / U, 0, 1);
      }
    }
    /* l'image : en bas la part qui reçoit la lumière de la peau, en haut la couleur */
    const o = new Uint8ClampedArray(L * H * 4).fill(255);
    for (let y = 0, j = 0; y < D2; y++)
      for (let x = 0, i = y * 2 * L; x < L; x++, i++, j += 4) o[j] = o[j + 1] = o[j + 2] = (P[i] + P[i + L]) * 127.5;
    for (let i = 0, j = L * D2 * 4; i < L * L * 3; i += 3, j += 4) {
      o[j] = C[i] * 255;
      o[j + 1] = C[i + 1] * 255;
      o[j + 2] = C[i + 2] * 255;
    }
    return o;
  }
}
