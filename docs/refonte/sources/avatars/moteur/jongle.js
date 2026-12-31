/* Le jonglage : le mouvement calculé (52 nombres par instant) → les os de l'avatar. */
import * as T from 'three';
export class Articule {
  constructor(D) {
    this.D = D;
    this.ax = D.art.map((a) => new T.Vector3(a[1], a[2], a[3]).normalize());
    this.par = D.os.map((_, i) => D.art.map((a, k) => (a[0] === i ? k : -1)).filter((k) => k >= 0));
    this.q = new T.Quaternion();
  }
  /* v : tableau, o : où commence l'instant */
  pose(S, v, o = 0) {
    const D = this.D,
      m = S.m;
    S.bassin.set(v[o], v[o + 1], v[o + 2]);
    D.os.forEach((n, i) => {
      const M = m[n];
      if (D.pere[i] < 0) M.identity();
      else M.copy(m[D.os[D.pere[i]]]);
      for (const k of this.par[i]) M.multiply(this.q.setFromAxisAngle(this.ax[k], v[o + 3 + k]));
    });
    for (const c of ['G', 'D']) {
      m['coude' + c].copy(m['bras' + c]).slerp(m['avbras' + c], 0.5);
      m['genou' + c].copy(m['cuisse' + c]).slerp(m['tibia' + c], 0.5);
      m['doigts' + c].copy(m['main' + c]);
    }
  }
}
