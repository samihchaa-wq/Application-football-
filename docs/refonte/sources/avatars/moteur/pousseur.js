/* fait faire les longs calculs à part, et les range. Si l'appareil refuse, tout se fait sur place : plus lent, mais juste. */
import { travail } from './pousse.js';
/* les cheveux partent de leur coupe ; la peau, la barbe et les sourcils, de la tête au repos */
const source = (D, q) => (q.genre === 'cheveux' ? D.coupes[q.nom].brins : null),
  tete = (vi) => vi.auRepos || (vi.auRepos = { P: vi.P0, N: vi.N0, I: vi.anc.I });
export const surPlace = (D, vi, q) => travail(q, source(D, q) || tete(vi), D.tapis, tete(vi));
/* rien que les données d'origine : ni les coupes déjà dépliées, ni les ombres de la peau */
const brut = (k) => ({
    c: k.c,
    ras: k.ras,
    opacite: k.opacite,
    g0: k.g0,
    zone: k.zone,
    g: (k.g || []).map(({ n, nt, lo, hi, ec, rac, d, den }) => ({ n, nt, lo, hi, ec, rac, d, den })),
  }),
  brutT = (t) => t && { n: t.n, lo: t.lo, hi: t.hi, rac: t.rac, nor: t.nor, sens: t.sens, bord: t.bord, dz: t.dz };
export class Pousseur {
  /* cree : rend un Worker, ou lève une erreur */
  constructor(D, cree) {
    this.D = D;
    this.n = 0;
    this.at = new Map();
    this.vu = new Set();
    this.w = null;
    try {
      this.w = cree();
    } catch {
      return;
    }
    this.w.onmessage = ({ data: d }) => {
      const a = this.at.get(d.id);
      if (!a) return;
      this.at.delete(d.id);
      if (d.rate) this.panne(d.rate);
      a(d.rate ? null : d.r);
    };
    this.w.onerror = (e) => {
      e.preventDefault?.();
      this.panne(e.message);
    };
    this.w.postMessage({ t: { tapis: brutT(D.tapis) } });
  }
  /* en panne : ceux qui attendent repartent sans rien, et le calcul se fera sur place */
  panne(m) {
    this.rate = m || 'panne';
    try {
      this.w?.terminate();
    } catch {}
    this.w = null;
    for (const a of this.at.values()) a(null);
    this.at.clear();
  }
  demande(q, vi) {
    return new Promise((ok) => {
      if (!this.w) return ok(null);
      const id = ++this.n,
        nom = q.genre + ' ' + q.nom,
        m = { id, q, nom };
      if (!this.vu.size) {
        const { P, N, I } = tete(vi);
        m.t = { tete: { P, N, I } };
      }
      if (!this.vu.has(nom)) {
        this.vu.add(nom);
        if (q.genre === 'cheveux') m.K = brut(source(this.D, q));
      }
      this.at.set(id, ok);
      try {
        this.w.postMessage(m);
      } catch (e) {
        this.panne(e.message);
      }
    });
  }
  arrete() {
    this.panne('arrêt');
  }
}
