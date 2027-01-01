/* le visage tient son expression. Seuls les yeux vivent : ils te regardent, bougent à peine, et clignent de temps en temps */
import { HUMEURS } from './humeurs.js';
const al = (a, b) => a + Math.random() * (b - a),
  deux = (v, d) => (Array.isArray(v) ? [...v] : [v ?? d, v ?? d]);
export class Vie {
  constructor() {
    this.t = 0;
    this.pose('calme');
  }
  pose(nom) {
    const d = (typeof nom === 'object' ? nom : HUMEURS[nom]) || HUMEURS.calme;
    this.d = d;
    this.h = deux(d.h, 0.88);
    this.b = deux(d.b, 0);
    this.cl = -9;
    this.clS = this.t + al(1.6, 3.2);
    this.gS = this.t + al(0.8, 1.6);
    this.cg = [0, 0];
    this.g = [0, 0];
    this.e = { ...d, h: [...this.h], b: [...this.b], gx: 0, gy: 0 };
  }
  avance(dt) {
    this.t += dt;
    const t = this.t,
      e = this.e;
    if (dt) {
      if (t > this.gS) {
        this.cg = [al(-0.0007, 0.0007), al(-0.0005, 0.0005)];
        this.gS = t + al(0.8, 2.4);
      }
      if (t > this.clS) {
        this.cl = t;
        this.clS = t + (Math.random() < 0.14 ? 0.32 : al(2.2, 5.6));
      }
    }
    const k = 1 - Math.exp(-dt * 38);
    for (const i of [0, 1]) this.g[i] += (this.cg[i] - this.g[i]) * k;
    const u = (t - this.cl) / 0.21,
      cl =
        u >= 0 && u < 1
          ? u < 0.36
            ? Math.sin(((u / 0.36) * Math.PI) / 2)
            : Math.pow(Math.cos((((u - 0.36) / 0.64) * Math.PI) / 2), 1.3)
          : 0;
    for (const i of [0, 1]) {
      e.h[i] = this.h[i] * (1 - cl);
      e.b[i] = this.b[i] + 0.22 * cl;
    }
    e.gx = this.g[0];
    e.gy = this.g[1];
    return e;
  }
}
