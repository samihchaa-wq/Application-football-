/* Le bandeau : une bande élastique autour du crâne, au-dessus des oreilles. Les cheveux passent dessous et ressortent de chaque côté.
   Tout se mesure sur la tête au repos ; la forme du visage s'applique ensuite, comme pour les cheveux. Rien ici ne touche à l'écran. */
const HAUT = 0.063 /* hauteur au milieu du crâne */,
  PENTE = 0.225 /* plus haut devant que derrière */,
  AXE = 0.004,
  DEMI = 0.0115 /* la moitié de sa largeur */,
  EPAIS = 0.0032,
  NA = 96,
  NV = 17,
  PORTEE = 0.04;
const ss = (a, b, x) => {
  const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
/* le tour de tête : le rayon du crâne dans chaque direction, à chaque hauteur autour de la bande */
export function tour(P) {
  const T = new Float32Array(NA * NV);
  for (let i = 0; i < P.length; i += 3) {
    const z = P[i + 2],
      v = P[i + 1] - HAUT - PENTE * z;
    if (Math.abs(v) > PORTEE + 0.003) continue;
    const a = Math.round((Math.atan2(P[i], z - AXE) / (2 * Math.PI) + 1) * NA) % NA,
      k = Math.max(0, Math.min(NV - 1, Math.round(((v / PORTEE + 1) / 2) * (NV - 1)))),
      r = Math.hypot(P[i], z - AXE);
    if (r > T[a * NV + k]) T[a * NV + k] = r;
  }
  /* on comble les trous et on lisse le long du tour */
  for (let n = 0; n < 10; n++) {
    const O = T.slice();
    for (let a = 0; a < NA; a++)
      for (let k = 0; k < NV; k++) {
        let s = 0,
          w = 0;
        for (let i = -2; i <= 2; i++)
          for (let j = -1; j <= 1; j++) {
            const q = O[((a + i + NA) % NA) * NV + Math.max(0, Math.min(NV - 1, k + j))],
              p = q > 0 ? 3 - Math.abs(i) + (j ? 0 : 1) : 0;
            s += p * q;
            w += p;
          }
        if (w) T[a * NV + k] = s / w;
      }
  }
  return T;
}
const rayon = (T, a, v) => {
  const x = (((a / (2 * Math.PI) + 1) % 1) + 1) * NA,
    y = Math.max(0, Math.min(NV - 1.001, ((v / PORTEE + 1) / 2) * (NV - 1))),
    i = Math.floor(x),
    j = Math.floor(y),
    s = x - i,
    t = y - j,
    l = (p, q) => T[(p % NA) * NV + q];
  return (l(i, j) * (1 - s) + l(i + 1, j) * s) * (1 - t) + (l(i, j + 1) * (1 - s) + l(i + 1, j + 1) * s) * t;
};
/* les cheveux sous la bande s'aplatissent ; juste à côté, ils reprennent vite leur volume. Devant, la mèche reste derrière la bande */
export function serre(L, T, epais) {
  return L.map((c) => {
    const P = c.P.slice(),
      { n, nt } = c;
    for (let m = 0; m < n; m++) {
      const d = m * nt * 3,
        racine = P[d + 1] - HAUT - PENTE * P[d + 2];
      for (let j = 0; j < nt; j++) {
        const i = d + j * 3,
          x = P[i],
          z = P[i + 2] - AXE;
        let v = P[i + 1] - HAUT - PENTE * P[i + 2];
        const a = Math.atan2(x, z),
          cache = racine > -DEMI && v < 0 ? 1 - ss(0.95, 1.3, Math.abs(a)) : 0;
        if (v > 0.11 || (v < -0.11 && !cache)) continue;
        if (cache) v += (Math.max(v, -DEMI * 0.3) - v) * cache;
        const R = rayon(T, a, v),
          loin = Math.max(0, Math.abs(v) - DEMI - 0.0025),
          lim = epais + 1.5 * loin + 22 * loin * loin,
          r = Math.hypot(x, z),
          e = Math.max(0, r - R),
          k = (R + Math.min(r - R, lim * (1 - Math.exp(-e / lim)) * (1 - cache) + 0.0006)) / (r || 1);
        P[i] = x * k;
        P[i + 2] = z * k + AXE;
        P[i + 1] = v + HAUT + PENTE * P[i + 2];
      }
    }
    return { ...c, P };
  });
}
/* la bande elle-même : positions et triangles. Ses bords rentrent un peu dans les cheveux. NB et rangs : vue de loin, elle se fait avec moins de points */
export function bande(T, epais, NB = 144, rangs = null) {
  /* le profil : où sur la largeur, et de combien il dépasse */
  const F = [
      [-1.04, -0.6],
      [-1.03, 0.25],
      [-0.94, 0.72],
      [-0.74, 0.95],
      [-0.35, 1],
      [0.35, 1],
      [0.74, 0.95],
      [0.94, 0.72],
      [1.03, 0.25],
      [1.04, -0.6],
    ].filter((_, i) => !rangs || rangs.includes(i)),
    n = F.length,
    P = new Float32Array(NB * n * 3),
    I = new Uint32Array(NB * (n - 1) * 6);
  for (let a = 0; a < NB; a++) {
    const t = (a / NB) * 2 * Math.PI;
    for (let k = 0; k < n; k++) {
      const v = F[k][0] * DEMI,
        r = rayon(T, t, v) + epais + F[k][1] * EPAIS,
        i = (a * n + k) * 3;
      P[i] = Math.sin(t) * r;
      P[i + 2] = Math.cos(t) * r + AXE;
      P[i + 1] = v + HAUT + PENTE * P[i + 2];
    }
    for (let k = 0; k < n - 1; k++) {
      const i = (a * (n - 1) + k) * 6,
        p = a * n + k,
        q = ((a + 1) % NB) * n + k;
      I.set([p, q, p + 1, q, q + 1, p + 1], i);
    }
  }
  return { P, I };
}
