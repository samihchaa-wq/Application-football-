/* Les couleurs d'un avatar, et ce qui en découle : teint, racines, sourcils, barbe. Les mêmes en grand et vu de loin. */
import * as T from 'three';
/* ---------- couleurs : celles de l'application, telles qu'on les voit en pleine lumière */
export const PEAUX = ['#f7d5b4', '#f1bd88', '#dd9d68', '#c68250', '#a5683f', '#85502f', '#633a22', '#4a2b1b'];
export const CHEVEUX = [
  '#171716',
  '#3a2820',
  '#53392c',
  '#7d5233',
  '#bd8a4e',
  '#e4bd82',
  '#8f4420',
  '#8b8a88',
  '#d8d5ce',
];
export const IRIS = {
  marron: '#6a3e26',
  noir: '#3a241c',
  noisette: '#8f6430',
  vert: '#5b8450',
  bleu: '#4c82b4',
  gris: '#7f8f98',
};
export const melange = (a, b, t) => new T.Color(a).lerp(new T.Color(b), t);
export const clarte = (c) => {
  const k = new T.Color(c);
  return 0.3 * k.r + 0.6 * k.g + 0.1 * k.b;
};
export function tonsPeau(c) {
  const l = Math.min(1, clarte(c) / 0.6),
    a = Math.log(clarte('#f1bd88')),
    b = Math.log(clarte('#85502f'));
  return {
    c,
    ton: Math.max(0, Math.min(1, (a - Math.log(clarte(c))) / (a - b))),
    levre: melange('#2e0f0a', '#8a3a22', l),
    pli: melange(c, '#4a1c0c', 0.55),
    rose: l,
  };
}
/* chaud : 1 pour un blond ou un roux, 0 pour un gris ou un blanc */
export const chaud = (k) => {
  const M = Math.max(k.r, k.g, k.b),
    m = Math.min(k.r, k.g, k.b);
  return T.MathUtils.smoothstep(1 - m / Math.max(M, 1e-3), 0.25, 0.6);
};
/* des cheveux clairs ont des ombres plus douces et un reflet plus fort : [teinte retirée, force du reflet] */
export const reflets = (cl) => [
  0.1 + 0.65 * T.MathUtils.smoothstep(cl, 0.06, 0.3),
  1 + 0.9 * T.MathUtils.smoothstep(cl, 0.06, 0.45),
];
/* les cheveux ras peints sur la peau */
export const poilPeint = (k, cl) =>
  melange(
    k,
    chaud(k) > 0.5 ? '#b0601c' : '#6d5a4e',
    (chaud(k) > 0.5 ? 0.46 : 0.34) * T.MathUtils.smoothstep(cl, 0.06, 0.35),
  );
/* les sourcils : la couleur des cheveux, un peu plus foncée quand ils sont clairs, et toujours lisibles sur la peau */
export const sourcil = (k, cl, peau) => {
  const te = chaud(k),
    q = melange(k, te > 0.5 ? '#662c0a' : '#33271e', (te > 0.5 ? 0.62 : 0.42) * T.MathUtils.smoothstep(cl, 0.05, 0.4)),
    m = 0.42 * clarte(peau),
    l = clarte(q);
  return l > m ? q.multiplyScalar(m / l) : q;
};
/* la barbe, si on n'a pas choisi sa couleur : toujours un peu plus foncée que les cheveux ; chez un blond, plus rousse */
export const barbeDe = (k) => {
  const te = chaud(k),
    l = T.MathUtils.smoothstep(clarte(k), 0.05, 0.28);
  return melange(
    k,
    te > 0.5 ? melange('#17140f', '#a0521a', l) : melange('#17140f', '#5c5650', l),
    0.22 + 0.08 * l * te,
  );
};
