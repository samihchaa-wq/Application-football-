/* Le jonglage. Chaque geste est un écart à la posture prête, calculé d'avance avec la vraie pesanteur : on additionne ces écarts, donc tout s'enchaîne.
   Une possession : une réception, des gestes, un renvoi. Le ballon vole librement d'un point de contact au suivant. */
import * as T from 'three';
import { Squelette } from './poses.js';
import { Articule } from './jongle.js';
const HAUT = new T.Vector3(0, 1, 0),
  G = 9.81,
  RB = 0.11,
  MB = 0.43,
  NQ = 52,
  v3 = (x = 0, y = 0, z = 0) => new T.Vector3(x, y, z),
  doux = (a, b, x) => {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * (3 - 2 * t);
  },
  soie = (a, b, x) => {
    const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
    return t * t * t * (10 + t * (6 * t - 15));
  },
  rad = Math.PI / 180;
/* là, la tête s'écarte ou vient au ballon : ce n'est pas qu'un regard */ const TETE = {
  front: 1,
  epaules: 1,
  epaule: 1,
  nuque: 1,
  poitrine: 1,
  tete: 1,
  teteSautee: 1,
};
/* épaisseur de la jambe sous le genou, tous les 4 cm à partir de 8 cm */ const TIBIA = [
  0.071, 0.074, 0.074, 0.062, 0.057, 0.05, 0.047, 0.06,
];
const SEM = [
  [0, -0.055, -0.1118],
  [0, 0.108, -0.1118],
  [1, 0.198, -0.1055],
]; /* sous la chaussure, depuis la cheville : talon, avant, pointe */
/* ballon tenu : le corps bouge un rien pour garder l'équilibre */ const EQUILIBRE = { front: 0.3, pose: 0.22 };
const UNS = [1, 1];
/* le ballon s'appuie là-dessus : les bras ne changent pas */ const EPAULES = {
  epaule: 1,
  epaules: 1,
  nuque: 1,
  poitrine: 1,
};
/* ---------- le fil : tout l'échange est tendu d'un bout à l'autre. On garde le geste au moment où il touche le ballon ; ailleurs, le corps prend le chemin le plus souple au lieu de repasser par la posture prête */
const HF = 0.025,
  GR = [
    [0, 3],
    [12, 18],
    [18, 27],
    [35, 44],
    [27, 35],
    [44, 52],
    [3, 12],
  ]; /* bassin, tête, bras gauche, bras droit, jambe gauche, jambe droite, dos */
/* vitesse des mouvements gardés, en allers-retours par seconde : au repos, puis autour d'une touche */
/* en attendant, il ne se redresse jamais tout à fait */ const ATT = 0.7;
const LIBRE = [1.8, 1.8, 0.85, 0.85, 3.2, 3.2, 1.5],
  VIF = { tronc: 3.2, dos: 2.4, tete: 4.5, bras: 1.5, jambe: 9, autre: 5, saut: 8 };
const SAUT = { teteSautee: 1, talonSaute: 1, tourSaute: 1, toupie: 1 },
  TENU = { front: 1, pose: 1, nuque: 1 };
/* il plie les jambes, puis pousse */ const HAUT_ = { tete: 1.5, poitrine: 1.0, epaule: 0.8 };
/* bras de jeu : un peu ouverts, coudes pliés */ const BRAS = [
  [20, 9],
  [21, -3],
  [22, 11],
  [23, 6],
].map(([i, a]) => [i, a * rad]);
/* un bras se déroule : l'épaule part, le coude suit, puis l'avant-bras et la main (retards en secondes) */
const TRAINE = [
    [20, 0.012],
    [21, 0.022],
    [22, 0.036],
    [23, 0.052],
    [24, 0.066],
    [25, 0.08],
    [26, 0.08],
  ],
  RET = 0.1,
  /* le temps laissé pour préparer la suite par morceaux */ TARD = 0.2,
  LOTS = (() => {
    const L = new Map(),
      pris = {};
    for (const [i, d] of TRAINE) {
      if (!L.has(d)) L.set(d, []);
      L.get(d).push(i, i + 17);
      pris[i] = pris[i + 17] = 1;
    }
    const z = [];
    for (let i = 0; i < NQ; i++) if (!pris[i]) z.push(i);
    return [[0, z], ...L];
  })();
/* la main est souple : elle traîne un peu derrière l'avant-bras, puis le rattrape */ const SOUPLE = {
  w: 24,
  z: 0.55,
  max: 0.4,
};
/* ---------- la réserve de gestes */
export class Banque {
  constructor(D) {
    this.D = D;
    this.U = {};
    this.plus(D);
  }
  /* les gestes sont rangés par niveau : on n'ajoute que ceux dont on a besoin */
  plus(D) {
    for (const x of D.U) this.U[x.n] = x;
  }
  /* ajoute w fois le geste n, à x secondes de sa première touche ; du pied gauche, c'est le même en miroir */
  ajoute(o, n, x, w, c, tete = 1, br = UNS) {
    const U = this.U[n],
      h = this.D.h,
      y = x + U.av;
    if (y <= 0 || y >= U.d || !w) return;
    const k = Math.min(Math.floor(y / h + 1e-9), U.k - 4),
      u = y / h - k,
      u2 = u * u,
      u3 = u2 * u,
      e = (w * U.e * 1e-4) / 6,
      b0 = (1 - u) ** 3 * e,
      b1 = (3 * u3 - 6 * u2 + 4) * e,
      b2 = (-3 * u3 + 3 * u2 + 3 * u + 1) * e,
      b3 = u3 * e,
      V = U.V,
      a = k * NQ,
      p = this.D.perm,
      s = this.D.sg;
    if (c === 'G')
      for (let i = 0; i < NQ; i++) {
        const j = a + p[i];
        o[i] +=
          (b0 * V[j] + b1 * V[j + NQ] + b2 * V[j + 2 * NQ] + b3 * V[j + 3 * NQ]) *
          s[i] *
          (i > 11 && i < 18 ? tete : i > 17 && i < 27 ? br[0] : i > 34 && i < 44 ? br[1] : 1);
      }
    else
      for (let i = 0, j = a; i < NQ; i++, j++)
        o[i] +=
          (b0 * V[j] + b1 * V[j + NQ] + b2 * V[j + 2 * NQ] + b3 * V[j + 3 * NQ]) *
          (i > 11 && i < 18 ? tete : i > 17 && i < 27 ? br[0] : i > 34 && i < 44 ? br[1] : 1);
  }
}
/* ---------- les gestes : nom, niveau, rôles possibles, côté du pied d'avant et d'après (m : le même, a : l'autre) */
export const GESTES = {
  pied: { nom: 'Pied', niv: 1, r: 1, g: 1, v: 1, av: 'a', ap: 'a' },
  interieur: { nom: 'Intérieur', niv: 2, u: 'inter', r: 1, g: 1, v: 1, av: 'a', ap: 'a' },
  cuisse: { nom: 'Cuisse', niv: 3, u: 'cuisse', r: 1, g: 1, v: 1, av: 'a', ap: 'a' },
  tete: { nom: 'Tête', niv: 3, u: 'tete', r: 1, g: 1, v: 1, av: 'a', ap: 'a' },
  exterieur: { nom: 'Extérieur', niv: 4, u: 'exter', r: 1, g: 1, v: 1, av: 'a', ap: 'a', bas: 1 },
  poitrine: { nom: 'Poitrine', niv: 4, u: 'poitrine', r: 1, av: 'a', ap: 'a' },
  epaule: { nom: 'Épaule', niv: 4, u: 'epaule', r: 1, g: 1, v: 1, av: 'm', ap: 'm', bas: 1 },
  talon: { nom: 'Talonnade', niv: 4, u: 'talon', r: 1, g: 1, v: 1, av: 'm', ap: 'm', bas: 1 },
  pigeon: { nom: 'Aile de pigeon', niv: 4, u: 'pigeon', r: 1, g: 1, v: 1, av: 'm', ap: 'm', bas: 1 },
  tour: { nom: 'Tour du monde', niv: 4, u: 'tour', r: 1, g: 1, v: 1, av: 'a', ap: 'a' },
  inverse: { nom: 'Tour inversé', niv: 4, u: 'inverse', r: 1, g: 1, v: 1, av: 'a', ap: 'a' },
  sol: { nom: 'Pied au sol', niv: 4, u: 'sol', r: 1, g: 1, av: 'a', ap: 'm', bas: 1 },
  double: { nom: 'Double tour', niv: 5, u: 'double', r: 1, g: 1, v: 1, av: 'a', ap: 'a' },
  deux: { nom: 'Tours des deux pieds', niv: 5, u: 'tour', g: 1, av: 'a', ap: 'a', n: 2 },
  tourSaute: { nom: 'Tour sauté', niv: 5, u: 'tourSaute', g: 1, av: 'a', ap: 'a' },
  toupie: { nom: 'Tour sur lui-même', niv: 5, u: 'toupie', g: 1, av: 'a', ap: 'a', n: 2 },
  front: {
    nom: 'Sur le front',
    niv: 5,
    u: 'front',
    r: 1,
    g: 1,
    v: 1,
    av: 'a',
    ap: 'a',
    bas: 1,
    /* bloqué, puis remis de la tête */ nv: 2,
  },
  epaules: { nom: 'Épaule à épaule', niv: 5, u: 'epaules', g: 1, av: 'm', ap: 'a', bas: 1, n: 2 },
  pose: { nom: 'Ballon posé', niv: 5, u: 'pose', r: 1, g: 1, v: 1, av: 'a', ap: 'a', bas: 1 },
  nuque: { nom: 'Nuque', niv: 5, u: 'nuque', r: 1, g: 1, av: 'a', ap: 'a', bas: 1 },
  croise: { nom: 'Croisé', niv: 5, u: 'croise', r: 1, g: 1, v: 1, av: 'a', ap: 'a', bas: 1 },
  teteSautee: { nom: 'Tête sautée', niv: 5, u: 'teteSautee', r: 1, v: 1, av: 'a', ap: 'a', bas: 1 },
  talonSaute: { nom: 'Talonnade sautée', niv: 5, u: 'talonSaute', g: 1, v: 1, av: 'm', ap: 'm', bas: 1 },
  aveugle: { nom: 'Sans regarder', niv: 5, v: 1, av: 'a', ap: 'a' },
};
/* au niveau 5, ce qui en jette sort plus souvent */ const LOURD = {
  double: 4,
  deux: 6,
  tourSaute: 6,
  toupie: 6,
  front: 3.5,
  nuque: 3.5,
  epaules: 5,
};
/* du pied, tout simplement */ const SIMPLE = { pied: 1, aveugle: 1 };
const COTE = { talon: 1, talonSaute: 1, pigeon: 1, exterieur: 1, epaule: 1 };
/* un tour, sous toutes ses formes : il commence et finit sur le pied */ const TOUR = {
  tour: 1,
  inverse: 1,
  double: 1,
  deux: 1,
  tourSaute: 1,
  toupie: 1,
};
/* le pied au sol reçoit aussi un ballon qui tombe de plus haut */ const TOMBE = {
  tete: 1,
  cuisse: 1,
  poitrine: 1,
  epaule: 1,
};
/* combien de jongles compte une figure */ const n_ = (k) => GESTES[k]?.n || 1,
  compte = (L) => L.reduce((a, k, i) => a + ((i && i === L.length - 1 && GESTES[k].nv) || n_(k)), 0);
/* bas : avant et après, le ballon doit passer par un pied */
const colle = (a, b) =>
  !(
    (GESTES[a].bas && !SIMPLE[b]) ||
    (GESTES[b].bas && a !== 'pied' && !(b === 'sol' && TOMBE[a])) ||
    (b === 'tete' && (a === 'interieur' || a === 'poitrine')) ||
    (a === 'tete' && b === 'interieur')
  );
/* une possession, avec un pied glissé là où deux gestes ne se suivent pas */
const suite = (L) => {
  const N = [L[0]];
  for (let i = 1; i < L.length; i++) {
    if (!colle(N[N.length - 1], L[i])) N.push('pied');
    N.push(L[i]);
  }
  return N;
};
/* ces choix tiennent-ils dans le nombre de jongles du niveau ? */
export const tient = (n, V) => compte(suite([V.r || 'pied', ...(V.g ? [V.g] : []), V.v || 'pied'])) <= n;
/* ce que chaque niveau sait faire, pour un rôle : le plus nouveau d'abord */
export const permis = (n, role) =>
  Object.keys(GESTES)
    .filter((k) => GESTES[k][role] && GESTES[k].niv <= n)
    .sort((a, b) => GESTES[b].niv - GESTES[a].niv);
export const LIEU = {
  pied: [-0.118, 0.352, 0.492],
  interieur: [-0.03, 0.47, 0.43],
  exterieur: [-0.4, 0.47, 0.3],
  cuisse: [-0.125, 0.985, 0.385],
  tete: [0, 1.775, 0.17],
  poitrine: [0, 1.285, 0.335],
  epaule: [-0.19, 1.462, 0.02],
  talon: [-0.325, 0.7, -0.42],
  pigeon: [-0.5, 0.7, -0.1],
  tour: [-0.13, 0.33, 0.51],
  inverse: [-0.13, 0.33, 0.51],
  double: [-0.13, 0.33, 0.51],
  tourSaute: [-0.13, 0.33, 0.51],
  toupie: [-0.118, 0.357, 0.512],
  sol: [-0.153, 0.247, 0.389],
  front: [0, 1.77, -0.17],
  epaules: [-0.19, 1.462, 0.02],
  pose: [-0.12, 0.5, 0.5],
  nuque: [0, 1.33, 0.27],
  croise: [0.27, 0.42, 0.42],
  teteSautee: [0, 1.945, 0.2],
  talonSaute: [-0.325, 0.91, -0.4],
  aveugle: [-0.118, 0.352, 0.492],
};
const VOL = {
  sol: { pied: 0.49 },
  front: { pied: 0.97 },
  epaules: { pied: 0.66 },
  pied: {
    sol: 0.94,
    front: 0.98,
    epaules: 0.75,
    pose: 0.55,
    nuque: 1.02,
    croise: 0.62,
    teteSautee: 1.0,
    talonSaute: 1.12,
    pied: 0.55,
    interieur: 0.57,
    exterieur: 0.58,
    cuisse: 0.62,
    tete: 0.82,
    epaule: 0.75,
    talon: 1.06,
    pigeon: 0.74,
    tour: 0.55,
    inverse: 0.55,
  },
  interieur: {
    pied: 0.57,
    interieur: 0.6,
    cuisse: 0.62,
    tete: 0.82,
    epaule: 0.76,
    tour: 0.57,
    inverse: 0.57,
    exterieur: 0.58,
    talon: 1.06,
    pigeon: 0.74,
  },
  exterieur: { pied: 0.6, interieur: 0.6, cuisse: 0.64, tete: 0.84 },
  cuisse: { sol: 0.72, pied: 0.6, cuisse: 0.5, tete: 0.64, interieur: 0.58, exterieur: 0.6 },
  tete: { sol: 0.7, pied: 0.73, tete: 0.48, cuisse: 0.6, interieur: 0.7, exterieur: 0.7 },
  epaule: { sol: 0.69, pied: 0.66, interieur: 0.66 },
  talon: { pied: 1.05, interieur: 1.05 },
  pigeon: { pied: 0.8, interieur: 0.8 },
  pose: { pied: 0.55 },
  nuque: { pied: 0.96 },
  croise: { pied: 0.6 },
  teteSautee: { pied: 0.82 },
  talonSaute: { pied: 1.1 },
  poitrine: { sol: 0.64, pied: 0.62, interieur: 0.6, cuisse: 0.48, exterieur: 0.62, tete: 0.6 },
};
const vol = (a, b) => {
  if (TOUR[a] || a === 'aveugle') a = 'pied';
  if (TOUR[b] || b === 'aveugle') b = 'pied';
  return (VOL[a] && VOL[a][b]) || 0.7;
};
export const AMI = {
    tour: 1,
    inverse: 1,
    double: 1,
    front: 0.86,
    pose: 1.0,
    croise: 1.0,
    teteSautee: 0.84,
    talonSaute: 1.25,
    aveugle: 1.0,
    pied: 1.0,
    interieur: 1.0,
    exterieur: 1.0,
    cuisse: 0.97,
    tete: 0.86,
    epaule: 0.92,
    talon: 1.2,
    pigeon: 1.08,
    poitrine: 1,
  },
  DEPUIS = {
    tour: 1.02,
    inverse: 1.02,
    double: 1.02,
    front: 1.08,
    sol: 1.02,
    pose: 1.02,
    croise: 1.02,
    nuque: 1.35,
    teteSautee: 1.0,
    pied: 1.02,
    interieur: 1.02,
    exterieur: 1.02,
    cuisse: 1.06,
    tete: 1.08,
    epaule: 1.08,
    poitrine: 1.02,
    talon: 1.3,
    pigeon: 1.08,
  };
export class Jeu {
  constructor(S, D, o = {}) {
    this.S = S;
    this.S2 = new Squelette(S.a);
    this.S3 = new Squelette(S.a);
    this.D = D;
    this.B = o.banque || new Banque(D);
    this.A = new Articule(D);
    this.q = new Float64Array(NQ);
    this.p = new Float64Array(NQ);
    this.p3 = new Float64Array(NQ);
    this.g = o.graine || ((Math.random() * 1e9) | 0) + 1;
    this.al = () => {
      this.g = (this.g * 16807) % 2147483647;
      return this.g / 2147483647;
    };
    this.t = 0;
    this.az = 0;
    this.loin = o.loin || 4;
    this.niv = o.niveau || 1;
    this.veut = { r: null, g: null, v: null };
    this.L = [];
    this.E = [];
    this.toison = this.toisonF = 0;
    this.bal = { p: v3(), q: new T.Quaternion(), v: v3(), n: v3(0, 1, 0), vu: true };
    this.w = v3(-4, 0, 0);
    this.dq = new T.Quaternion();
    this.ax = v3();
    this.vieux = [];
    this.montre = null;
    this.compte = 0;
    /* où sont posés les pieds : la même place dans toutes les postures */
    this.A.pose(this.S2, D.M);
    this.sol = {};
    this.dO = {};
    for (const c of ['G', 'D']) this.dO[c] = S.r['orteil' + c].clone().sub(S.r['pied' + c]);
    for (const c of ['G', 'D'])
      this.sol[c] = { p: this.S2.ou('pied' + c), q: this.S2.m['pied' + c].clone(), o: this.S2.m['orteil' + c].clone() };
    this.k = [
      v3(),
      v3(),
      v3(),
      v3(),
      v3(),
      v3(),
      v3(),
      new T.Quaternion(),
      new T.Quaternion(),
      new T.Quaternion(),
      new T.Quaternion(),
      v3(),
      v3(),
    ];
    this.rho = { x: 0, z: 0, r: 0 };
    this.ici = {};
    this.puls = [];
    this.fil = null;
    this.ou = [0, 0];
    /* dans la ronde : le repère où il se tient (ronde.js). Seul, il n'en a pas besoin */ this.but = null;
    if (o.repere) this.installe(0, o.repere);
    else {
      this.zero();
      this.pousse(0.9);
    }
  }
  /* ---------- les pas : un pied levé ne retombe jamais tout à fait au même endroit. Quand la passe part, il fait deux petits pas pour se placer sous le ballon ; après son renvoi, il se remet */
  marche(X, de) {
    const al = () => this.al() * 2 - 1,
      P = this.pas,
      aut = { G: 'D', D: 'G' },
      V = [];
    for (const x of X)
      for (const [f, a, b] of this.B.U[x.u[0][0]].air)
        V.push({ c: f ? aut[x.c] : x.c, a: x.t + a, b: x.t + b, k: x.k });
    V.sort((p, q) => p.a - q.a);
    /* deux levées qui se touchent n'en font qu'une */
    const W = [];
    for (const v of V) {
      const d = W.filter((w) => w.c === v.c).pop();
      if (d && v.a < d.b + 0.06) ((d.b = Math.max(d.b, v.b)), (d.k = v.k));
      else W.push({ ...v });
    }
    /* le ballon revient déjà : pas le temps de ramener ses pieds, il se place tout de suite */
    for (const L of [P.G, P.D]) {
      const n = L[L.length - 1];
      if (n.fin && W.length && n.a > this.t + 0.05 && n.b > W[0].a - 0.65) L.pop();
    }
    /* les moments où les deux pieds sont au sol */
    let libre = Math.max(P.G[P.G.length - 1].b, P.D[P.D.length - 1].b, this.t);
    const T = [];
    W.forEach((w, i) => {
      const g = w.a - libre;
      {
        if (!i) this[this.but ? 'vient' : 'attend'](T, libre + 0.05, w.a, de, w.c);
        else if (g > 0.4) this.petits(T, libre + 0.04, w.a - 0.04, aut[w.c]);
      }
      T.push(w);
      libre = Math.max(libre, w.b);
    });
    /* le ballon parti, il ramène ses pieds sous lui */ {
      const w = W[W.length - 1];
      if (w) {
        const c = aut[w.c],
          l = 0.28 + 0.06 * this.al(),
          a = libre + 0.03 + 0.07 * this.al(),
          v = [this.ou[0] * 0.45 + 0.03 * al(), this.ou[1] * 0.3 + 0.03 * al()];
        T.push({ c, a, b: a + l, h: 0.032 + 0.014 * this.al(), vers: v, fin: 1 });
        if (this.al() < 0.65)
          T.push({
            c: w.c,
            a: a + l + 0.02 + 0.06 * this.al(),
            b: a + 2 * l + 0.06 + 0.03 * this.al(),
            h: 0.028 + 0.014 * this.al(),
            vers: v,
            fin: 1,
          });
      }
    }
    T.sort((p, q) => p.a - q.a);
    for (const w of T) {
      const L = P[w.c],
        v = L[L.length - 1],
        o = P[aut[w.c]],
        u = o[o.length - 1],
        s = w.c === 'G' ? 1 : -1,
        k = w.h ? 1.25 : 1,
        m = w.vers || this.ou;
      let x = m[0] + 0.35 * (v.x - m[0]) + 0.022 * k * al(),
        z = m[1] + 0.35 * (v.z - m[1]) + 0.03 * k * al(),
        q = 0.35 * v.r + 0.085 * k * al();
      if (w.vers) this.ou = w.vers;
      if (w.k === 'sol') {
        x = v.x;
        z = v.z;
        q = v.r;
      } else {
        const e = (x - u.x) * s,
          l = w.vers ? 0.15 : 0.04,
          y = w.vers ? 0.12 : 0.036;
        if (e < -0.01) x = u.x - 0.01 * s;
        else if (e > l) x = u.x + l * s;
        z = Math.max(u.z - y, Math.min(u.z + y, z));
      }
      L.push({ a: w.a, b: w.b, h: w.h || 0, x, z, r: q, f: w.f || this.but, fin: w.fin });
    }
    for (const c of ['G', 'D']) while (P[c].length > 3 && P[c][1].b < this.t - 4) P[c].shift();
  }
  petits(T, a, b, c) {
    if (this.al() < 0.8) {
      const l = Math.min(0.27 + 0.07 * this.al(), b - a),
        x = a + (b - a - l) * (0.25 + 0.5 * this.al());
      T.push({ c, a: x, b: x + l, h: 0.03 + 0.016 * this.al() });
    }
  }
  /* a : il est libre ; b : il lève le pied c pour recevoir ; de : la passe part */
  attend(T, a, b, de, c) {
    const o = c === 'G' ? 'D' : 'G',
      s = c === 'G' ? 1 : -1,
      d = () => 0.23 + 0.05 * this.al(),
      l2 = d(),
      l1 = d(),
      e2 = b - 0.05 - 0.05 * this.al(),
      s2 = e2 - l2,
      s1 = s2 - l1 - 0.01 - 0.03 * this.al(),
      [x0, z0] = this.ou;
    let fin = b;
    if (s2 > a) {
      /* d'abord le pied du côté où il va, puis l'autre le rejoint */ const x = Math.max(
          -0.11,
          Math.min(0.11, x0 + s * (0.01 + 0.1 * this.al())),
        ),
        z = Math.max(-0.09, Math.min(0.09, z0 * 0.3 + 0.09 * (this.al() * 2 - 1))),
        v = [x, z],
        h = () => 0.036 + 0.016 * this.al();
      if (s1 > a) {
        T.push({ c, a: s1, b: s1 + l1, h: h(), vers: v });
        fin = s1;
      } else fin = s2;
      T.push({ c: o, a: s2, b: e2, h: h(), vers: v });
    }
    this.dansotte(T, a, fin, c);
  }
  /* le ballon est loin : il se remet, puis passe son poids d'un pied sur l'autre */
  dansotte(T, a, fin, c, f) {
    let t = a + 0.04 + 0.1 * this.al(),
      q = c;
    while (t + 0.42 < fin) {
      const l = 0.29 + 0.07 * this.al();
      T.push({ c: q, a: t, b: t + l, h: 0.022 + 0.016 * this.al(), f });
      if (this.al() < 0.88) q = q === 'G' ? 'D' : 'G';
      t += l + 0.12 + 0.34 * this.al();
    }
  }
  /* le corps suit ses pieds */
  racine(t) {
    const R = this.rho;
    R.x = R.z = R.r = 0;
    for (const c of ['G', 'D']) {
      const L = this.pas[c];
      let i = L.length - 1;
      while (i > 0 && L[i].a - 0.05 > t) i--;
      const n = L[i],
        v = L[i - 1] || n,
        s = doux(n.a - 0.05, n.b + 0.07, t);
      R.x += 0.5 * (v.x + (n.x - v.x) * s);
      R.z += 0.5 * (v.z + (n.z - v.z) * s);
      R.r += 0.3 * (v.r + (n.r - v.r) * s);
    }
    return R;
  }
  /* où est la place d'un pied, et le petit pas en cours : u avance de 0 à 1 */
  place(c, t) {
    const L = this.pas[c],
      o = this.ici;
    let i = L.length - 1;
    while (i > 0 && L[i].a > t) i--;
    const n = L[i],
      v = L[i - 1] || n,
      u = i && t < n.b ? (t - n.a) / (n.b - n.a) : 1;
    o.u = n.h ? u : 1;
    o.h = n.h;
    const s = n.h ? soie(0.05, 0.96, u) : u < 0.5 ? 0 : 1,
      p = this.but ? this.vue(v, c, this.pv) : v,
      q = this.but ? this.vue(n, c, this.pn) : n;
    o.x = p.x + (q.x - p.x) * s;
    o.z = p.z + (q.z - p.z) * s;
    o.r = p.r + (q.r - p.r) * s;
    return o;
  }
  /* un pied posé ne glisse pas : la jambe se plie juste ce qu'il faut pour qu'il reste à sa place */
  zero() {
    const p = () => [{ a: -9, b: -9, h: 0, x: 0, z: 0, r: 0, f: this.but }];
    this.pas = { G: p(), D: p() };
  }
  /* autour du ballon, le corps peut être souple mais pas le pied : il suit au millimètre le chemin calculé */
  exact(c, t) {
    let k = 0;
    for (const x of this.L) {
      if (x.c !== c || t < x.t - 0.3 || t > x.fin + 0.28) continue;
      const o = this.B.U[x.u[0][0]].L[0].os;
      if (!/^(pied|orteil)/.test(o)) continue;
      k = Math.max(k, soie(x.t - 0.29, x.t - 0.13, t) * (1 - soie(x.fin + 0.11, x.fin + 0.27, t)));
    }
    if (k > 0 && this.t3 !== t) {
      this.t3 = t;
      this.A.pose(this.S3, this.corps(t, this.p3, 0, 1));
    }
    return k;
  }
  plante(S, t) {
    const [H, K, C, N, u, w, a, q, r, qs, os, pp, ax] = this.k,
      m = S.m;
    if (this.but) this.repere(t);
    for (const c of ['G', 'D']) {
      let p = 1;
      for (const x of this.L) {
        for (const [n] of x.u)
          for (const [f, d0, d1] of this.B.U[n].air) {
            if (f ? c !== x.c : c === x.c)
              /* après un saut, le pied d'appui revient chercher le sol plus tôt */ p = Math.min(
                p,
                1 -
                  (f ? soie(x.t + d0 - 0.04, x.t + d0 + 0.11, t) : doux(x.t + d0 - 0.03, x.t + d0 + 0.07, t)) *
                    (1 - (f ? soie(x.t + d1 - 0.13, x.t + d1 + 0.04, t) : doux(x.t + d1 - 0.07, x.t + d1 + 0.03, t))),
              );
          }
      }
      let leve = 0;
      const s = this.sol[c],
        T_ = 'tibia' + c,
        Q = 'cuisse' + c;
      S.ou(Q, H);
      S.ou(T_, K);
      S.ou('pied' + c, C);
      N.copy(C);
      const jeu = this.exact(c, t);
      if (jeu > 0) {
        const R = this.S3;
        R.ou('pied' + c, pp);
        N.lerp(pp, jeu);
        m['pied' + c].slerp(R.m['pied' + c], jeu);
        m['orteil' + c].slerp(R.m['orteil' + c], jeu);
      }
      if (p > 0) {
        const e = this.place(c, t),
          b = (c === 'G' ? 1 : -1) * 0.38653;
        q.setFromAxisAngle(HAUT, e.r);
        qs.copy(q).multiply(s.q);
        os.copy(q).multiply(s.o);
        /* un petit pas : le talon part d'abord, l'avant du pied se repose le premier */
        if (e.u < 1) {
          const y = e.u,
            h = e.h * soie(0.06, 0.52, y) * (1 - soie(0.46, 0.97, y)) * 1.02,
            f = rad * (6 + 240 * e.h) * soie(0, 0.46, y) * (1 - soie(0.44, 1, y));
          w.set(b * 0.108, -0.1118, 0.92228 * 0.108).applyQuaternion(qs);
          pp.copy(s.p).add(w);
          pp.x += e.x;
          pp.z += e.z;
          pp.y += h;
          ax.set(b, 0, 0.92228).applyQuaternion(qs);
          ax.y = 0;
          ax.normalize();
          u.set(ax.z, 0, -ax.x);
          r.setFromAxisAngle(u, f);
          w.applyQuaternion(r);
          pp.sub(w);
          qs.premultiply(r);
          r.setFromAxisAngle(u, f * soie(0.05, 0.45, y) * (1 - soie(0.55, 0.98, y)));
          os.premultiply(r);
        } else {
          pp.copy(s.p);
          pp.x += e.x;
          pp.z += e.z;
        }
        /* il se pose par-dessus : tant qu'il n'est pas à sa place, il reste un peu en l'air, sinon il glisserait */
        N.lerp(pp, p);
        if (p < 1) {
          const d = Math.hypot(N.x - pp.x, N.z - pp.z);
          leve = 0.022 * Math.tanh((d * 0.42) / 0.022) * soie(0, 0.5, p);
        }
        m['pied' + c].slerp(qs, p);
        m['orteil' + c].slerp(os, p);
      }
      /* un pied tenu au sol ailleurs qu'à sa place : le talon posé quand le ballon rebondit dessus */
      for (const x of this.L) {
        const U = this.B.U[x.u[0][0]];
        if (!U.pose || x.c !== c) continue;
        const [d0, d1, P, Q1, O1] = U.pose,
          k = soie(x.t + d0 - 0.13, x.t + d0 + 0.06, t) * (1 - soie(x.t + d1 - 0.1, x.t + d1 + 0.12, t));
        if (k <= 0) continue;
        const g = c === 'G' ? -1 : 1,
          R = this.rho;
        q.setFromAxisAngle(HAUT, R.r);
        /* le ballon tombe de haut : il avance un peu le pied, pour qu'il ne frôle pas le genou */ pp.set(
          P[0] * g,
          P[1],
          P[2] + (TOMBE[x.pre.k] ? 0.045 : 0),
        );
        S.ou('bassin', ax);
        ax.x -= R.x;
        ax.z -= R.z;
        ax.y = 0;
        pp.sub(ax).applyQuaternion(q).add(ax);
        pp.x += R.x;
        pp.z += R.z;
        p = Math.max(p, 1e-6);
        /* il avance le pied d'un petit pas, il ne le traîne pas */ leve = Math.max(
          leve,
          0.045 * Math.tanh((Math.hypot(N.x - pp.x, N.z - pp.z) * 0.42) / 0.045) * 4 * k * (1 - k),
        );
        N.lerp(pp, k);
        qs.set(Q1[0], Q1[1] * g, Q1[2] * g, Q1[3]).premultiply(q);
        os.set(O1[0], O1[1] * g, O1[2] * g, O1[3]).premultiply(q);
        m['pied' + c].slerp(qs, k);
        m['orteil' + c].slerp(os, k);
      }
      /* jamais sous le sol : le talon, l'avant du pied, la pointe */
      let bas = 9;
      for (const [b, z, y] of SEM) {
        const os = b ? 'orteil' + c : 'pied' + c,
          x = (c === 'G' ? 1 : -1) * 0.38653 * z;
        w.set(x, y, 0.92228 * z);
        if (b)
          w.sub(this.dO[c])
            .applyQuaternion(m[os])
            .add(u.copy(this.dO[c]).applyQuaternion(m['pied' + c]));
        else w.applyQuaternion(m[os]);
        bas = Math.min(bas, N.y + w.y);
      }
      /* il touche en douceur : pas de choc contre un plancher */ const sd = 0.35 * leve,
        xd = bas - leve,
        dh = leve > 1e-5 ? (xd > 30 * sd ? 0 : leve + sd * Math.log1p(Math.exp(xd / sd)) - bas) : Math.max(0, -bas);
      N.y += dh;
      if (p <= 0 && dh < 1e-4 && !jeu) continue;
      const l1 = S.L.cuisse,
        l2 = S.L.tibia;
      u.copy(N).sub(H);
      let d = u.length();
      u.divideScalar(d);
      /* jamais la jambe tout à fait raide : le genou ne claque pas */ {
        const L = l1 + l2,
          m = 0.982 * L;
        if (d > m) d = m + 0.0135 * L * Math.tanh((d - m) / (0.0135 * L));
      }
      const e = (l1 * l1 - l2 * l2 + d * d) / (2 * d),
        h = Math.sqrt(Math.max(0, l1 * l1 - e * e));
      /* le genou garde le sens de son pli, tourné avec la jambe ; jambe presque droite, il regarde devant */
      a.copy(C).sub(H).normalize();
      w.copy(K).sub(H);
      w.addScaledVector(a, -w.dot(a)).addScaledVector(ax.set(0, 0, 1).applyQuaternion(m.bassin), 0.012);
      w.applyQuaternion(q.setFromUnitVectors(a, u));
      w.addScaledVector(u, -w.dot(u)).normalize();
      a.copy(H).addScaledVector(u, e).addScaledVector(w, h);
      q.setFromUnitVectors(w.copy(K).sub(H).normalize(), u.copy(a).sub(H).normalize());
      m[Q].premultiply(q);
      q.setFromUnitVectors(w.copy(C).sub(K).normalize(), u.copy(N).sub(a).normalize());
      m[T_].premultiply(q);
      m['genou' + c].copy(m[Q]).slerp(m[T_], 0.5);
    }
  }
  /* où est l'ami */
  ami() {
    const a = this.az;
    return v3(this.loin * Math.sin(a), 0.45, this.loin * Math.cos(a));
  }
  /* ---------- on décide la possession : quels gestes, de quel côté */
  permis(role) {
    return Object.keys(GESTES).filter((k) => GESTES[k][role] && GESTES[k].niv <= this.niv && this.existe(k, role));
  }
  existe(k, role) {
    const u = GESTES[k].u;
    if (SIMPLE[k]) return true;
    return !!(this.B.U[u + '_' + role] || this.B.U[u + '_g']);
  }
  pris(L, role) {
    const P = L.map((k) => {
      let w =
        k === 'pied'
          ? role === 'v'
            ? 3
            : role === 'r'
              ? 2.2
              : this.niv > 4
                ? 0.6
                : 1.2
          : GESTES[k].niv === this.niv
            ? this.niv > 4
              ? LOURD[k] || 2
              : 2.2
            : this.niv > 4 && GESTES[k].niv < 4
              ? 0.7
              : 1.2;
      if (this.vieux.includes(k)) w *= k === 'pied' ? 0.8 : 0.25;
      return w;
    });
    let s = P.reduce((a, b) => a + b, 0) * this.al(),
      i = 0;
    while (i < L.length - 1 && (s -= P[i]) > 0) i++;
    return L[i];
  }
  /* passe : les renvois possibles, quand l'ami est loin */
  figures(passe) {
    const n = this.niv,
      V = this.veut;
    if (n === 1) return [['pied', 'rv']];
    /* le premier essai d'un niveau montre ce qu'il a de nouveau */
    const max = n,
      R = this.permis('r'),
      Ge = this.permis('g'),
      Re = passe ? this.permis('v').filter(passe) : this.permis('v'),
      neuf = this.montre && !V.g && tient(n, { ...V, g: this.montre }) ? this.montre : null,
      mil = V.g || neuf;
    for (let essai = 1; ; essai++) {
      const sage = essai > 120,
        r = V.r || (sage ? 'pied' : this.pris(R, 'r')),
        v = V.v || (sage ? 'pied' : this.pris(Re, 'v'));
      let k =
        n === 2
          ? 2
          : mil
            ? Math.min(max, 2 + n_(mil) + Math.floor(this.al() * (max - 1 - n_(mil))))
            : 2 + Math.floor(Math.pow(this.al(), 0.7) * (max - 1));
      k = sage ? (mil ? 3 : 2) : Math.min(k, max);
      if (mil) k -= n_(mil) - 1;
      const c = Math.ceil((k - 1) / 2),
        L = [r];
      for (let i = 1; i < k - 1; i++) L.push(mil && i === c ? mil : mil ? 'pied' : this.pris(Ge, 'g'));
      L.push(v);
      const N = suite(L);
      if (compte(N) > max && essai < 400) continue;
      /* pas deux fois la même figure, et pas que du pied quand il sait faire mieux */
      const sp = N.filter((k) => k !== 'pied');
      if (!sage && (new Set(sp.slice(1)).size < sp.slice(1).length || (N.length > 2 && !sp.length && this.al() < 0.7)))
        continue;
      this.montre = null;
      return N.map((k, i) => [k, i === 0 ? 'r' : i === N.length - 1 ? 'v' : 'g']);
    }
  }
  /* les touches, leur moment et leur côté */
  /* en une fois, ou par petits morceaux entre deux images (decide) */
  pousse(a) {
    this.reste = null;
    for (const _ of this.etapes(a));
  }
  /* o : ce que décide la ronde (ronde.js) : {t, k : la première touche, c : de quel côté, de : d'où vient le ballon, vers(geste, côté, t) : où il repart, passe} */
  *etapes(attente, o) {
    if (o) this.veut = { r: o.k, g: null, v: null };
    const F = this.figures(o?.passe),
      t0 = o ? o.de.t : (this.E.length ? this.E[this.E.length - 1].t : this.t) + attente,
      autre = (c) => (c === 'D' ? 'G' : 'D');
    const bati = (c) => {
      const X = [];
      F.forEach(([k, role]) => {
        const f = GESTES[k],
          p = X[X.length - 1];
        if (p) {
          const fp = GESTES[p.k];
          c =
            p.k === 'tete'
              ? this.al() < 0.5
                ? 'D'
                : 'G'
              : fp.ap === 'm'
                ? p.c
                : f.av === 'm' && p.k !== 'cuisse'
                  ? p.c
                  : autre(p.c);
          if (p.k === 'tete') p.c = autre(c);
        }
        if (k === 'deux') {
          /* un tour d'un pied, puis de l'autre */ X.push({ k: 'tour', fig: k, role, c });
          c = autre(c);
          X.push({ k: 'tour', fig: k, role, c });
        } else X.push({ k, role, c });
      });
      return X;
    };
    /* les gestes de côté se font du côté qu'on voit, si on le demande */
    let X = bati(o?.c || (this.al() < 0.6 ? 'D' : 'G'));
    if (this.vu && !o?.c) {
      const n = (Z) => Z.reduce((a, x) => a + (COTE[x.k] ? (x.c === this.vu ? 1 : -1) : 0), 0),
        Y = bati(autre(X[0].c));
      if (n(Y) > n(X)) X = Y;
    }
    if (this.niv === 1) X[0].role = 'v';
    let t = o ? o.t : t0 + (DEPUIS[X[0].k] || 1) * (0.98 + 0.04 * this.al());
    const de = o ? o.de : { ami: 1, t: t0, P: this.ami() };
    this.E.push(de);
    const U = this.B.U;
    X.forEach((x, i) => {
      if (i) t += vol(X[i - 1].k, x.k) * (0.975 + 0.065 * this.al());
      x.t = t;
      /* combien de temps le geste garde le ballon */ const u =
          !SIMPLE[x.k] && [x.role, 'g', 'v', 'r'].map((r) => U[`${GESTES[x.k].u}_${r}`]).find(Boolean),
        l = u ? u.L[u.L.length - 1] : null;
      x.fin = t = l ? t + (l.fin ?? l.t) : t;
    });
    const fin = o
      ? o.vers(X[X.length - 1].k, X[X.length - 1].c, t)
      : { ami: 1, arrive: 1, t: t + (AMI[X[X.length - 1].k] || 1), P: this.ami() };
    X.forEach((x, i) => {
      x.pre = X[i - 1] || de;
      x.suit = X[i + 1] || fin;
    });
    X.forEach((x) => {
      this.choisit(x);
      x.br = EPAULES[x.k] ? UNS : [0.62 + 0.3 * this.al(), 0.62 + 0.3 * this.al()];
    });
    this.marche(X, de.t);
    for (const x of X) {
      this.L.push(x);
      if (this.passe) this.passe.push(x);
      const l = U[x.u[0][0]].L;
      l.forEach((e, i) => this.E.push({ x, t: x.t + e.t, i, fin: e.fin !== undefined ? x.t + e.fin : undefined }));
    }
    this.E.push(fin);
    this.vieux = F.map((f) => f[0]).slice(-4);
    this.F = F;
    this.debut = de.t;
    this.pouls(X, de, fin);
    yield;
    yield* this.file(o ? t + 2.1 : fin.t + 1.2);
    yield;
    /* les vrais points de contact, une fois tout décidé */
    for (const e of this.E)
      if (e.x && !e.P) {
        e.P = this.contact(e);
        if (e.fin) e.P1 = this.contact({ x: e.x, i: e.i, t: e.fin });
        e.neuf = 1;
      }
    yield;
    for (const e of this.E)
      if (e.neuf) {
        e.neuf = 0;
        if (SIMPLE[e.x.k] || e.x.k === 'sol') this.degage(e);
      }
    yield;
    yield* this.ecarte(X);
  }
  /* le ballon passe près d'un bras : le bras s'ouvre en douceur pour le laisser passer */
  bras(c, b, S) {
    const A = S.ou('bras' + c),
      B = S.ou('avbras' + c),
      C = S.ou('main' + c),
      D = S.ou('doigts' + c)
        .sub(C)
        .multiplyScalar(2.1)
        .add(C),
      w = v3(),
      u = v3();
    let m = 9;
    for (const [P, Q, r] of [
      [A, B, 0.05],
      [B, C, 0.042],
      [C, D, 0.04],
    ]) {
      u.copy(Q).sub(P);
      const k = Math.max(0, Math.min(1, w.copy(b).sub(P).dot(u) / u.lengthSq()));
      m = Math.min(m, w.copy(P).addScaledVector(u, k).distanceTo(b) - r - RB);
    }
    return m;
  }
  /* même chose pour la tête quand le ballon la frôle : crâne, mâchoire, oreilles */
  crane(b, S) {
    const O = S.ou('tete'),
      q = S.m.tete,
      w = v3();
    let m = 9;
    for (const [x, y, z, r] of [
      [0, 0.055, -0.012, 0.112],
      [0, 0.062, 0.03, 0.113],
      [0, -0.055, 0.03, 0.078],
      [0.098, -0.03, -0.012, 0.022],
      [-0.098, -0.03, -0.012, 0.022],
      [0, 0, 0.105, 0.026],
    ])
      m = Math.min(m, w.set(x, y, z).applyQuaternion(q).add(O).distanceTo(b) - r - RB);
    return m;
  }
  *ecarte(X) {
    const Z = this,
      S = this.S2,
      b = this.bz2 || (this.bz2 = { p: v3(), v: v3(), n: v3() }),
      V = this.fil,
      T0 = Math.max(X[0].t - 0.45, this.t + 0.35),
      T1 = X[X.length - 1].fin + 0.45,
      tetes = X.filter((x) => TETE[x.k] && !/^epaule/.test(x.k) && x.k !== 'poitrine');
    const B = [];
    for (let t = T0; t < T1; t += 0.03) {
      this.ballon(t, b);
      if (b.vu && !b.tenu && b.p.y > 0.45 && Math.hypot(b.p.x, b.p.z) < 0.95) B.push([t, b.p.clone()]);
    }
    yield;
    const pres = function* (L, D, I, marge, larg, frein) {
      for (let tour = 0; tour < 7; tour++) {
        if (tour) yield;
        let pire = marge,
          q = null;
        for (const e of L) {
          Z.A.pose(S, Z.suit(e[0], Z.p));
          const d = D(e[1]);
          if (d < pire) {
            pire = d;
            q = e;
          }
        }
        if (!q) return;
        /* de quel côté bouger : ce qui éloigne le plus vite */
        const [t, p] = q,
          g = [],
          P = Z.suit(t, Z.p);
        for (const i of I) {
          const v = P[i];
          P[i] = v + 0.05;
          Z.A.pose(S, P);
          const a = D(p);
          P[i] = v - 0.05;
          Z.A.pose(S, P);
          g.push((a - D(p)) / 0.1);
          P[i] = v;
        }
        frein(g);
        const n = g.reduce((a, x) => a + x * x, 0);
        if (n < 1e-4) return;
        const k = Math.min(0.55 / Math.sqrt(n), (marge + 0.006 - pire) / n);
        for (let j = 9; j < V.n; j++) {
          const u = ((V.i0 + j) * HF - t + 0.02) / larg;
          if (Math.abs(u) >= 1) continue;
          const e = (1 - u * u) ** 3 * k;
          I.forEach((i, z) => {
            V.C[j * NQ + i] += g[z] * e;
          });
        }
      }
    };
    /* en levant le bras plutôt qu'en croisant */
    const Bb = B.filter((e) => e[1].y < 1.65);
    for (const c of ['G', 'D']) {
      const o = c === 'G' ? 0 : 17;
      yield* pres(
        Bb,
        (p) => this.bras(c, p, S),
        [20 + o, 21 + o, 23 + o],
        0.035,
        0.42,
        (g) => {
          if (g[0] < 0) g[0] *= 0.35;
        },
      );
      yield;
    }
    yield* pres(
      B.filter(
        ([t, p]) =>
          p.y > 1.2 &&
          !tetes.some((x) => t > x.t - (x.k === 'nuque' ? 0.3 : 0.12) && t < x.fin + (x.k === 'nuque' ? 0.3 : 0.12)),
      ),
      (p) => this.crane(p, S),
      [12, 13, 15, 16],
      0.014,
      0.34,
      () => {},
    );
  }
  lieu(e) {
    if (e.P && e.ami) return (e.pres || e.P).clone();
    const p = [...LIEU[e.k]];
    if (SIMPLE[e.k]) p[0] -= 0.085 * this.dehors(e);
    return v3(e.c === 'G' ? -p[0] : p[0], p[1], p[2]);
  }
  /* le pied va chercher le ballon plus à l'extérieur avant et après une talonnade ou une aile de pigeon */
  dehors(x) {
    const d = { talon: 1, talonSaute: 1, pigeon: 0.35 };
    return Math.max(d[x.pre && x.pre.k] || 0, d[x.suit && x.suit.k] || 0);
  }
  /* quels gestes calculés mélanger pour cette touche */
  choisit(x) {
    const f = GESTES[x.k],
      s = x.c === 'G' ? -1 : 1,
      az = (((x.pre.ami ? x.pre.az : x.suit.az) ?? this.az) / rad) * s,
      dir = (b, w) => {
        const a = Math.max(-1, Math.min(1, az / 45)),
          R = [];
        for (const [q, p] of [
          ['', 1 - Math.abs(a)],
          ['g', Math.max(a, 0)],
          ['d', Math.max(-a, 0)],
        ])
          if (p > 0.001) R.push([this.B.U[b + q] ? b + q : b, p * w]);
        return R;
      };
    if (SIMPLE[x.k]) {
      const P = this.lieu(x),
        A = this.lieu(x.pre),
        C = this.lieu(x.suit),
        d1 = x.t - (x.pre.fin || x.pre.t),
        d2 = x.suit.t - x.fin,
        V = P.clone().sub(A).divideScalar(d1);
      V.y -= 0.5 * G * d1;
      const W = C.sub(P).divideScalar(d2);
      W.y += 0.5 * G * d2;
      const D = W.clone().sub(V),
        N = D.clone().normalize();
      N.x *= 0.6;
      N.z *= 0.6;
      N.normalize();
      const J = MB * D.dot(N),
        el = 0.55,
        vn = (W.dot(N) - el * (J / 3 - V.dot(N))) / (1 + el) + (0.5 * J) / 3;
      const al = Math.max(1, Math.min(30, Math.atan2(N.z, N.y) / rad)),
        be = Math.max(-18, Math.min(18, (Math.atan2(N.x, N.y) / rad) * s)),
        bp = Math.max(be, 0) / 14,
        bm = Math.max(-be, 0) / 14,
        a = al / 20 - 0.7 * (bp + bm),
        w = { o: 1 - a - bp - bm, v: a, g: bp, d: bm },
        v = Math.max(-0.8, Math.min(3.4, vn)),
        k = v < 1.2 ? ['a', 'j', (v + 0.4) / 1.6] : ['j', 't', (v - 1.2) / 1.6];
      x.u = [];
      for (const q in w)
        if (Math.abs(w[q]) > 0.002)
          x.u.push(['pied_' + k[0] + q, w[q] * (1 - k[2])], ['pied_' + k[1] + q, w[q] * k[2]]);
      const de = this.dehors(x);
      if (de) x.u.push(['pied_tx', de], ['pied_to', -de]);
      x.vn = vn;
      x.al = al;
      x.be = be;
      return;
    }
    const U = this.B.U;
    let role = x.pre.ami ? 'r' : x.suit.ami ? 'v' : 'g';
    if (role === 'g' && x.suit.k === 'tete' && U[f.u + '_h']) role = 'h';
    if (!U[f.u + '_' + role]) role = 'g';
    x.u = role === 'g' || role === 'h' ? [[f.u + '_' + role, 1]] : dir(f.u + '_' + role, 1);
  }
  /* ---------- le corps, à tout instant : posture + écarts */
  /* nu : le geste seul, tel qu'il a été calculé, sans rien par-dessus */
  corps(t, o, vie = 1, nu = 0) {
    const D = this.D,
      M = D.M,
      A = D.A,
      L = this.L;
    let w = 1;
    for (const x of L) {
      const a = x.t - 1.15,
        b = x.t - 0.45,
        c = x.fin + 0.5,
        d = x.fin + 1.35;
      if (t > a && t < d) w = Math.min(w, t < b ? 1 - doux(a, b, t) : t < c ? 0 : doux(c, d, t));
    }
    const V = D.vie,
      s = this.t0 || 0,
      re = this.rebond(t),
      r = vie * (0.35 + 0.65 * w),
      x = r * (0.75 * Math.sin(t * 0.62 + s) + 0.35 * Math.sin(t * 1.31 + s * 2)),
      z = r * (0.55 * Math.sin(t * 0.83 + s * 3) + 0.25 * Math.sin(t * 1.9 + s)),
      y = r * (0.18 + 0.18 * Math.sin(t * 1.45 + s)),
      u = r * (0.7 * Math.sin(t * 0.41 + s * 1.7) + 0.25 * Math.sin(t * 0.97 + s));
    let px = 0,
      py = 0;
    for (const c of ['G', 'D'])
      for (const n of this.pas[c])
        if (n.h && t > n.a - 0.2 && t < n.b + 0.25) {
          const k = n.h / 0.04;
          px += (c === 'G' ? -1 : 1) * 0.75 * k * doux(n.a - 0.16, n.a + 0.1, t) * (1 - doux(n.b - 0.1, n.b + 0.2, t));
          py += 0.35 * k * doux(n.b - 0.08, n.b + 0.05, t) * (1 - doux(n.b + 0.05, n.b + 0.24, t));
        }
    let pz = 0;
    for (const e of L)
      if (EQUILIBRE[e.k] && t > e.t && t < e.fin) {
        const d = t - e.t,
          k = EQUILIBRE[e.k] * doux(0.2, 0.5, d) * (1 - doux(e.fin - e.t - 0.45, e.fin - e.t - 0.12, d));
        px += k * Math.sin(5.3 * d + e.t * 7);
        pz += k * Math.sin(4.1 * d + e.t * 3);
      }
    w *= ATT;
    if (nu) for (let i = 0; i < NQ; i++) o[i] = M[i] + w * (A[i] - M[i]);
    else
      for (let i = 0; i < NQ; i++)
        o[i] =
          M[i] +
          w * (A[i] - M[i]) +
          (1 - w) * ((x + px) * V.Mx[i] + (z + pz) * V.Mz[i] + (y + py + re) * V.My[i] + u * V.Mt[i]) +
          w * ((x + px) * V.Ax[i] + z * V.Az[i] + (y + py + re) * V.Ay[i] + u * V.At[i]);
    {
      const b = 1 - 0.55 * w;
      for (const [i, a] of BRAS) {
        o[i] += a * b;
        o[i + 17] += a * b;
      }
    }
    for (const e of L) {
      const d = t - e.t;
      if (d < -1.2 || t > e.fin + 1.3) continue;
      let h = 1;
      if (!e.pre.ami && t < e.t && !TETE[e.k]) h = doux(e.pre.fin, e.t, t);
      if (!e.suit.ami && t > e.fin) h *= 1 - doux(e.fin, e.suit.t, t);
      for (const [n, p] of e.u) this.B.ajoute(o, n, d, p, e.c, h, e.br);
    }
    this.repos = w;
    const R = this.racine(t);
    o[0] += R.x;
    o[2] += R.z;
    o[3] += R.r;
    /* sans regarder : la tête part de l'autre côté au moment de la passe */
    for (const e of L)
      if (e.k === 'aveugle') {
        const d = t - e.t,
          a = e.oeil || (e.oeil = this.al() < 0.5 ? 1 : -1),
          p = doux(-0.5, -0.2, d) * (1 - doux(0.3, 0.8, d));
        o[14] += 0.4 * a * p;
        o[17] += 0.62 * a * p;
        o[12] *= 1 - 0.6 * p;
        o[15] *= 1 - 0.6 * p;
      }
    return o;
  }
  /* le corps ne s'arrête jamais : il s'enfonce un peu entre deux touches, amortit, puis repart */
  pouls(X, de, fin) {
    const P = this.puls,
      al = (a, b) => a + (b - a) * this.al(),
      bas = (t, l, a) => P.push({ t, l, a });
    while (P.length && P[0].t < this.t - 3) P.shift();
    bas(de.t + 0.26, 0.24, al(0.5, 0.9));
    const p = X[0];
    bas(p.t - 0.38, 0.36, al(1.2, 1.7));
    for (const x of X) if (HAUT_[x.k]) bas(x.t - 0.24, 0.24, HAUT_[x.k] * al(0.9, 1.2));
    X.forEach((x, i) => {
      const y = X[i + 1];
      if (!y) {
        bas(x.fin + 0.27, 0.3, al(0.9, 1.4));
        return;
      }
      const g = y.t - x.fin;
      if (x.k === y.k && x.fig) return;
      if (g < 0.8) bas(x.fin + g * 0.52, g * 0.5, al(0.9, 1.4));
      else {
        bas(x.fin + 0.27, 0.29, al(0.8, 1.2));
        bas(y.t - 0.34, 0.33, al(1.1, 1.6));
      }
    });
    P.sort((a, b) => a.t - b.t);
  }
  rebond(t) {
    let y = 1.1;
    for (const p of this.puls) {
      const d = Math.abs(t - p.t) / p.l;
      if (d < 1) {
        const c = Math.cos((d * Math.PI) / 2);
        y += p.a * c * c;
      }
    }
    return y;
  }
  /* à quel point on tient le geste calculé, pour chaque partie du corps */
  tient(g, t) {
    let f = LIBRE[g];
    const c = g === 2 || g === 4 ? 'G' : 'D';
    for (const x of this.L) {
      if (t < x.t - 1 || t > x.fin + 1) continue;
      const pres = (a, b, d = 0.14) => doux(x.t - a - d, x.t - a, t) * (1 - doux(x.fin + b, x.fin + b + d, t)),
        v = (m, k) => {
          if (k > 0) f = Math.max(f, LIBRE[g] * Math.pow(m / LIBRE[g], k));
        },
        k = x.k,
        tete = TETE[k];
      if (SAUT[k]) v(g === 2 || g === 3 ? VIF.bras : VIF.saut, pres(0.34, 0.34));
      if (g < 1 || g > 5) v(TENU[k] ? 5 : tete ? VIF.tete : g ? VIF.dos : VIF.tronc, pres(0.16, 0.12));
      else if (g < 2)
        v(
          tete ? VIF.jambe : VIF.tete,
          /* le ballon frôle la joue en quittant l'épaule : la tête reste penchée */ EPAULES[k]
            ? pres(0.25, 0.34)
            : pres(0.16, 0.12),
        );
      else if (g < 4) {
        if (EPAULES[k]) v(VIF.autre, pres(0.22, 0.18));
        else v(VIF.bras, pres(0.06, 0.04));
      } else if (tete) v(VIF.autre, pres(0.1, 0.1));
      else if (c === x.c) v(VIF.jambe, pres(TOUR[k] ? 0.16 : 0.13, TOUR[k] ? 0.14 : 0.1));
      else v(VIF.autre, pres(0.1, 0.08));
    }
    return f;
  }
  *file(b) {
    const h = HF,
      V = this.fil,
      i0 = Math.floor((this.t - RET) / h + 1e-9) - 1,
      n = Math.ceil(b / h) + 2 - i0,
      C = new Float64Array(n * NQ),
      o = this.p,
      F = new Float64Array(n * 4),
      w = new Float64Array(n),
      y = new Float64Array(n),
      dj = V ? i0 - V.i0 : 0,
      tenus = V && dj >= 0 ? Math.max(0, Math.min(4 + Math.ceil((RET + TARD) / h), V.n - dj)) : 0,
      GROS = 1e7;
    this.avant = this.t + TARD - 0.02;
    for (let k = 0; k < n; k++) {
      this.corps((i0 + k) * h, o);
      C.set(o, k * NQ);
      if (k % 90 === 89) yield;
    }
    yield;
    /* un tour complet sur lui-même se continue, il ne se défait pas */ {
      const T = 2 * Math.PI;
      let v = tenus ? V.C[dj * NQ + 3] : C[3];
      for (let k = 0; k < n; k++) {
        const j = k * NQ + 3;
        C[j] -= T * Math.round((C[j] - v) / T);
        v = C[j];
      }
    }
    for (let g = 0; g < GR.length; g++) {
      if (g && g % 2 === 0) yield;
      const [a, z] = GR[g];
      F.fill(0);
      for (let k = 0; k < n; k++) w[k] = Math.pow(6.2832 * h * this.tient(g, (i0 + k) * h), 6);
      /* une seule matrice par partie du corps : le geste voulu, et la courbe la plus souple */
      for (let k = 0; k < n; k++) {
        if (k < 1 || k > n - 2) {
          F[k * 4] += w[k];
          continue;
        }
        const q = w[k] / 36;
        F[k * 4 - 4] += q;
        F[k * 4 - 3] += 4 * q;
        F[k * 4 - 2] += q;
        F[k * 4] += 16 * q;
        F[k * 4 + 1] += 4 * q;
        F[k * 4 + 4] += q;
      }
      for (let j = 0; j < n - 3; j++) {
        const m = j * 4;
        F[m] += 1;
        F[m + 1] -= 3;
        F[m + 2] += 3;
        F[m + 3] -= 1;
        F[m + 4] += 9;
        F[m + 5] -= 9;
        F[m + 6] += 3;
        F[m + 8] += 9;
        F[m + 9] -= 3;
        F[m + 12] += 1;
      }
      for (let k = 0; k < tenus; k++) F[k * 4] += GROS;
      for (let k = 0; k < n; k++) {
        const d = F[k * 4];
        for (let j = 1; j < 4 && k + j < n; j++) {
          const l = F[k * 4 + j] / d;
          for (let i = j; i < 4 && k + i < n; i++) F[(k + j) * 4 + i - j] -= l * F[k * 4 + i];
        }
        for (let j = 1; j < 4; j++) F[k * 4 + j] /= d;
      }
      for (let c = a; c < z; c++) {
        y.fill(0);
        for (let k = 0; k < n; k++) {
          const r = w[k] * C[k * NQ + c];
          if (k < 1 || k > n - 2) y[k] += r;
          else {
            y[k - 1] += r / 6;
            y[k] += (r * 4) / 6;
            y[k + 1] += r / 6;
          }
        }
        for (let k = 0; k < tenus; k++) y[k] += GROS * V.C[(dj + k) * NQ + c];
        for (let k = 0; k < n; k++) {
          const e = y[k];
          if (k + 1 < n) y[k + 1] -= F[k * 4 + 1] * e;
          if (k + 2 < n) y[k + 2] -= F[k * 4 + 2] * e;
          if (k + 3 < n) y[k + 3] -= F[k * 4 + 3] * e;
        }
        for (let k = n - 1; k >= 0; k--) {
          let e = y[k] / F[k * 4];
          if (k + 1 < n) e -= F[k * 4 + 1] * y[k + 1];
          if (k + 2 < n) e -= F[k * 4 + 2] * y[k + 2];
          if (k + 3 < n) e -= F[k * 4 + 3] * y[k + 3];
          y[k] = e;
        }
        for (let k = 0; k < n; k++) C[k * NQ + c] = y[k];
      }
    }
    this.fil = { i0, n, C };
    this.avant = null;
  }
  /* la posture à l'instant t, lue sur le fil */
  suit(t, o) {
    const { i0, n, C } = this.fil;
    this.racine(t);
    for (const [d, I] of LOTS) {
      const x = (t - d) / HF - i0,
        k = Math.max(1, Math.min(n - 3, Math.floor(x))),
        u = Math.max(0, Math.min(1, x - k)),
        u2 = u * u,
        u3 = u2 * u,
        b0 = (1 - u) ** 3 / 6,
        b1 = (3 * u3 - 6 * u2 + 4) / 6,
        b2 = (-3 * u3 + 3 * u2 + 3 * u + 1) / 6,
        b3 = u3 / 6,
        a = (k - 1) * NQ;
      for (const i of I) {
        const j = a + i;
        o[i] = b0 * C[j] + b1 * C[j + NQ] + b2 * C[j + 2 * NQ] + b3 * C[j + 3 * NQ];
      }
    }
    return o;
  }
  /* le poignet : il garde un instant son élan quand l'avant-bras tourne */
  poignets(dt) {
    const M = this.mains || (this.mains = { G: { q: null, f: v3(), h: v3() }, D: { q: null, f: v3(), h: v3() } }),
      [, , , , , u, , , r] = this.k,
      m = this.S.m;
    for (const c of ['G', 'D']) {
      const e = M[c],
        q = m['avbras' + c];
      if (!e.q || dt <= 0 || dt > 0.12) {
        e.q = (e.q || new T.Quaternion()).copy(q);
        e.f.set(0, 0, 0);
        e.h.set(0, 0, 0);
        continue;
      }
      /* de combien l'avant-bras a tourné */ r.copy(e.q).invert().premultiply(q);
      if (r.w < 0) r.set(-r.x, -r.y, -r.z, -r.w);
      const s = Math.sqrt(Math.max(0, 1 - r.w * r.w)),
        a = s < 1e-6 ? 0 : (2 * Math.atan2(s, r.w)) / s / dt;
      u.set(r.x * a, r.y * a, r.z * a);
      e.q.copy(q);
      const n = Math.max(1, Math.ceil(dt / 0.009)),
        d = dt / n;
      for (let i = 0; i < n; i++) {
        e.h.addScaledVector(e.f, -SOUPLE.w * SOUPLE.w * d).multiplyScalar(1 / (1 + 2 * SOUPLE.z * SOUPLE.w * d));
        e.f.addScaledVector(e.h, d).addScaledVector(u, -d);
      }
      const l = e.f.length(),
        g = l > 1e-5 ? SOUPLE.max * Math.tanh(l / SOUPLE.max) : 0;
      if (g) {
        u.copy(e.f).divideScalar(l);
        r.setFromAxisAngle(u, g);
        m['main' + c].premultiply(r);
        m['doigts' + c].premultiply(r);
        r.setFromAxisAngle(u, g * 0.8);
        m['doigts' + c].premultiply(r);
      }
    }
  }
  /* le centre du ballon quand il touche */
  contact(e, S = this.S2) {
    const x = e.x;
    this.A.pose(S, this.suit(e.t, this.p));
    this.plante(S, e.t);
    const P = this.point(x, e.i, S);
    if (!SIMPLE[x.k]) return P;
    const n = v3(),
      k = this.tibia(P, x.c, S, n);
    if (k > 0) P.addScaledVector(n, k);
    return P;
  }
  /* de combien le ballon entre dans la jambe, sous le genou */
  tibia(P, c, S, n) {
    const A = S.ou('tibia' + c),
      d = S.ou('pied' + c).sub(A),
      l = d.length();
    d.divideScalar(l);
    const s = n.copy(P).sub(A).dot(d);
    if (s < 0.03) {
      /* le genou, puis le bas de la cuisse */ const H = S.ou('cuisse' + c).sub(A),
        L = H.length();
      H.divideScalar(L);
      n.copy(P).sub(A);
      const h = Math.max(0, Math.min(L, n.dot(H)));
      n.addScaledVector(H, -h);
      const y = n.length();
      n.divideScalar(y);
      return 0.074 + 0.17 * Math.max(0, Math.min(0.24, h - 0.02)) + RB - 0.002 - y;
    }
    const u = Math.min(l, s);
    n.addScaledVector(d, -u);
    const y = n.length(),
      i = Math.max(0, Math.min(6.999, (u - 0.08) / 0.04)),
      k = Math.floor(i);
    n.divideScalar(y);
    return TIBIA[k] + (TIBIA[k + 1] - TIBIA[k]) * (i - k) + RB - 0.002 - y;
  }
  /* juste avant et juste après, il longe le tibia : le contact glisse vers la pointe du pied pour qu'il n'y entre pas */
  degage(e) {
    const S = this.S2,
      c = e.x.c,
      b = this.bz || (this.bz = { p: v3(), v: v3(), n: v3() }),
      n = v3();
    for (let essai = 0; essai < 4; essai++) {
      let k = 0.002,
        N = null;
      for (const d of [-0.08, -0.066, -0.053, -0.04, -0.026, -0.013, 0.013, 0.026, 0.04, 0.053, 0.066, 0.08]) {
        this.A.pose(S, this.suit(e.t + d, this.p));
        this.ballon(e.t + d, b);
        const y = this.tibia(b.p, c, S, n);
        if (y > k) {
          k = y;
          N = n.clone();
        }
      }
      if (!N) return;
      this.A.pose(S, this.suit(e.t, this.p));
      const m = v3();
      this.point(e.x, e.i, S, v3(), m);
      N.addScaledVector(m, -N.dot(m));
      const l = N.length();
      if (l < 0.25) return;
      N.divideScalar(l);
      e.P.addScaledVector(N, Math.min(e.x.k === 'sol' ? 0.03 : 0.02, k / l));
    }
  }
  point(x, i, S, P = v3(), n = null) {
    const l = this.B.U[x.u[0][0]].L[i],
      m = x.c === 'G' ? -1 : 1,
      os = m < 0 ? l.os.replace(/[GD]$/, (c) => (c === 'D' ? 'G' : 'D')) : l.os,
      R = S.r[os];
    P.set(l.loc[0] * m, l.loc[1], l.loc[2]);
    if (n) n.set(l.nor[0] * m, l.nor[1], l.nor[2]).applyQuaternion(S.m[os]);
    if (l.os === 'tete') P.addScaledVector(v3(...l.nor), l.fin ? this.toisonF : this.toison);
    return P.sub(R).applyQuaternion(S.m[os]).add(S.ou(os));
  }
  /* l'épaisseur des cheveux là où le ballon tape : il s'y enfonce de 5 mm, pas plus */
  coiffe(L = (this.S.a.port.coupe || []).map((o) => o.geometry.attributes.position)) {
    const V = [];
    for (const p of L)
      for (let i = 0; i < p.count; i += 2) {
        const y = p.getY(i),
          z = p.getZ(i);
        if (y > 0.02 && z > -0.1) V.push(p.getX(i), y, z);
      }
    const f = this.B.U.front_g,
      F = f && f.L[0],
      epais = (n, o) => {
        let t = -0.004;
        for (; t < 0.07; t += 0.002) {
          const c = o.clone().addScaledVector(n, t);
          let m = 9;
          for (let i = 0; i < V.length; i += 3) {
            const d = (V[i] - c.x) ** 2 + (V[i + 1] - c.y) ** 2 + (V[i + 2] - c.z) ** 2;
            if (d < m) m = d;
          }
          if (Math.sqrt(m) > RB - 0.005) break;
        }
        return t;
      },
      t = epais(v3(0, 0.69, 0.72).normalize(), v3(0, 1.8235 - 1.59, 0.2055 - 0.026));
    this.toison = t;
    if (F) this.toisonF = Math.max(0, epais(v3(...F.nor), v3(F.loc[0], F.loc[1] - 1.59, F.loc[2] - 0.026)));
    for (const e of this.E)
      if (e.x && (e.x.k === 'tete' || e.x.k === 'teteSautee' || e.x.k === 'front') && e.t > this.t + 0.4) {
        e.P = this.contact(e);
        if (e.fin) e.P1 = this.contact({ x: e.x, i: e.i, t: e.fin });
      }
    return t;
  }
  /* ---------- le ballon */
  ballon(t, o) {
    const E = this.E;
    o.tenu = 0;
    let i = 0;
    while (i < E.length - 2 && E[i + 1].t <= t) i++;
    const a = E[i],
      b = E[i + 1];
    o.i = i;
    if (!b || t < a.t) {
      o.p.copy(a.P);
      o.v.set(0, 0, 0);
      o.vu = false;
      return o;
    }
    if (a.arrive && b.ami) {
      o.p.copy(a.P);
      o.v.set(0, 0, 0);
      o.vu = false;
      return o;
    }
    if (a.fin && t < a.fin) {
      /* posé : il suit la partie du corps qui le porte, avec un petit rebond en arrivant */ this.point(
        a.x,
        a.i,
        this.S,
        o.p,
        o.n,
      );
      const y = t - a.t,
        h =
          y < 0.15
            ? 0.022 * Math.sin((Math.PI * y) / 0.15)
            : y < 0.24
              ? 0.006 * Math.sin((Math.PI * (y - 0.15)) / 0.09)
              : 0;
      o.p.addScaledVector(o.n, h);
      o.v.set(0, 0, 0);
      o.vu = true;
      o.tenu = 1;
      return o;
    }
    return this.vole(a, b, t, o);
  }
  /* en l'air entre a et b : la vraie pesanteur, rien d'autre */
  vole(a, b, t, o) {
    const ta = a.fin || a.t,
      A = a.P1 || a.P,
      d = b.t - ta,
      u = t - ta;
    o.v.copy(b.P).sub(A).divideScalar(d);
    o.v.y += 0.5 * G * d;
    o.p.copy(A).addScaledVector(o.v, u);
    o.p.y -= 0.5 * G * u * u;
    o.v.y -= G * u;
    o.vu = true;
    return o;
  }
  /* le niveau ou les gestes demandés changent : la suite en tient compte tout de suite si le ballon est parti */
  regle(o = {}) {
    if (o.niveau && o.niveau !== this.niv) {
      this.niv = o.niveau;
      const N = Object.keys(GESTES).filter((k) => GESTES[k].niv === this.niv && GESTES[k].g && this.existe(k, 'g'));
      this.montre = this.niv > 2 && N.length ? N[Math.floor(this.al() * N.length)] : null;
    }
    if (o.veut) this.veut = { ...o.veut };
    this.change = true;
  }
  recommence(o = {}) {
    const n = o.niveau || this.niv;
    if (n !== this.niv || o.montre) {
      this.niv = n;
      const N = permis(n, 'g').filter((k) => GESTES[k].niv === n && this.existe(k, 'g'));
      this.montre = n > 2 && N.length ? N[Math.floor(this.al() * N.length)] : null;
    }
    this.niv = n;
    if (o.veut) this.veut = { ...o.veut };
    this.L = [];
    this.E = [];
    this.puls = [];
    this.fil = null;
    this.mains = null;
    this.ou = [0, 0];
    this.zero();
    this.vieux = [];
    this.change = false;
    this.bal.i0 = null;
    this.avant = null;
    this.pousse(o.attente ?? 0.2);
  }
  /* la suite se décide un peu avant qu'il en ait besoin : la page peut le faire entre deux images */
  mur() {
    return !!this.reste || this.t > this.E[this.E.length - 1].t - 0.7;
  }
  /* un morceau à la fois ; vrai tant qu'il en reste. tout : on finit d'un coup */
  decide(tout) {
    if (!this.reste) {
      if (!this.mur()) return false;
      this.limite = this.E[this.E.length - 1].t - 0.35;
      this.avant = null;
      this.change = false;
      this.reste = this.etapes(this.al() < 0.7 ? 0.02 + 0.06 * this.al() : 0.44 + 0.16 * this.al());
    }
    do
      if (this.reste.next().done) {
        this.reste = null;
        return false;
      }
    while (tout);
    return true;
  }
  avance(dt) {
    this.t += dt;
    const t = this.t,
      E = this.E;
    /* la passe suivante se décide quand le ballon arrive chez l'ami */
    const f = E[E.length - 1];
    if (this.reste ? t > this.limite || (this.avant && t > this.avant) : t > f.t - 0.35) this.decide(true);
    else if (!this.reste && this.change && this.F && t < this.debut - 0.05) {
      /* pas encore repartie : on la refait */ const k = E.findIndex((e) => e.ami && !e.arrive && e.t === this.debut);
      if (k >= 0) {
        const av = Math.max(0.35, this.debut - (k ? E[k - 1].t : 0));
        this.E.length = k;
        this.L = this.L.filter((x) => x.t < this.debut);
        this.pousse(Math.max(av, t + 0.25 - (k ? E[k - 1].t : t)));
        this.change = false;
      }
    }
    while (this.L.length && this.L[0].fin < t - 3) this.L.shift();
    while (E.length > 3 && E[1].t < t - 3 && E[2].t < t - 2) E.shift();
    this.A.pose(this.S, this.suit(t, this.q));
    this.plante(this.S, t);
    this.poignets(dt);
    this.S.pose();
    const av = this.bal.i0;
    this.ballon(t, this.bal);
    const e = E[this.bal.i];
    if (e !== av) {
      this.bal.i0 = e;
      this.effet(e);
      if (!e.ami) this.touche = e;
    }
    if (this.bal.tenu) {
      this.w.set(0, 0, 0);
      const Q = this.S.m[this.porteur(e)];
      if (this.lie !== e || !this.li) this.li = (this.li || new T.Quaternion()).copy(Q).invert().multiply(this.bal.q);
      this.lie = e;
      this.bal.q.copy(Q).multiply(this.li);
    }
    if (!this.bal.tenu) this.lie = null;
    const w = this.w.length();
    if (w > 1e-4) this.bal.q.premultiply(this.dq.setFromAxisAngle(this.ax.copy(this.w).divideScalar(w), w * dt));
    return this;
  }
  /* le ballon tourne sur lui-même : sa rotation change à chaque touche */
  effet(e) {
    const r = () => this.al() * 2 - 1;
    if (e.ami) return this.w.set(-3 + 3 * r(), 2 * r(), 2 * r());
    const k = SIMPLE[e.x.k] ? 'pied' : e.x.k;
    this.w.set(
      k === 'pied' || TOUR[k]
        ? -(3.5 + 3 * this.al())
        : k === 'tete'
          ? 2.5 + 1.5 * r()
          : k === 'talon'
            ? 5 + 2 * r()
            : -1.5 + 2.5 * r(),
      1.6 * r(),
      1.8 * r(),
    );
    return e.x.suit.ami ? this.w.multiplyScalar(1.3) : this.w;
  }
  /* l'os sur lequel le ballon est posé */
  porteur({ x, i }) {
    const { os } = this.B.U[x.u[0][0]].L[i];
    return x.c === 'G' ? os.replace(/[GD]$/, (c) => (c === 'D' ? 'G' : 'D')) : os;
  }

  /* ---------- dans la ronde (ronde.js) : c'est elle qui décide qui joue, quand, et tourné vers où.
     Un repère [x, z, angle] dit où est le corps, en mètres du joueur. Chaque empreinte garde celui où elle a été posée : un pied au sol ne bouge plus, et le corps suit la moyenne de ses deux pieds */
  installe(t, repere) {
    this.t = t;
    this.t0 = 40 * this.al();
    this.but = repere;
    this.rep = [...repere];
    this.pv = {};
    this.pn = {};
    this.L = [];
    this.E = [];
    this.puls = [];
    this.fil = this.reste = this.avant = this.mains = null;
    this.sur = 0;
    this.halte = t + 0.3 + this.al();
    this.ou = [0, 0];
    this.zero();
  }
  repere(t) {
    const R = this.rep;
    R[0] = R[1] = R[2] = 0;
    for (const c of ['G', 'D']) {
      const L = this.pas[c];
      let i = L.length - 1;
      while (i > 0 && L[i].a - 0.05 > t) i--;
      const n = L[i],
        v = L[i - 1] || n,
        s = doux(n.a - 0.05, n.b + 0.07, t);
      for (let k = 0; k < 3; k++) R[k] += 0.5 * (v.f[k] + (n.f[k] - v.f[k]) * s);
    }
    return R;
  }
  /* une empreinte, vue du corps */
  vue(n, c, o) {
    const R = this.rep,
      { p } = this.sol[c],
      a = n.f[2] - R[2],
      C = Math.cos(a),
      S = Math.sin(a),
      x = p.x + n.x,
      z = p.z + n.z,
      X = n.f[0] - R[0],
      Z = n.f[1] - R[1],
      D = Math.cos(R[2]),
      E = Math.sin(R[2]);
    o.x = x * C + z * S + X * D - Z * E - p.x;
    o.z = -x * S + z * C + X * E + Z * D - p.z;
    o.r = n.r + a;
    return o;
  }
  /* le repère entre ses deux derniers pas */
  milieu() {
    const { G, D } = this.pas,
      a = G[G.length - 1].f,
      b = D[D.length - 1].f;
    return a.map((x, i) => (x + b[i]) / 2);
  }
  /* il se tourne et se place en posant un pied après l'autre, le dernier juste avant de lever celui qui va toucher le ballon. S'il doit beaucoup tourner, il le fait en quatre pas */
  vient(T, a, b, de, c) {
    const F = this.but,
      D = this.milieu(),
      da = Math.abs(F[2] - D[2]),
      dl = Math.hypot(F[0] - D[0], F[1] - D[1]);
    if (da < 0.04 && dl < 0.02) return this.attend(T, a, b, de, c);
    const o = c === 'G' ? 'D' : 'G',
      s = c === 'G' ? 1 : -1,
      e = b - 0.05 - 0.05 * this.al(),
      place = Math.max(0.2, e - a),
      n = (da > 1.15 || dl > 0.5) && place > 0.8 ? 4 : 2,
      l = Math.max(0.09, Math.min(0.24 + 0.05 * this.al(), place / n - 0.012)),
      v = [
        Math.max(-0.08, Math.min(0.08, this.ou[0] * 0.5 + s * (0.01 + 0.05 * this.al()))),
        Math.max(-0.06, Math.min(0.06, 0.06 * (this.al() * 2 - 1))),
      ],
      M = D.map((x, i) => (x + F[i]) / 2);
    this.dansotte(T, a, e - n * (l + 0.012), c, D);
    for (let i = n - 1; i >= 0; i--) {
      const f = e - i * (l + 0.012);
      T.push({ c: i % 2 ? c : o, a: f - l, b: f, h: 0.036 + 0.02 * this.al(), vers: v, f: i > 1 ? M : F });
    }
  }
  /* sans le ballon, il se tourne vers le jeu et reste sur ses appuis. F : le repère où il devrait être */
  oisif(F) {
    const P = this.pas,
      t = this.t,
      fin = Math.max(P.G[P.G.length - 1].b, P.D[P.D.length - 1].b),
      der = this.L[this.L.length - 1];
    /* pas un pas de plus tant qu'il attend le ballon ou le joue : il partirait d'ailleurs que prévu */
    if (this.reste || t < this.halte || t < fin + 0.06 || (der && t < der.fin + 0.08)) return;
    const M = this.milieu(),
      d = F.map((x, i) => x - M[i]),
      l = Math.hypot(d[0], d[1]),
      al = () => this.al() * 2 - 1,
      pas = (c, a, b, h, f) => P[c].push({ a, b, h, x: 0.035 * al(), z: 0.03 * al(), r: 0.1 * al(), f });
    if (Math.abs(d[2]) > 0.45 || l > 0.1) {
      /* deux pas : le premier du côté où il va */
      const k = Math.min(1, 1.1 / Math.max(0.01, Math.abs(d[2])), 0.42 / Math.max(0.01, l)),
        f = M.map((x, i) => x + d[i] * k),
        cote = Math.abs(d[2]) > 0.3 ? d[2] : d[0] * Math.cos(M[2]) - d[1] * Math.sin(M[2]),
        [c, o] = cote > 0 ? ['G', 'D'] : ['D', 'G'],
        u = 0.27 + 0.05 * this.al(),
        a = t + 0.02;
      pas(c, a, a + u, 0.04, f);
      pas(o, a + u + 0.015, a + 2 * u + 0.015, 0.036, f);
      this.but = f;
      this.halte = a + 2 * u + (k < 1 ? 0.03 : 0.4 + 0.9 * this.al());
    } else {
      const f = M,
        a = t + 0.02,
        u = 0.29 + 0.07 * this.al();
      this.cotePas = this.cotePas === 'G' ? 'D' : 'G';
      if (this.al() < 0.8) pas(this.cotePas, a, a + u, 0.022 + 0.018 * this.al(), f);
      this.halte = a + u + 0.25 + 2.1 * this.al() ** 2;
    }
    this.ou = [0, 0];
    for (const c of ['G', 'D']) while (P[c].length > 3 && P[c][1].b < t - 4) P[c].shift();
  }
  /* il change d'allure pendant qu'il joue : le même jeu, avec un autre corps */
  change(S) {
    this.S = S;
    this.S2 = new Squelette(S.a);
    this.S3 = new Squelette(S.a);
    this.mains = null;
  }
  /* tout s'arrête : il oublie ce qui était prévu, et se tient là où sont ses pieds */
  oublie() {
    const t = this.t;
    this.L = [];
    this.E = [];
    this.puls = [];
    this.fil = this.reste = this.avant = this.mains = this.passe = null;
    this.sur = 0;
    for (const P of Object.values(this.pas)) {
      while (P.length > 1 && P[P.length - 1].a > t) P.pop();
      /* le pied qu'il levait pour jouer se repose */
      const n = P[P.length - 1];
      if (!n.h) n.b = Math.min(n.b, t);
    }
    this.but = this.milieu();
    this.ou = [0, 0];
    this.halte = t + 0.5;
  }
  /* il va recevoir le ballon : ses gestes se calculent par petits morceaux, comme quand il est seul */
  recoit(o) {
    this.passe = [];
    this.avant = null;
    this.reste = this.etapes(0, o);
  }
  /* une image. regard : [à gauche, en bas], où est le ballon quand il ne le joue pas */
  vit(t, dt, regard) {
    this.t = t;
    if (this.reste && this.avant && t > this.avant) this.decide(true);
    const { L, E, q } = this;
    while (L.length && L[0].fin < t - 3) L.shift();
    while (E.length > 3 && E[1].t < t - 3 && E[2].t < t - 2) E.shift();
    /* le fil de ses gestes, tant qu'il y en a un ; avant et après, la posture prête */
    const V = this.fil,
      la = V && t > (V.i0 + 2) * HF + RET && t < (V.i0 + V.n - 4) * HF - 0.35;
    this.sur = Math.max(0, Math.min(1, this.sur + ((la ? 1 : -1) * dt) / 0.3));
    const k = V ? soie(0, 1, this.sur) : 0;
    if (k < 1) this.corps(t, q);
    if (k > 0) {
      this.suit(t, k < 1 ? this.p : q);
      if (k < 1) {
        /* après un tour sur lui-même, il ne le défait pas */ const T = 2 * Math.PI;
        q[3] += T * Math.round((this.p[3] - q[3]) / T);
        for (let i = 0; i < NQ; i++) q[i] += (this.p[i] - q[i]) * k;
      }
    }
    let joue = 0;
    for (const x of L)
      joue = Math.max(joue, soie(x.t - 0.55, x.t - 0.25, t) * (1 - soie(x.fin + 0.35, x.fin + 0.75, t)));
    if (regard && joue < 1) {
      const [g, b] = regard.map((x) => x * (1 - joue));
      q[14] += 0.4 * g;
      q[17] += 0.6 * g;
      q[12] += 0.4 * b;
      q[15] += 0.6 * b;
    }
    this.joue = joue;
    this.A.pose(this.S, q);
    this.plante(this.S, t);
    this.poignets(dt);
  }
}
