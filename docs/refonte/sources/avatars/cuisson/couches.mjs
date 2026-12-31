/* Des photos du visage à plat aux couches que le téléphone superpose.
   Tout se passe en racine de la couleur, comme dans les images : là, couvrir à moitié un point, c'est faire la moyenne. */
export const N = 256,
  NN = N * N;

/* une photo : trois couleurs par point, et la part qui reçoit la lumière de la peau. Première ligne en bas */
export function lis(brut) {
  const c = new Float32Array(NN * 3),
    p = new Float32Array(NN);
  for (let i = 0; i < NN; i++) {
    for (let k = 0; k < 3; k++) c[i * 3 + k] = brut[(NN / 2 + i) * 4 + k] / 255;
    p[i] = brut[(((i / N) >> 1) * N + (i % N)) * 4] / 255;
  }
  return { c, p };
}

/* valeurs et directions propres d'une petite matrice symétrique (Jacobi), de la plus grande à la plus petite */
export function propres(A, n) {
  const a = Float64Array.from(A),
    v = new Float64Array(n * n);
  for (let i = 0; i < n; i++) v[i * n + i] = 1;
  for (let tour = 0; tour < 60; tour++) {
    let reste = 0;
    for (let p = 0; p < n; p++)
      for (let q = p + 1; q < n; q++) {
        const x = a[p * n + q];
        reste += x * x;
        if (Math.abs(x) < 1e-14) continue;
        const h = (a[q * n + q] - a[p * n + p]) / (2 * x),
          t = Math.sign(h || 1) / (Math.abs(h) + Math.sqrt(h * h + 1)),
          c = 1 / Math.sqrt(t * t + 1),
          s = t * c;
        for (let k = 0; k < n; k++) {
          const y = a[k * n + p],
            z = a[k * n + q];
          a[k * n + p] = c * y - s * z;
          a[k * n + q] = s * y + c * z;
        }
        for (let k = 0; k < n; k++) {
          const y = a[p * n + k],
            z = a[q * n + k];
          a[p * n + k] = c * y - s * z;
          a[q * n + k] = s * y + c * z;
        }
        for (let k = 0; k < n; k++) {
          const y = v[k * n + p],
            z = v[k * n + q];
          v[k * n + p] = c * y - s * z;
          v[k * n + q] = s * y + c * z;
        }
      }
    if (reste < 1e-20) break;
  }
  const ordre = Array.from({ length: n }, (_, i) => i).sort((i, j) => a[j * n + j] - a[i * n + i]);
  return ordre.map((k) => Float64Array.from({ length: n }, (_, i) => v[i * n + k]));
}

/* agrandit un masque de r points (le tour de la tête se referme) */
export function elargis(m, r) {
  const o = new Uint8Array(NN);
  for (let i = 0; i < NN; i++)
    if (m[i])
      for (let y = -r; y <= r; y++)
        for (let x = -r; x <= r; x++) {
          const v = ((i / N) | 0) + y;
          if (x * x + y * y <= r * r && v >= 0 && v < N) o[v * N + (((i % N) + x + N) % N)] = 1;
        }
  return o;
}
/* comble un trou : la surface la plus lisse qui rejoint ses bords. A : k valeurs par point */
export function comble(A, k, trou, tours = 1500) {
  const L = [];
  for (let i = 0; i < NN; i++) if (trou[i]) L.push(i);
  /* départ : la valeur du bord le plus proche sur la ligne */
  for (const i of L) {
    const y = (i / N) | 0;
    let a = i % N,
      b = i % N;
    while (a > 0 && trou[y * N + a]) a--;
    while (b < N - 1 && trou[y * N + b]) b++;
    const t = (i % N) - a,
      s = b - (i % N) + t || 1;
    for (let c = 0; c < k; c++) A[i * k + c] = A[(y * N + a) * k + c] * (1 - t / s) + (A[(y * N + b) * k + c] * t) / s;
  }
  for (let n = 0; n < tours; n++)
    for (const i of L) {
      const y = (i / N) | 0,
        x = i % N,
        v = [
          y * N + ((x + 1) % N),
          y * N + ((x + N - 1) % N),
          Math.min(N - 1, y + 1) * N + x,
          Math.max(0, y - 1) * N + x,
        ];
      for (let c = 0; c < k; c++) {
        const m = (A[v[0] * k + c] + A[v[1] * k + c] + A[v[2] * k + c] + A[v[3] * k + c]) / 4;
        A[i * k + c] += 1.85 * (m - A[i * k + c]);
      }
    }
  return A;
}

/* ---------- la peau. Huit teints, trois couleurs : quatre cartes communes suffisent à les refaire tous.
   photos : la tête seule, sans yeux ni nez ni bouche, un teint après l'autre ; trou : là où il n'y a rien */
export const RANG = 4;
export function peau(photos, trou, bas) {
  const K = photos.length * 3,
    A = new Float64Array(K * K),
    v = new Float64Array(K),
    prend = (i) => photos.forEach((f, t) => v.set(f.c.subarray(i * 3, i * 3 + 3), t * 3));
  for (let i = bas * N; i < NN; i += 3) {
    if (trou[i]) continue;
    prend(i);
    for (let a = 0; a < K; a++) for (let b = a; b < K; b++) A[a * K + b] += v[a] * v[b];
  }
  for (let a = 0; a < K; a++) for (let b = 0; b < a; b++) A[a * K + b] = A[b * K + a];
  const B = propres(A, K).slice(0, RANG),
    C = new Float32Array(NN * RANG);
  for (let i = 0; i < NN; i++) {
    prend(i);
    for (let r = 0; r < RANG; r++) {
      let s = 0;
      for (let a = 0; a < K; a++) s += v[a] * B[r][a];
      C[i * RANG + r] = s;
    }
  }
  comble(C, RANG, trou);
  return { B, C };
}
/* la peau nue d'un teint */
export function teint({ B, C }, t) {
  const o = new Float32Array(NN * 3);
  for (let i = 0; i < NN; i++)
    for (let c = 0; c < 3; c++) for (let r = 0; r < RANG; r++) o[i * 3 + c] += C[i * RANG + r] * B[r][t * 3 + c];
  return o;
}

/* ---------- les couches. Chacune tient dans une boîte [x, y, largeur, hauteur] de l'image de 256 points.
   Un nombre de couche est rangé sur NIV crans. t : la part du dessous qui reste (elle peut l'éclaircir un peu) ; les autres : le poids d'une couleur */
export const NIV = 63,
  TMAX = 1.26,
  CREME = [0.985, 0.925, 0.845];
const range = (v, max) => Math.max(0, Math.min(NIV, Math.round((v / max) * NIV))),
  /* une ombre teinte la peau : elle mange plus de bleu que de rouge. `peint.js` refait les trois couleurs à partir de ce seul nombre */
  ombre = (f, d, i) => {
    const r = (c) => f.c[i * 3 + c] / Math.max(d[i * 3 + c], 0.02);
    return 0.2126 * r(0) + 0.7152 * r(1) + 0.0722 * r(2);
  },
  dans = ([x0, y0, l, h], f) => {
    const o = new Uint8Array(l * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < l; x++) o[y * l + x] = f((y0 + y) * N + ((x0 + x) % N), x, y);
    return o;
  },
  /* la même, sur une grille deux fois plus large : assez pour ce qui est doux ou granuleux */
  demi = ([x0, y0, l, h], v, max) => {
    const o = new Uint8Array((l * h) / 4);
    for (let y = 0, k = 0; y < h; y += 2)
      for (let x = 0; x < l; x += 2, k++) {
        let s = 0;
        for (let a = 0; a < 4; a++) s += v((y0 + y + (a >> 1)) * N + ((x0 + x + (a & 1)) % N));
        o[k] = range(s / 4, max);
      }
    return o;
  };
/* ce qu'une couche ajoute, par moindres carrés : photo ≈ t × dessous + Σ poids × couleur, sur plusieurs photos à la fois.
   vues : [{photo, dessous, couleurs: [[r, v, b], …]}] ; rend [t, poids…] pour le point i. Un poids n'est jamais négatif : on refait sans lui */
function separe(vues, n, i, sans = []) {
  const M = n + 1,
    A = new Float64Array(M * M),
    b = new Float64Array(M),
    x = new Float64Array(M);
  for (const { photo, dessous, couleurs } of vues)
    for (let c = 0; c < 3; c++) {
      x[0] = dessous[i * 3 + c];
      for (let k = 0; k < n; k++) x[k + 1] = sans.includes(k + 1) ? 0 : couleurs[k][c];
      const y = photo.c[i * 3 + c];
      for (let p = 0; p < M; p++) {
        b[p] += x[p] * y;
        for (let q = 0; q < M; q++) A[p * M + q] += x[p] * x[q];
      }
    }
  for (let p = 0; p < M; p++) A[p * M + p] += 1e-6;
  for (let p = 0; p < M; p++)
    for (let q = p + 1; q < M; q++) {
      const f = A[q * M + p] / A[p * M + p];
      for (let r = p; r < M; r++) A[q * M + r] -= f * A[p * M + r];
      b[q] -= f * b[p];
    }
  const o = new Array(M);
  for (let p = M - 1; p >= 0; p--) {
    let s = b[p];
    for (let q = p + 1; q < M; q++) s -= A[p * M + q] * o[q];
    o[p] = s / A[p * M + p];
  }
  const pire = o.reduce((m, v, k) => (v < -0.002 && !sans.includes(k) && (m < 0 || v < o[m]) ? k : m), -1);
  return pire >= 0 && sans.length < M - 1 ? separe(vues, n, i, [...sans, pire]) : o.map((v) => Math.max(0, v));
}
const fondu = (a, b, x) => {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
  },
  /* 1 au cœur d'une boîte, 0 sur ses bords */
  bords = (l, h, r) => (x, y) => fondu(-1, r, Math.min(x, y, l - 1 - x, h - 1 - y)),
  moyenne = (a, b, c) => (a + b + c) / 3;
export const BOITES = {
  nez: [100, 104, 56, 64],
  yeux: [80, 134, 96, 40],
  bouche: [98, 84, 60, 32],
  barbe: [44, 52, 168, 102],
  sourcils: [80, 156, 96, 32],
  marques: [68, 104, 120, 44],
};
export const NEZ = ['droit', 'petit', 'rond', 'large', 'retrousse', 'long', 'busque'],
  YEUX = ['amande', 'ronds', 'grands', 'rieurs', 'doux', 'vifs'],
  BOUCHE = ['sourire', 'franc', 'malin', 'neutre', 'serieux'],
  LEVRES = ['aucune', 'fines', 'pulpeuses'],
  BARBE = ['jours', 'dixJours', 'courte', 'degradee', 'moyenne', 'pleine', 'cercle', 'bouc', 'moustache'],
  SOURCILS = ['epais', 'fins', 'droits', 'arques', 'fournis'],
  MARQUES = ['rousseur', 'rousseurDense', 'grainDroite', 'grainGauche'];
/* le visage. P(nom) rend une photo ; levre : la couleur des lèvres sur le premier et le dernier teint */
export function visage(P, levre) {
  const S = [0, 1, 2, 3, 4, 5, 6, 7].map((k) => P('peau_' + k)),
    ex = [0, 3, 7],
    trou = new Uint8Array(NN);
  /* là où les yeux, le nez et la bouche recouvrent la peau : on la devine d'après ce qui l'entoure */
  for (const q of ['droit', 'large', 'long'].map((n) => P(`nez_${n}_0`)))
    for (let i = 70 * N; i < NN; i++)
      for (let c = 0; c < 3; c++) if (Math.abs(S[0].c[i * 3 + c] - q.c[i * 3 + c]) > 0.012) trou[i] = 1;
  const pe = peau(S, elargis(trou, 2), 45),
    nue = S.map((_, k) => teint(pe, k)),
    D = { boites: BOITES, niv: NIV, tmax: TMAX, creme: CREME },
    /* la peau du bas de l'image (le cou, caché par le col) : la dernière bonne ligne, répétée */
    bas = 48,
    pas = 0.013;
  D.peau = { B: pe.B.map((v) => Array.from(v, (x) => +x.toFixed(4))), lo: [], pas };
  D.peau.c = new Uint8Array((NN / 4) * RANG);
  for (let r = 0; r < RANG; r++) {
    const a = new Float32Array(NN / 4);
    for (let y = 0, k = 0; y < N; y += 2)
      for (let x = 0; x < N; x += 2, k++)
        for (let q = 0; q < 4; q++) a[k] += pe.C[(Math.max(bas, y + (q >> 1)) * N + x + (q & 1)) * RANG + r] / 4;
    const lo = a.reduce((m, v) => Math.min(m, v), 1e9);
    D.peau.lo.push(+lo.toFixed(4));
    D.peau.c.set(
      a.map((v) => Math.round((v - lo) / pas)),
      (r * NN) / 4,
    );
  }
  /* le nez : son ombre, la même sur tous les teints */
  const seul = {},
    colle = (L) => {
      const o = new Uint8Array(L.reduce((s, a) => s + a.length, 0));
      let k = 0;
      for (const a of L) {
        o.set(a, k);
        k += a.length;
      }
      return o;
    };
  D.nez = colle(
    NEZ.map((n) => {
      const f = ex.map((k) => P(`nez_${n}_${k}`)),
        bo = BOITES.nez,
        v = bords(bo[2], bo[3], 3),
        t = new Float32Array(NN).fill(1),
        o = dans(bo, (i, x, y) => {
          const X = bo[0] + x,
            Y = bo[1] + y,
            /* de plus en plus étroit en montant : entre les yeux, une bande */
            large = 13 + 16 * fondu(138, 128, Y),
            e = fondu(large, large - 4, Math.abs(X - 127.5)),
            q = moyenne(...ex.map((k, j) => ombre(f[j], nue[k], i)));
          return range((t[i] = 1 + (q - 1) * v(x, y) * e), TMAX);
        });
      seul[n] = t;
      return o;
    }),
  );
  const sous = nue.map((s) => ombree(s, seul.droit));
  /* les yeux : la peau qui reste, le blanc, l'iris */
  const Y = YEUX.flatMap((y) =>
    [0, 1].map((l) => {
      const a = P(`yeux_${y}_${l}_0~n`),
        b = P(`yeux_${y}_${l}_0~b`),
        c = P(`yeux_${y}_${l}_7~n`),
        noir = [0, 0, 0],
        vues = [
          { photo: a, dessous: sous[0], couleurs: [CREME, noir] },
          { photo: c, dessous: sous[7], couleurs: [CREME, noir] },
          { photo: b, dessous: sous[0], couleurs: [CREME, [1, 1, 1]] },
        ],
        bo = BOITES.yeux,
        v = bords(bo[2], bo[3], 3),
        T = [];
      dans(bo, (i, x, y) => {
        const [t, k, w] = separe(vues, 2, i),
          m = v(x, y) * fondu(5, 9, Math.abs(bo[0] + x - 127.5));
        T.push([range(1 + (t - 1) * m, TMAX), range(k * m, 1), range(w * m, 1)]);
        return 0;
      });
      return [0, 1, 2].map((q) => Uint8Array.from(T, (z) => z[q]));
    }),
  );
  D.yeux = colle(Y.flat());
  /* les bouches : la peau qui reste, les dents, les lèvres */
  D.bouche = colle(
    BOUCHE.flatMap((b) =>
      LEVRES.flatMap((l) => {
        const s = l === 'aucune' ? '' : '~n',
          f = [0, 7].map((k) => P(`bouche_${b}_${l}_${k}${s}`)),
          r = [0, 7].map((k) => P(`bouche_${b}_${l}_${k}`)),
          bo = BOITES.bouche,
          v = bords(bo[2], bo[3], 3),
          T = [];
        dans(bo, (i, x, y) => {
          let [t, k] = separe(
            f.map((photo, j) => ({ photo, dessous: sous[j * 7], couleurs: [CREME] })),
            1,
            i,
          );
          const m = v(x, y);
          if (k < 0.06) {
            /* pas de dents ici : l'ombre seule, mesurée sur les trois couleurs */
            k = 0;
            t = (ombre(f[0], sous[0], i) + ombre(f[1], sous[7], i)) / 2;
          }
          let w = 0;
          if (s)
            for (let j = 0; j < 2; j++)
              for (let c = 0; c < 3; c++) w += (r[j].c[i * 3 + c] ** 2 - f[j].c[i * 3 + c] ** 2) / levre[j][c] ** 2 / 6;
          w = Math.sqrt(Math.max(0, w));
          T.push([range(1 + (t - 1) * m, TMAX), range(k * m, 1), range(w * m, 1)]);
          return 0;
        });
        return [0, 1, 2].map((q) => Uint8Array.from(T, (z) => z[q]));
      }),
    ),
  );
  /* les barbes : leur poids. La peau qui reste s'en déduit, plus ou moins vite selon la barbe : 1 - (poids / portee)² */
  D.portee = [];
  D.barbe = colle(
    BARBE.map((n) => {
      const w = barbu(P, n),
        a = P(`barbe_${n}~n`),
        d = P('nez_droit_0').c;
      let x = 0,
        y = 0;
      for (let i = 60 * N; i < 150 * N; i++) {
        const q = w(i) ** 2;
        if (q < 0.04) continue;
        x += q * (1 - ombre(a, d, i));
        y += q * q;
      }
      D.portee.push(+Math.sqrt(y / x).toFixed(3));
      return demi(BOITES.barbe, w, 1);
    }),
  );
  D.sourcils = colle(
    SOURCILS.map((n) => {
      const a = P(`sourcils_${n}~n`).c,
        b = P(`sourcils_${n}~b`).c,
        d = (i) => b[i] - a[i];
      return dans(BOITES.sourcils, (i) => range(moyenne(d(i * 3), d(i * 3 + 1), d(i * 3 + 2)), 1));
    }),
  );
  /* les taches de rousseur et les grains de beauté */
  D.marques = colle(
    MARQUES.map((n) =>
      dans(BOITES.marques, (i) => {
        const q = moyenne(...ex.map((k) => ombre(P(`marques_${n}_${k}`), P(`nez_droit_${k}`).c, i)));
        return range(q > 0.985 ? 1 : q, TMAX);
      }),
    ),
  );
  return D;
}
/* le poids d'une barbe, point par point : ses poils se fondent dans la peau, on compte en vraie couleur */
export const barbu = (P, nom) => {
  const n = P(`barbe_${nom}~n`).c,
    b = P(`barbe_${nom}~b`).c,
    d = (i) => b[i] ** 2 - n[i] ** 2;
  return (i) => Math.sqrt(Math.max(0, moyenne(d(i * 3), d(i * 3 + 1), d(i * 3 + 2))));
};
/* les trois couleurs d'une ombre t */
export const TEINTE = [0.68, 1.1, 1.22];
const ombree = (s, t) => {
  const o = new Float32Array(NN * 3);
  for (let i = 0; i < NN; i++) for (let c = 0; c < 3; c++) o[i * 3 + c] = s[i * 3 + c] * t[i] ** TEINTE[c];
  return o;
};
/* ---------- les cheveux peints sur le crâne : la peau qui reste, les cheveux ras, les cheveux couchés.
   Trois photos de la même coupe : tout noir ; les cheveux ras gris ; les autres gris. nu : la même tête sans cheveux.
   Les cheveux ras se fondent dans la peau : on compte alors en vraie couleur, pas en racine */
const GRIS = Math.sqrt(0.3);
export function chevelure(n, r, b, nu) {
  const bo = [0, 0, N, N],
    haut = 50 * N,
    c3 = (f) => moyenne(f(0), f(1), f(2));
  return [
    (i) => (i < haut ? 1 : Math.min(TMAX, ombre(n, nu.c, i))),
    (i) =>
      i < haut
        ? 0
        : Math.sqrt(
            Math.max(
              0,
              c3((c) => r.c[i * 3 + c] ** 2 - n.c[i * 3 + c] ** 2),
            ),
          ) / GRIS,
    (i) => (i < haut ? 0 : c3((c) => b.c[i * 3 + c] - n.c[i * 3 + c]) / GRIS),
  ].map((v, k) => demi(bo, v, k ? 1 : TMAX));
}
/* ---------- la couleur : des cheveux clairs ont des ombres plus claires et plus dorées que des cheveux noirs.
   Mesuré sur de vraies photos, couleur par couleur : force et creux de chaque composante, valeur = force × poids ^ creux.
   essais : [{photo, brins, ras, barbe (couleurs), T (chevelure), w (poids de la barbe, point par point)}] */
export function teintes(essais, nu) {
  const droite = (X, Y) => {
      const n = X.length,
        s = (f) => X.reduce((a, x, i) => a + f(x, Y[i]), 0),
        sx = s((x) => x),
        sy = s((_, y) => y),
        e = (n * s((x, y) => x * y) - sx * sy) / (n * s((x) => x * x) - sx * sx);
      return [Math.exp((sy - e * sx) / n), e];
    },
    o = { brins: [[], []], ras: [], barbe: [[], []] };
  for (let c = 0; c < 3; c++) {
    const X = [],
      Y = [],
      U = [],
      W = [];
    let a = 0,
      b = 0;
    for (const { photo, brins, ras, barbe, T, w } of essais) {
      const lit = (k, i) => T[k][((((i / N) >> 1) * N) / 2 + ((i % N) >> 1)) | 0] / NIV;
      for (let i = 64 * N; i < 250 * N; i += 3) {
        const v = photo.c[i * 3 + c],
          t = lit(0, i) * TMAX,
          r = lit(1, i),
          q = lit(2, i);
        if (i < 110 * N) {
          if (w(i) > 0.5) {
            U.push(Math.log(w(i)));
            W.push(Math.log(v / Math.sqrt(barbe[c])));
          }
        } else if (i > 200 * N && t < 0.04 && r < 0.06 && q > 0.12) {
          X.push(Math.log(q));
          Y.push(Math.log(v / Math.sqrt(brins[c])));
        } else if (i > 140 * N && i < 235 * N && q < 0.03 && r > 0.25) {
          a += ((v ** 2 - (t * nu.c[i * 3 + c]) ** 2) / ras[c]) * r * r;
          b += r ** 4;
        }
      }
    }
    const h = droite(X, Y),
      k = droite(U, W);
    o.brins[0].push(+h[0].toFixed(3));
    o.brins[1].push(+h[1].toFixed(3));
    o.ras.push(+Math.sqrt(Math.max(0, a / (b || 1))).toFixed(3));
    o.barbe[0].push(+k[0].toFixed(3));
    o.barbe[1].push(+Math.max(0, Math.min(1.2, k[1])).toFixed(3));
  }
  return o;
}
