/* La marche et la course. Tout découle de la vitesse : longueur et cadence du pas, corps penché, bras qui balancent.
   Le pied posé recule exactement à la vitesse du sol : il ne glisse pas. En l'air, la jambe se replie d'autant plus qu'il va vite. */
import * as T from 'three';
import { eu } from './poses.js';

const v3 = (x = 0, y = 0, z = 0) => new T.Vector3(x, y, z),
  TAU = 2 * Math.PI,
  /* une valeur lue dans un tableau de points, en mètres par seconde */
  selon = (P) => (v) => {
    let i = 1;
    while (i < P.length - 1 && v > P[i][0]) i++;
    const [a, b] = [P[i - 1], P[i]];
    return a[1] + (b[1] - a[1]) * Math.max(0, Math.min(1, (v - a[0]) / (b[0] - a[0])));
  },
  lisse = (a, b, x) => {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
  },
  mele = (a, b, k) => a + (b - a) * k;
/* foulées par seconde : une foulée, ce sont deux pas */
export const cadence = selon([
  [0, 0.7],
  [1, 0.92],
  [1.5, 1.05],
  [2.5, 1.36],
  [4, 1.47],
  [6, 1.6],
  [8, 1.85],
  [10, 2.1],
]);
/* de combien le pied posé recule sous lui, en mètres */
const APPUI = selon([
    [0, 0],
    [0.5, 0.36],
    [1, 0.56],
    [1.5, 0.66],
    [2.5, 0.64],
    [4, 0.68],
    [6, 0.72],
    [10, 0.76],
  ]),
  /* de combien la jambe se replie en passant dessous */ REPLI = selon([
    [0, 0.02],
    [1, 0.085],
    [2, 0.13],
    [4, 0.25],
    [6, 0.31],
    [8, 0.35],
    [10, 0.37],
  ]),
  BASSIN = selon([
    [0, 0.888],
    [1, 0.872],
    [2, 0.862],
    [4, 0.852],
    [8, 0.842],
  ]),
  /* le balancé de l'épaule, puis le coude, en degrés */ BRAS = selon([
    [0, 0],
    [1, 17],
    [2, 26],
    [4, 34],
    [8, 46],
  ]),
  COUDE = selon([
    [0, 12],
    [1, 20],
    [2, 62],
    [3, 88],
    [8, 98],
  ]),
  /* le pied, vu de côté, à partir de la cheville : le talon, l'articulation des orteils, et ce qu'il y a devant elle */
  TALON = [-0.1118, -0.055],
  ORTEIL = [-0.076, 0.124],
  BOUT = 0.08,
  HAUT = 0.1118;

/* la part de la foulée où le pied est posé */
export const posee = (v) => (v > 0.05 ? Math.max(0.15, Math.min(0.62, (APPUI(v) * cadence(v)) / v)) : 0.62);

/* S : le squelette. v : vitesse vers l'avant ; ph : où il en est de sa foulée ; elan : accélération, m/s² ; vire : il tourne, rad/s ; regard : la tête, à gauche ou à droite, puis en bas.
   sur : sur place, il lève les pieds quand même (0 à 1) */
export function foulee(S, { v = 0, ph = 0, elan = 0, vire = 0, regard = [0, 0], sur = 0, bras = 1 }) {
  const m = S.m,
    l1 = S.L.cuisse,
    l2 = S.L.tibia,
    max = (l1 + l2) * 0.997,
    cad = cadence(v),
    d = APPUI(v),
    pose = posee(v),
    vol = (1 - pose) / cad,
    course = lisse(1.7, 2.6, v),
    va = lisse(0.05, 0.7, v),
    mi = TAU * (ph - pose / 2),
    /* il se penche pour partir et pour aller vite, se redresse pour freiner */ pente =
      va * (0.02 + 0.016 * v) + Math.max(-0.16, Math.min(0.26, elan * 0.045)),
    roule = Math.max(-0.3, Math.min(0.3, vire * v * 0.07));
  S.bassin.set(
    va * mele(0.024, 0.01, course) * Math.cos(mi),
    BASSIN(v) - Math.abs(pente) * 0.02 - va * mele(-0.014, 0.034, course) * Math.cos(2 * mi),
    0.06,
  );
  const tour = -va * 0.11 * Math.cos(TAU * ph),
    penche = va * 0.06 * Math.cos(mi);
  m.bassin.copy(eu(pente * 0.55, tour, penche - roule));
  m.dos.copy(eu(pente * 0.8, tour * 0.1, -penche * 0.2 - roule));
  m.buste.copy(eu(pente, -tour * mele(0.75, 1.35, course), -penche * 0.45 - roule));
  m.cou.copy(eu(pente * 0.55 + regard[1] * 0.4, regard[0] * 0.45, -roule * 0.5));
  m.tete.copy(eu(pente * 0.2 + regard[1], regard[0], -roule * 0.3));
  const O = { x: 0, y: S.bassin.y - 0.03, z: S.bassin.z + 0.005 },
    H = v3(),
    C = v3(),
    w = v3();
  /* la cheville d'un pied posé en z. a : le pied penche, vers le talon (a < 0) ou vers la pointe ; o : les orteils se décollent à leur tour */
  const cheville = (z, a, o) => {
      const c = Math.cos(a),
        s = Math.sin(a);
      if (a < 0) return [z + TALON[1] - (TALON[0] * s + TALON[1] * c), HAUT + TALON[0] - (TALON[0] * c - TALON[1] * s)];
      const h = HAUT + ORTEIL[0],
        jy = h * Math.cos(o) + BOUT * Math.sin(o),
        jz = z + ORTEIL[1] + BOUT + h * Math.sin(o) - BOUT * Math.cos(o);
      return [jz - (ORTEIL[0] * s + ORTEIL[1] * c), jy - (ORTEIL[0] * c - ORTEIL[1] * s)];
    },
    /* l'inclinaison du tibia, le genou toujours devant */ tibia = (z, y) => {
      const L = Math.min(max, Math.hypot(z - O.z, O.y - y)),
        a = Math.atan2(z - O.z, O.y - y) + Math.acos(Math.min(1, (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L))),
        kz = O.z + l1 * Math.sin(a),
        ky = O.y - l1 * Math.cos(a);
      return Math.atan2(kz - z, ky - y);
    },
    a0 = O.z + d * mele(0.42, 0.36, course),
    /* à l'attaque, la pointe est levée ; à la fin, il pousse sur l'avant du pied */ q0 = -va * mele(0.3, 0.06, course),
    q1 = va * mele(0.86, 1.02, course),
    o1 = va * mele(0.34, 0.42, course),
    /* le pied posé, du talon à la pointe : u va de 0 à 1 */ pas = (u) => {
      const o = o1 * lisse(0.8, 1.06, u),
        a = q0 * (1 - lisse(0, 0.24, u)) + (q1 + o) * Math.pow(lisse(mele(0.42, 0.3, course), 1.08, u), 1.2);
      return [...cheville(a0 - d * u, a, o), a, a < 0 ? a : o];
    },
    polaire = (z, y) => [Math.atan2(z - O.z, O.y - y), Math.hypot(z - O.z, O.y - y)],
    e = 1e-3,
    /* où il en est et à quelle allure, au départ et à l'arrivée du vol */ bord = (u, du) => {
      const A = pas(u),
        B = pas(u - du),
        [a, L] = polaire(A[0], A[1]),
        [b, M] = polaire(B[0], B[1]),
        k = ((1 - pose) / pose / du) * va;
      return { a, L, va: (a - b) * k, vL: (L - M) * k, q: A[2] - tibia(A[0], A[1]), o: A[3] };
    },
    F = bord(1, e),
    G = bord(0, -e),
    /* debout, les pieds sont écartés ; en courant, presque sur une ligne */ ecart = mele(
      0.175,
      mele(0.1, 0.078, course),
      va,
    ),
    ouvre = mele(0, 0.32, va);
  for (const c of ['G', 'D']) {
    const s = c === 'G' ? 1 : -1,
      p = (((ph + (s > 0 ? 0 : 0.5)) % 1) + 1) % 1;
    let y, z, a, o;
    if (p < pose) [z, y, a, o] = pas(p / pose);
    else {
      /* en l'air : il part et il arrive à la vitesse du pied posé, et se replie au milieu */
      const u = (p - pose) / (1 - pose),
        u2 = u * u,
        u3 = u2 * u,
        h = [2 * u3 - 3 * u2 + 1, u3 - 2 * u2 + u, 3 * u2 - 2 * u3, u3 - u2],
        A = h[0] * F.a + h[1] * F.va * 0.75 + h[2] * G.a + h[3] * G.va * 0.7,
        b = Math.sin(Math.PI * Math.pow(u, 0.8)),
        L =
          h[0] * F.L +
          h[1] * Math.min(0, F.vL) +
          h[2] * G.L +
          h[3] * G.vL * 0.3 -
          (REPLI(v) * va + 0.07 * sur * (1 - va)) * b * b;
      z = O.z + L * Math.sin(A);
      y = O.y - L * Math.cos(A);
      a = tibia(z, y) + mele(F.q, G.q, lisse(0, 1, u)) + va * mele(0.05, 0.3, course) * Math.sin(Math.PI * u);
      if (va < 1) a = mele(0.25 * sur * b, a, va);
      o = mele(F.o, a, lisse(0, 0.3, u));
    }
    m['pied' + c].copy(eu(a, -s * ouvre, 0));
    C.set(s * ecart + S.bassin.x * 0.5, y, z);
    /* il se pose sur le sol, jamais dessous */
    let bas = 9;
    for (const q of [TALON, [-HAUT, ORTEIL[1] - 0.016]])
      bas = Math.min(bas, w.set(0, q[0], q[1]).applyQuaternion(m['pied' + c]).y);
    C.y = Math.max(C.y, -bas);
    S.jambe(c, C, H.set(s * mele(0.34, 0.1, va), 0, 1), m['pied' + c].clone());
    m['orteil' + c].copy(eu(o, -s * ouvre, 0));
    /* le bras part à l'opposé de la jambe */
    m['clav' + c].copy(m.buste);
    const B = (BRAS(v) * Math.PI) / 180,
      k = -Math.cos(TAU * (ph - 0.03)) * s,
      al = B * k - 0.16 * course,
      f = al + ((COUDE(v) + (6 + 14 * course) * k * va) * Math.PI) / 180,
      dehors = mele(0.36, 0.2, course),
      Q = eu(pente, m.buste.y * 1.2, -roule),
      d1 = v3(s * dehors, -Math.cos(al), Math.sin(al))
        .applyQuaternion(Q)
        .normalize(),
      d2 = v3(s * mele(0.1, -0.3, course), -Math.cos(f), Math.sin(f))
        .applyQuaternion(Q)
        .normalize();
    if (!bras) continue;
    S.vise('bras' + c, d1, w.copy(d2).lerp(H.set(-s * 0.25, 0.1, 1), 1 - course));
    S.vise(
      'avbras' + c,
      d2,
      w
        .copy(d1)
        .negate()
        .lerp(H.set(-s * 0.25, 0.1, 1), 1 - course),
    );
    m['coude' + c].copy(m['bras' + c]).slerp(m['avbras' + c], 0.5);
    m['main' + c].copy(m['avbras' + c]).multiply(eu(0, 0, -s * 0.06));
    m['doigts' + c].copy(m['main' + c]).multiply(eu(0, 0, -s * mele(0.1, 0.55, course)));
  }
  return S;
}
/* il marche derrière son chariot, les deux mains sur la poignée : y sa hauteur, z devant lui, x la moitié de sa largeur */
export function pousse(S, o, { x = 0.175, y = 0.837, z = 0.42 } = {}) {
  foulee(S, { ...o, elan: 2.2, bras: 0 });
  tient(S, x, y, z, 0.16);
}
/* assis au volant : le siège sous lui, les pieds de chaque côté du moteur. tr : le moteur le secoue */
export function assis(S, { siege = 0.605, x = 0.115, y = 0.93, z = 0.343, regard = [0, 0], tr = 0 } = {}) {
  const m = S.m;
  S.bassin.set(0, siege + 0.092 + tr, 0.02);
  m.bassin.copy(eu(-0.16, 0, 0));
  m.dos.copy(eu(0.0, 0, 0));
  m.buste.copy(eu(0.1, 0, 0));
  m.cou.copy(eu(0.08 + regard[1] * 0.4, regard[0] * 0.45, 0));
  m.tete.copy(eu(0.02 + regard[1], regard[0], 0));
  for (const [c, s] of [
    ['G', 1],
    ['D', -1],
  ]) {
    S.jambe(c, v3(s * 0.205, siege - 0.2, 0.46), v3(s * 0.3, 1, 0.6), eu(-0.1, s * 0.1, 0));
    m['clav' + c].copy(m.buste);
  }
  tient(S, x, y, z, 0.5);
}
/* les deux mains fermées sur une barre ou un volant */
function tient(S, x, y, z, ecarte) {
  for (const [c, s] of [
    ['G', 1],
    ['D', -1],
  ]) {
    S.brasVers(c, v3(s * x, y, z - 0.05), v3(s * ecarte, -1, -0.35), v3(0, 0.3, 1), v3(-s * 0.7, 1, 0.2));
    S.m['main' + c].copy(S.m['avbras' + c]).multiply(eu(0, 0, -s * 0.35));
    S.m['doigts' + c].copy(S.m['main' + c]).multiply(eu(0, 0, -s * 1.1));
  }
}
