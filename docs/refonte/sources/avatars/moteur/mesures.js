/* Les mesures d'un visage : de ses choix aux nombres qui le déforment. Les mêmes en grand et vu de loin. */
import { FORMES } from './forme.js';
/* un cran de réglage du visage, de -2 à +2 */
export const PAS = {
  larg: 0.03,
  mach: 0.05,
  ment: 0.0062,
  mentL: 0.075,
  joue: 0.0036,
  front: 0.006,
  nezL: 0.16,
  nezP: 0.0052,
  nezH: 0.003,
  or: 0.12,
  dec: 0.3,
  cou: 0.05,
  pom: 0.003,
  nezR: 0.1,
};
/* hauteur des lèvres (haut, bas) et force de leur couleur */
export const LEVRES = {
  aucune: { h: [0.004, 0.006], c: 0, e: 0.75 },
  fines: { h: [0.0046, 0.0068], c: 0.45, e: 0.75 },
  pulpeuses: { h: [0.0066, 0.0094], c: 0.8, e: 0.75 },
};
export const LARGEURS = { sourire: 0.0357, franc: 0.0378, neutre: 0.0328, malin: 0.035, serieux: 0.0338 };
export const FONDUS = {
  arriere: [1, -0.09, 0.05, 0.14, 0.3],
  brosse: [1, -0.085, 0.07, 0.1, 0.32],
  crop: [1, -0.08, 0.072, 0.08, 0.32],
  ondule: [1, -0.09, 0.04, 0.18, 0.3],
  quiff: [1, -0.085, 0.062, 0.1, 0.32],
  waves: [1, -0.085, 0.05, 0.12, 0.32],
  afroCourt: [1, -0.085, 0.06, 0.1, 0.32],
  bouclesCourt: [1, -0.085, 0.062, 0.1, 0.32],
  twists: [1, -0.08, 0.07, 0.1, 0.32],
  court: [1, -0.09, 0.058, 0.12, 0.3],
  raie: [1, -0.09, 0.062, 0.12, 0.3],
  rase: [0.8, -0.075, 0.04, 0.55, 0.3],
  tresCourt: [1, -0.045, 0.07, 0.45, 0.3],
  crete: [1, -0.05, 0.085, 0.16, 0.34],
  undercut: [1, -0.02, 0.07, 0.35, 0.3],
  bas: [1, -0.05, 0.04, 0, 0.42],
  haut: [1, 0.005, 0.09, 0, 0.34],
  blanc: [1, 0.04, 0.082, 0, 0.34],
};
/* t pour la peau, c pour les cheveux et la barbe (l'oreille n'y change rien) */
export function mesures(c) {
  const f = { ...(c.f || {}) };
  /* sous des cheveux qui tombent devant, l'oreille se plaque */
  if (['carre', 'long', 'locks'].includes(c.coupe)) f.or = -6.4;
  for (const [k, v] of Object.entries(FORMES[c.visage] || {})) f[k] = (f[k] || 0) + v;
  const m = (o) => {
    const r = {};
    for (const k of Object.keys(o).sort()) if (o[k] && PAS[k]) r[k] = o[k] * PAS[k];
    return r;
  };
  return { ff: f, t: m(f), c: m({ ...f, or: 0, dec: 0 }) };
}
