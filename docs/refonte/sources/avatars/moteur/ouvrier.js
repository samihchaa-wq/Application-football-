/* les longs calculs, à part : la page reste fluide pendant qu'une coupe pousse.
   reçoit {t} les racines communes, {nom,K} une coupe, {id,q,nom} un travail ; rend {id,r} */
import { travail, tableaux } from './pousse.js';
const K = new Map(),
  T = {};
/* T : racines communes et tête au repos */ let ordre = [];
self.onmessage = ({ data: d }) => {
  if (d.t) Object.assign(T, d.t);
  if (d.K) K.set(d.nom, d.K);
  if (!d.q) return;
  try {
    const k = d.q.genre === 'cheveux' ? K.get(d.nom) : T.tete;
    /* on ne garde dépliées que les dernières coupes */ if (d.q.genre === 'cheveux')
      ordre = [d.nom, ...ordre.filter((n) => n !== d.nom)];
    for (const n of ordre.splice(6)) {
      const o = K.get(n);
      if (o) o.C = null;
    }
    const r = travail(d.q, k, T.tapis, T.tete);
    self.postMessage({ id: d.id, r }, tableaux(r));
  } catch (e) {
    self.postMessage({ id: d.id, rate: String((e && e.message) || e) });
  }
};
