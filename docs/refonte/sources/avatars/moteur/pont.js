/* Ce que l'appli demande au personnage : window.PFAvatar.
     monter(hôte, état, prévenu)   l'afficher dans un cadre ; prévenu(null) quand il est là, prévenu(message) si l'appareil ne sait pas faire
     etat(hôte, état)              changer ce qu'on voit
     tourne(hôte, dx, fini)        le tourner du doigt
     fin(hôte)                     le retirer
   état (JSON) : {avatar, kit: [corps, garniture, motif], gardien, niveau: 1 à 5, vue}
   Rien n'est téléchargé tant qu'aucun écran ne le demande, et chaque pièce une seule fois. */
import { Reserve } from './reserve.js';
import { Pousseur } from './pousseur.js';
import { poseLumieres } from './matiere.js';
import { Vitrine } from './vitrine.js';
import { reglage, tenue } from './choix.js';

/* global __MANIFESTE__, __OUVRIER__ */
const ici = document.currentScript.src.replace(/[^/]*$/, ''),
  calme = matchMedia('(prefers-reduced-motion: reduce)'),
  lis = async (fichier) => {
    const r = await fetch(ici + fichier);
    if (!r.ok) throw new Error(`${fichier} : ${r.status}`);
    return new Uint8Array(await r.arrayBuffer());
  },
  R = new Reserve(__MANIFESTE__, lis);

/* ---------- les pièces communes, une fois */
const D = { coupes: { aucune: { pieces: [] } } };
let pousseur = null;
async function pieces(coupe) {
  const nom = 'coupe-' + coupe,
    [t, c, k] = await R.prends('tete', 'corps', ...(R.a(nom) ? [nom] : []));
  if (!D.tete) {
    poseLumieres(t.lumieres);
    Object.assign(D, { tete: t.tete, os: t.os, tapis: t.tapis, ore: t.ore, corps: c.corps });
    pousseur = new Pousseur(D, () => new Worker(ici + __OUVRIER__));
  }
  if (k && !D.coupes[coupe]) D.coupes[coupe] = { pieces: k.base || [], brins: k.brins };
}
const gestes = (niveau) => R.prends(...Array.from({ length: niveau }, (_, i) => `gestes-${i + 1}`));

/* ---------- la vitrine : une seule pour toute l'appli */
let V = null,
  hote = null,
  voulu = null,
  prevenir = null,
  encours = false,
  menage = 0;
function panne(e) {
  console.warn('avatar', e);
  const p = prevenir;
  range();
  hote = voulu = prevenir = null;
  p?.(String(e?.message || e));
}
function range() {
  clearTimeout(menage);
  V?.fini();
  V = null;
}
/* un seul calcul à la fois : si on touche dix coupes d'affilée, seule la dernière est calculée */
async function applique() {
  if (encours) return;
  encours = true;
  try {
    while (voulu) {
      const e = voulu,
        c = reglage(e.avatar, tenue(e.kit, e));
      voulu = null;
      await pieces(c.coupe);
      if (!hote) return;
      if (!V) {
        V = new Vitrine(D, { pousseur, calme: () => calme.matches, surPanne: panne });
        V.va(hote);
      }
      await V.av.prepare(c);
      if (!V) return;
      V.regle(c);
      if (e.vue === 'corps') {
        const G = await gestes(e.niveau);
        if (!V) return;
        V.joue(G, e.niveau);
      }
      V.regarde(e.vue);
      if (!V.prete) V.ouvre();
      if (hote) prevenir?.(null);
    }
  } catch (e) {
    panne(e);
  } finally {
    encours = false;
  }
  if (voulu) applique();
}

window.PFAvatar = {
  monter(el, etat, prevenu) {
    clearTimeout(menage);
    if (hote && hote !== el) V?.quitte();
    hote = el;
    prevenir = prevenu;
    voulu = JSON.parse(etat);
    V?.va(el);
    applique();
  },
  etat(el, etat) {
    if (el !== hote) return;
    voulu = JSON.parse(etat);
    applique();
  },
  tourne(el, dx, fini) {
    if (el === hote) V?.tourne(dx, fini);
  },
  fin(el) {
    if (el !== hote) return;
    hote = voulu = prevenir = null;
    V?.quitte();
    /* on revient souvent tout de suite : la mémoire n'est rendue qu'un peu après */
    menage = setTimeout(range, 20000);
  },
  /* pour les essais */
  get _() {
    return { V, R, D, libre: !encours && !voulu };
  },
};
