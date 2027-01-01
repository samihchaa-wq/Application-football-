/* Des choix de l'appli au réglage du personnage, et du maillot du club à toute la tenue. */
import * as T from 'three';
import { DEPART } from './depart.js';

/* les coupes dont on peut choisir les côtés ; les autres gardent les leurs */
export const AVEC_COTES = [
  'rase',
  'tresCourt',
  'court',
  'raie',
  'arriere',
  'brosse',
  'crop',
  'ondule',
  'quiff',
  'undercut',
  'waves',
  'afroCourt',
  'bouclesCourt',
  'twists',
  'crete',
];
const OREILLES = {
  normales: {},
  petites: { or: -1.5 },
  grandes: { or: 2 },
  collees: { dec: -1 },
  decollees: { dec: 1.5 },
};

export function reglage(avatar, tenue) {
  const k = { ...DEPART, ...avatar };
  return {
    peau: k.peau,
    visage: k.visage,
    yeux: k.yeux,
    iris: k.iris,
    ecart: k.ecart,
    cils: k.longs ? 1.35 : 1,
    aile: k.longs ? 1 : 0,
    sourcils: k.sourcils,
    nez: k.nez,
    bouche: k.bouche,
    levres: k.levres,
    marques: k.marques,
    f: OREILLES[k.oreilles] || {},
    coupe: k.coupe,
    cotes: AVEC_COTES.includes(k.coupe) ? k.cotes : 'naturels',
    cheveuxC: k.cheveuxC,
    bandeau: k.bandeau,
    barbe: k.barbe,
    barbeC: k.barbeC ?? undefined,
    lunettes: k.lunettes,
    lunettesC: k.lunettesC,
    taille: k.taille,
    corpulence: k.corpulence,
    epaules: k.epaules,
    oeilT: 0,
    tenue,
  };
}

/* le maillot du match (deux couleurs, un motif) donne toute la tenue. L'appli n'enregistre ni le short ni les chaussettes : ils en découlent */
const clarte = (h) => {
    const c = new T.Color(h);
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
  },
  contraste = (a, b) => {
    const x = clarte(a) + 0.05,
      y = clarte(b) + 0.05;
    return x > y ? x / y : y / x;
  },
  fonce = (h, k) => '#' + new T.Color(h).multiplyScalar(k).getHexString(),
  /* la première de ces couleurs qui ne se confond pas avec h */ loin = (h, L) =>
    L.find((q) => {
      const a = new T.Color(h),
        b = new T.Color(q);
      return Math.hypot(a.r - b.r, a.g - b.g, a.b - b.b) > 0.42;
    }) || L[L.length - 1],
  /* uni, rayures, cerceaux, écharpe */ MOTIFS = [0, 1, 2, 4];
/* le numéro se lit toujours : la garniture, ou du noir, ou du blanc. La chasuble se distingue du maillot qu'elle cache */
export const numero = ([corps, garniture]) =>
    contraste(corps, garniture) > 2.8 ? garniture : clarte(corps) > 0.36 ? '#14211a' : '#ffffff',
  chasuble = ([corps]) => loin(corps, ['#ff7a00', '#eaff3d']);
/* le survêtement du coach : foncé ; ses épaules, sa bande et sa casquette prennent une couleur du maillot du match */
export function survet([corps, garniture]) {
  const f = '#27324a',
    d = [corps, garniture].find((h) => contraste(h, f) > 1.9) || '#ffffff';
  return { m1: f, m2: f, col: d, s1: f, s2: d, c1: f, c2: d, b1: '#1d2622', motif: 0 };
}
export function tenue([corps, garniture, motif = 0], o = {}) {
  const short = contraste(corps, garniture) > 1.5 ? garniture : fonce(corps, 0.45);
  return {
    m1: corps,
    m2: garniture,
    col: garniture,
    motif: MOTIFS[motif] ?? 0,
    s1: short,
    s2: corps,
    c1: corps,
    c2: short,
    b1: o.pieds || '#f5c62e',
    gants: o.gardien ? (contraste(corps, '#ffffff') > 1.35 ? '#f4f4f0' : '#20262e') : null,
  };
}
