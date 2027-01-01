/* Les joueurs de l'accueil : ce que la scène leur demande (window.PFEquipe).
   Un joueur = des choix + une tenue. Ses volumes se calculent à part (equipier.js) ; deux avatars identiques ne sont calculés qu'une fois. */
import * as T from 'three';
import { poseLumieres } from './matiere.js';
import { Figurine, Modele, Silhouette, couleurs } from './figurine.js';
import { reglage, tenue } from './choix.js';
import { FINESSE } from './brins.js';
import { ballon } from './balle.js';
import { Troupe } from './troupe.js';
import { portrait } from './portrait.js';

/* global __EQUIPIER__ */
const ici = document.currentScript.src.replace(/[^/]*$/, '');

/* ---------- l'équipier : un aide à part, ou sur place si l'appareil n'en veut pas */
const equipier = (() => {
  const attend = new Map();
  let n = 0,
    envoie = null;
  const rend = ({ data: { id, r, rate } }) => {
      const a = attend.get(id);
      attend.delete(id);
      if (!a) return;
      if (rate) a[1](new Error(rate));
      else a[0](r);
    },
    /* le même fichier, lu par la page : plus lent, mais juste */
    surPlace = () =>
      new Promise((ok, non) => {
        const s = document.createElement('script');
        s.src = ici + __EQUIPIER__;
        s.onload = () => ok((q) => window.PFEquipier(q).then(rend));
        s.onerror = () => non(new Error('équipier absent'));
        document.head.append(s);
      }),
    aide = () =>
      new Promise((ok, non) => {
        const w = new Worker(ici + __EQUIPIER__);
        w.onmessage = (e) => {
          /* le premier mot dit qu'il est là */
          if (e.data === 'là') ok((q) => w.postMessage(q));
          else rend(e);
        };
        w.onerror = (e) => {
          e.preventDefault?.();
          non(new Error(e.message));
          for (const a of attend.values()) a[1](new Error('équipier en panne'));
          attend.clear();
          envoie = null;
        };
      });
  return async (q) => {
    envoie ||= aide().catch(surPlace);
    const f = await envoie;
    return new Promise((ok, non) => {
      const id = ++n;
      attend.set(id, [ok, non]);
      f({ ...q, id });
    });
  };
})();

/* ---------- les pièces communes, une fois ; un échec (réseau coupé) se retente à la demande suivante */
let D = null,
  route = null;
function commun() {
  if (D) return D;
  route ||= equipier({ commun: 1 })
    .then((d) => {
      poseLumieres(d.lumieres);
      return (D = d);
    })
    .finally(() => (route = null));
  return route;
}

/* ---------- les avatars déjà calculés : ceux qu'un joueur porte, et les derniers posés */
const M = new Map();
function modele(c) {
  const cle = JSON.stringify([
    c.peau,
    c.visage,
    c.yeux,
    c.iris,
    c.ecart,
    c.aile,
    c.sourcils,
    c.nez,
    c.bouche,
    c.levres,
    c.marques,
    c.f,
    c.coupe,
    c.cotes,
    c.cheveuxC,
    c.bandeau,
    c.barbe,
    c.barbeC,
    c.lunettes,
    c.lunettesC,
    c.corpulence,
    c.epaules,
    c.casquette,
  ]);
  let m = M.get(cle);
  if (m) M.delete(cle);
  else {
    const coul = couleurs(c);
    m = Promise.all([commun(), equipier({ joueur: { c, coul: coul.peint } })]).then(
      ([d, r]) => new Modele(d, c, coul, r),
    );
    m.catch(() => M.delete(cle));
  }
  M.set(cle, m);
  return m;
}
/* on ne garde pas les volumes de tous ceux qui sont passés */
async function range() {
  for (const [cle, p] of [...M].slice(0, Math.max(0, M.size - 24))) {
    const m = await p.catch(() => null);
    if (m && !m.porte) {
      M.delete(cle);
      m.fini();
    }
  }
}

/* avatar : les choix enregistrés, ou rien pour l'avatar de départ. Rend une figurine debout, encore sans tenue */
async function joueur(avatar, o = {}) {
  const c = { ...reglage(avatar || {}, null), casquette: !!o.casquette },
    m = await modele(c),
    f = new Figurine(D, m);
  range();
  return f;
}

/* sans 3D : son squelette et ses couleurs */
const silhouette = async (avatar) => new Silhouette(await commun(), reglage(avatar || {}, null));

/* son visage seul, en image fixe (les octets d'un PNG). kit : [maillot, garniture, motif] */
const visage = (avatar, { kit, gardien, cote }) =>
  portrait(async () => {
    const f = await joueur(avatar);
    f.habille(tenue(kit, { gardien }));
    return f;
  }, cote);

/* ---------- les gestes, par niveau */
const G = [];
async function gestes(niveau) {
  if (G.length < niveau) for (const [i, g] of (await equipier({ gestes: niveau })).entries()) G[i] ||= g;
  return G.slice(0, niveau);
}

window.PFEquipe = { joueur, silhouette, visage, gestes, tenue, commun, ballon, Troupe, FINESSE, T };
