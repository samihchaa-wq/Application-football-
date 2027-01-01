/* le tissu et les cheveux ont un peu de retard sur le corps : un ressort par endroit (bas du maillot, manches, jambes du short, pointes des cheveux).
   Le déplacement est donné dans le repère de l'os au repos, la carte graphique l'étale : presque gratuit pour le téléphone */
import * as T from 'three';
const v3 = (...a) => new T.Vector3(...a),
  serre = (x, m) => m * Math.tanh(x / m);
class Ressort {
  /* w : raideur ; z : amortissement ; air : part de l'amortissement qui vient de l'air (ce qui le fait traîner) */
  constructor(w, z, air) {
    Object.assign(this, { w, z, b: 1 - air });
    this.a = v3();
    this.x = v3();
    this.v = v3();
    this.d = v3();
    this.ok = false;
  }
  suit(A, dt) {
    const { a, x, v, d, w, z, b } = this;
    if (!this.ok || !(dt > 0) || dt > 0.12 || A.distanceToSquared(a) > 0.12) {
      a.copy(A);
      x.copy(A);
      v.set(0, 0, 0);
      this.ok = true;
      return d.set(0, 0, 0);
    }
    const n = Math.max(1, Math.ceil(dt / 0.007)),
      h = dt / n,
      k = 1 / (1 + 2 * z * w * h);
    for (const c of ['x', 'y', 'z']) {
      const va = (A[c] - a[c]) / dt;
      let p = a[c],
        X = x[c],
        V = v[c];
      for (let i = 0; i < n; i++) {
        p += va * h;
        V = (V + h * (w * w * (p - X) + 2 * z * w * b * va)) * k;
        X += h * V;
      }
      x[c] = X;
      v[c] = V;
    }
    a.copy(A);
    return d.copy(x).sub(A);
  }
}
export class Souple {
  constructor(S, U) {
    this.S = S;
    this.U = U;
    const R = S.r;
    this.L = [];
    const l = (os, p, u, w, z, air, f) => this.L.push({ os, p: v3(...p).sub(R[os]), u, r: new Ressort(w, z, air), f });
    /* un tissu ne s'étire pas : il remonte et s'écarte, il ne descend presque pas ; et il s'écarte d'autant qu'il glisse, pour ne jamais entrer dans la peau */
    const bas = (d, u) => {
      const l = Math.hypot(d.x, d.z);
      const g = l > 1e-6 ? serre(l, 0.017) / l : 0;
      u.set(
        d.x * g,
        d.y > 0 ? serre(d.y * 1.1, 0.026) : serre(d.y * 0.5, 0.007),
        d.z * g,
        0.45 * l * g + 0.45 * Math.max(0, serre(d.y, 0.026)),
      );
    };
    const jambe = (d, u) => {
      const l = Math.hypot(d.x, d.z),
        g = l > 1e-6 ? serre(l * 0.8, 0.013) / l : 0;
      u.set(
        d.x * g,
        d.y > 0 ? serre(d.y, 0.016) : serre(d.y * 0.5, 0.005),
        d.z * g,
        l * g + 0.3 * Math.max(0, serre(d.y, 0.016)),
      );
    };
    l('bassin', [0, 0.9, 0.1], U.tisM, 16, 0.3, 0.45, bas);
    l('cuisseG', [0.117, 0.627, 0.1], U.tisG, 21, 0.32, 0.45, jambe);
    l('cuisseD', [-0.117, 0.627, 0.1], U.tisD, 21, 0.32, 0.45, jambe);
    /* les cheveux : tout le volume, plus libre aux pointes */
    l('tete', [0, R.tete.y + 0.14, R.tete.z - 0.02], U.tisC, 20, 0.26, 0.35, (d, u) => {
      const l = d.length(),
        g = l > 1e-6 ? serre(l, 0.02) / l : 0;
      u.set(d.x * g, d.y * g, d.z * g, 0);
    });
    this.p = v3();
    this.q = new T.Quaternion();
    this.lac = null;
    this.lv = 0;
    this.lt = 0;
  }
  vide() {
    for (const l of this.L) {
      l.r.ok = false;
      l.u.value.set(0, 0, 0, 0);
    }
    this.lac = null;
    this.U.tisR.value = 0;
  }
  avance(dt) {
    if (!(dt > 0)) return;
    const { S, p, q } = this;
    for (const l of this.L) {
      S.ou(l.os, p);
      const Q = S.m[l.os];
      p.add(l.r.d.copy(l.p).applyQuaternion(Q));
      const d = l.r.suit(p, dt);
      d.applyQuaternion(q.copy(Q).invert());
      l.f(d, l.u.value);
    }
    /* quand il tourne, le bas du maillot tourne après lui */ {
      const Q = S.m.bassin,
        a = Math.atan2(2 * (Q.w * Q.y + Q.x * Q.z), 1 - 2 * (Q.y * Q.y + Q.x * Q.x));
      if (this.lac === null) {
        this.lac = a;
        this.lx = 0;
        this.lv = 0;
      } else {
        let e = a - this.lac;
        e -= 2 * Math.PI * Math.round(e / (2 * Math.PI));
        this.lac = a;
        const n = Math.max(1, Math.ceil(dt / 0.007)),
          h = dt / n,
          w = 15,
          z = 0.34,
          va = e / dt;
        for (let i = 0; i < n; i++) {
          this.lv = (this.lv - h * w * w * this.lx) / (1 + 2 * z * w * h);
          this.lx += h * (this.lv - va);
        }
      }
      this.U.tisR.value = serre(this.lx, 0.17);
    }
  }
}
