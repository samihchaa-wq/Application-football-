/* Le calcul des joueurs de l'accueil, à part : la page reste fluide pendant qu'ils se préparent.
   Reçoit {id, commun} | {id, joueur: {c: les choix, coul: les couleurs}} | {id, gestes: niveau} ; rend {id, r} ou {id, rate}.
   Va chercher les pièces lui-même : l'écran n'a rien à déplier. */
import { Reserve } from './reserve.js';
import { Fabrique } from './leger.js';

/* global __EQUIPE__, __GESTES__ */
const page = typeof document !== 'undefined',
  ici = (page ? document.currentScript.src : self.location.href).replace(/[^/]*$/, ''),
  R = new Reserve({ ...__EQUIPE__, ...__GESTES__ }, async (fichier) => {
    const r = await fetch(ici + fichier);
    if (!r.ok) throw new Error(`${fichier} : ${r.status}`);
    return new Uint8Array(await r.arrayBuffer());
  });
let F = null;
async function fabrique() {
  const [D] = await R.prends('equipe');
  return (F ||= new Fabrique(D));
}
/* la pièce d'une coupe ; un crâne nu n'en a pas */
async function coupe(c) {
  const n = 'equipe-' + c.coupe + (c.cotes === 'naturels' ? '' : '-' + c.cotes);
  return R.a(n) ? (await R.prends(n))[0] : null;
}
const FAIT = {
  commun: async () => ({ r: (await fabrique()).commun() }),
  async joueur({ c, coul }) {
    const [f, K] = await Promise.all([fabrique(), coupe(c)]),
      r = {
        tete: f.tete(c, K),
        objets: f.objets(c, K),
        branches: K ? K.branches : [],
        visage: f.image(c, coul, K),
        /* sous une casquette, on ne voit que les cheveux ras */
        cheveux: c.casquette ? null : f.cheveux(c, K),
      };
    /* ce qui vient d'être calculé part sans être recopié ; ce qui ressert reste ici */
    return { r, pars: [r.visage, r.tete.P, r.tete.N, ...Object.values(r.cheveux || {})].filter((a) => a?.buffer) };
  },
  gestes: async (niveau) => ({ r: await R.prends(...Array.from({ length: niveau }, (_, i) => `gestes-${i + 1}`)) }),
};
async function traite({ id, ...q }) {
  try {
    const [genre] = Object.keys(q),
      { r, pars = [] } = await FAIT[genre](q[genre]);
    return [{ id, r }, pars.map((a) => a.buffer)];
  } catch (e) {
    return [{ id, rate: String(e?.message || e) }, []];
  }
}
if (page) window.PFEquipier = async (q) => ({ data: (await traite(q))[0] });
else {
  self.onmessage = async ({ data }) => self.postMessage(...(await traite(data)));
  self.postMessage('là');
}
