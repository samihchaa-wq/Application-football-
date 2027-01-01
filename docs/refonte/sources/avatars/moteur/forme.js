/* la forme du visage : on déplace doucement tous les points de la tête (peau, cheveux, barbe, lunettes). Rien d'autre ici : ce fichier sert aussi au calcul des cheveux à part. */
export const ss = (a, b, x) => {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
  },
  g2 = (x) => Math.exp(-x * x);
/* demi-largeur du crâne selon la hauteur, sans les oreilles */
const CR = [
    [-0.1016, 0.0851],
    [-0.0917, 0.0894],
    [-0.0817, 0.093],
    [-0.0717, 0.0955],
    [-0.05, 0.1008],
    [-0.032, 0.1046],
    [-0.017, 0.1084],
    [-0.004, 0.1127],
    [0.008, 0.1173],
    [0.02, 0.1215],
    [0.035, 0.1248],
  ],
  crane = (y) => {
    if (y <= CR[0][0]) return CR[0][1];
    for (let i = 1; i < CR.length; i++)
      if (y <= CR[i][0]) {
        const t = (y - CR[i - 1][0]) / (CR[i][0] - CR[i - 1][0]);
        return CR[i - 1][1] + (CR[i][1] - CR[i - 1][1]) * t;
      }
    return CR[CR.length - 1][1];
  };
/* le crâne : plus bas et moins profond que la sculpture, sans toucher au visage (rien ne bouge sous les sourcils) */
export const CRANE = { y0: 0.05, k: 0.205, a: 0.012, z: 0.06, x: 0.055 };
/* le profil : seulement de l'avant vers l'arrière, donc invisible de face. [hauteur, avancée au milieu (m), largeur (m)] */
const PRF = [
  [0.06, 0.0004, 0.06],
  [0.034, 0.0016, 0.04],
  [0.016, 0.0004, 0.018],
  [0.004, 0.0024, 0.014],
  [-0.008, 0.0052, 0.014],
  [-0.02, 0.006, 0.016],
  [-0.031, 0.0036, 0.02],
  [-0.042, 0.001, 0.026],
  [-0.056, 0.0014, 0.034],
  [-0.066, 0.003, 0.044],
  [-0.08, 0.0056, 0.052],
  [-0.092, 0.0062, 0.056],
  [-0.107, 0.0084, 0.06],
  [-0.124, 0.0076, 0.064],
  [-0.142, 0.0072, 0.07],
  [-0.165, 0.004, 0.074],
  [-0.19, 0, 0.08],
];
export const PROFIL = { k: 1, nuque: 0.0115, oeil: 0.0062, ore: 1 };
/* l'oreille, vue de côté : plus large et un peu plus en arrière. Seule la profondeur change, donc de face rien ne bouge.
   [hauteur, bord arrière, bord avant, recul du bord arrière, recul du bord avant] en millimètres */
const ORE = [
  [50, -20, 2, 0, 0],
  [24, -20, 2, -7, -5],
  [4, -20, 2, -11, -8],
  [-10, -24, 9, -14, -9],
  [-22, -25, 11, -16, -9],
  [-34, -23, 16, -17.5, -13],
  [-46, -20, 20, -18.5, -17],
  [-58, -14, 23, -19, -20],
  [-70, -5, 25, -18, -21],
  [-82, 2, 24, -14.5, -17],
  [-104, 2, 24, -7, -9],
  [-140, 2, 24, 0, 0],
];
const herm = (a, b, ma, mb, t) => {
  const u = t * t,
    v = u * t;
  return (2 * v - 3 * u + 1) * a + (v - 2 * u + t) * ma + (-2 * v + 3 * u) * b + (v - u) * mb;
};
export const reculOreille = (Y, Z) => {
  const y = Y * 1000,
    z = Z * 1000;
  if (y >= 50 || y <= -140 || z >= 78 || z <= -108) return 0;
  let i = 1;
  while (ORE[i][0] > y) i++;
  const a = ORE[i - 1],
    b = ORE[i],
    p = ORE[Math.max(0, i - 2)],
    n = ORE[Math.min(ORE.length - 1, i + 1)],
    h = b[0] - a[0],
    t = (y - a[0]) / h,
    q = (k) => herm(a[k], b[k], ((b[k] - p[k]) / (b[0] - p[0])) * h, ((n[k] - a[k]) / (n[0] - a[0])) * h, t),
    zb = q(1),
    zf = q(2),
    sb = q(3),
    sf = q(4),
    m = (sf - sb) / (zf - zb);
  return (
    (z < zb
      ? herm(0, sb, 0, m * (zb + 108), (z + 108) / (zb + 108))
      : z > zf
        ? herm(sf, 0, m * (78 - zf), 0, (z - zf) / (78 - zf))
        : sb + (z - zb) * m) * 0.001
  );
};
const avance = (X, Y, Z) => {
  let d = PROFIL.ore * reculOreille(Y, Z);
  if (Y < 0.06 && Y > -0.19 && Z > 0.02) {
    let i = 1;
    while (PRF[i][0] > Y) i++;
    /* une courbe continue, sans marche d'une mesure à l'autre */ const a = PRF[i - 1],
      b = PRF[i],
      p = PRF[Math.max(0, i - 2)],
      n = PRF[Math.min(PRF.length - 1, i + 1)],
      h = b[0] - a[0],
      t = (Y - a[0]) / h,
      m = herm(a[1], b[1], ((b[1] - p[1]) / (b[0] - p[0])) * h, ((n[1] - a[1]) / (n[0] - a[0])) * h, t),
      l = a[2] + (b[2] - a[2]) * t;
    d += m * Math.exp(-((X / l) ** 2)) * ss(0.02, 0.085, Z);
  }
  /* l'orbite recule : l'œil n'est plus au ras du visage */ if (Z > 0.02 && Y < 0.08 && Y > -0.1) {
    const ax = Math.abs(X);
    d -= PROFIL.oeil * ss(0.012, 0.04, ax) * g2((Y - 0.002) / 0.042) * ss(0.02, 0.07, Z);
  }
  if (Z < 0) d += PROFIL.nuque * g2((Y + 0.112) / 0.05) * ss(-0.015, -0.085, Z);
  return d * PROFIL.k;
};
export function deforme(f) {
  f = f || {};
  const {
    larg = 0,
    mach = 0,
    ment = 0,
    mentL = 0,
    joue = 0,
    front = 0,
    nezL = 0,
    nezP = 0,
    nezH = 0,
    or = 0,
    dec = 0,
    cou: cl = 0,
    pom = 0,
    nezR = 0,
  } = f;
  return (x, y, z, pr = 1) => {
    const av = ss(-0.04, 0.03, z),
      X = x,
      Y = y,
      Z = z,
      g = x < 0 ? -1 : 1,
      ax = Math.abs(x),
      cou = ss(-0.235, -0.165, Y);
    /* hors du crâne, c'est l'oreille : elle grandit et tourne autour de son attache */ const kx =
        or || dec ? crane(Y) : 0,
      wo = (or || dec) && Y < 0.03 && Y > -0.11 && Math.abs(Z) < 0.07 ? ss(0.0002, 0.011, ax - kx) : 0;
    if (wo) {
      const k = 1 + or * wo,
        a = dec * wo,
        px = kx - 0.002,
        pz = 0.009 - 0.16 * (Y + 0.038),
        c = Math.cos(a),
        s = Math.sin(a),
        dx = (ax - px) * k,
        dz = (Z - pz) * k;
      x = g * (px + dx * c - dz * s);
      z = pz + dx * s + dz * c;
      y = -0.038 + (Y + 0.038) * k;
    }
    x *= 1 + larg * ss(0.18, 0.03, Y) * cou;
    x *= 1 + mach * g2((Y + 0.1) / 0.04) * ss(-0.1, -0.02, Z);
    x *= 1 + mentL * ss(-0.098, -0.14, Y) * av * cou;
    if (cl) {
      const w = ss(-0.105, -0.165, Y) * (1 - ss(0.055, 0.085, Z));
      x *= 1 + cl * w;
      z = -0.03 + (z + 0.03) * (1 + cl * w);
    }
    if (pom) {
      const w = g2((ax - 0.075) / 0.032) * g2((Y + 0.03) / 0.028) * ss(0.0, 0.05, Z);
      x += g * pom * w;
      z += pom * 0.5 * w;
    }
    const bas = ss(-0.056, -0.14, Y) * av * cou;
    y -= ment * bas;
    z += ment * 0.25 * bas;
    if (joue) {
      const w = g2((ax - 0.066) / 0.036) * g2((Y + 0.055) / 0.036) * ss(-0.01, 0.05, Z) * ss(0.004, 0.03, ax);
      x += g * joue * w;
      z += joue * 0.55 * w;
    }
    if (front) {
      const w = ss(0.02, 0.12, Y);
      y += front * w;
    }
    const t = y - CRANE.y0;
    if (t > 0) y -= (CRANE.k * t * t) / (t + CRANE.a);
    x *= 1 - CRANE.x * ss(0.0, 0.13, Y);
    z *= 1 - CRANE.z * ss(-0.0, -0.12, Z) * ss(-0.03, 0.08, Y);
    if (pr) z += avance(X, Y, Z);
    return [x, y, z];
  };
}
/* les formes au choix : quelques crans, toujours les mêmes mesures pour la peau, les cheveux et la barbe */
export const FORMES = {
  ovale: {},
  rond: { larg: 1.1, joue: 2.2, mach: 1.5, mentL: 0.8, ment: -1.5 },
  carre: { larg: 0.5, mach: 2.5, mentL: 2.6, ment: -0.3, joue: -0.6 },
  long: { larg: -1.0, ment: 2.0, front: 1.0, joue: -0.8 },
  coeur: { larg: 0.1, mach: -2.0, mentL: -2.2, pom: 1.2, ment: -0.2 },
  fin: { larg: -1.5, mach: -1.2, joue: -1.4, pom: 1.0, mentL: -0.8, ment: 0.3 },
};
/* déplace des points P et leurs orientations N, rangés dans p et n */
export function transforme(P, N, D, p, n) {
  const e = 6e-4;
  for (let i = 0; i < P.length; i += 3) {
    const x = P[i],
      y = P[i + 1],
      z = P[i + 2],
      P1 = D(x, y, z),
      o = D(x, y, z, 0),
      a = D(x + e, y, z, 0),
      b = D(x, y + e, z, 0),
      c = D(x, y, z + e, 0);
    const ux = a[0] - o[0],
      uy = a[1] - o[1],
      uz = a[2] - o[2],
      vx = b[0] - o[0],
      vy = b[1] - o[1],
      vz = b[2] - o[2],
      wx = c[0] - o[0],
      wy = c[1] - o[1],
      wz = c[2] - o[2],
      nx = N[i],
      ny = N[i + 1],
      nz = N[i + 2];
    const X = nx * (vy * wz - vz * wy) + ny * (wy * uz - wz * uy) + nz * (uy * vz - uz * vy),
      Y = nx * (vz * wx - vx * wz) + ny * (wz * ux - wx * uz) + nz * (uz * vx - ux * vz),
      Zz = nx * (vx * wy - vy * wx) + ny * (wx * uy - wy * ux) + nz * (ux * vy - uy * vx),
      l = Math.hypot(X, Y, Zz) || 1;
    /* la lumière reste celle du visage de face */ p[i] = P1[0];
    p[i + 1] = P1[1];
    p[i + 2] = P1[2];
    n[i] = X / l;
    n[i + 1] = Y / l;
    n[i + 2] = Zz / l;
  }
  return { p, n };
}
