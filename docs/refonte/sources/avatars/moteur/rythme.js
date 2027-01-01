/* Le rythme : avancer du bon temps à chaque image, et savoir si l'appareil peine. */
const BATS = [1000 / 120, 1000 / 90, 1000 / 60, 1000 / 30];

export class Rythme {
  constructor(gl) {
    this.gl = gl;
    this.ecarts = [];
    this.charges = [];
    this.bat = 1000 / 60;
    this.borne = null;
    this.tic = 0;
    this.rates = 0;
    this.gpu = 0;
    this.zero();
  }
  zero() {
    this.n = this.cum = this.lent = 0;
    this.charges.length = 0;
  }
  /* l'écran bat à un rythme régulier : on avance d'un nombre entier de battements, pour que le mouvement ne tremble pas */
  regulier(ms) {
    const E = this.ecarts;
    if (ms > 0 && ms < 60) {
      E.push(ms);
      if (E.length > 24) E.shift();
      if (E.length > 11) {
        const m = [...E].sort((a, b) => a - b)[E.length >> 2];
        let b = m,
          e = 0.12;
        for (const c of BATS) {
          const d = Math.abs(m / c - 1);
          if (d < e) {
            e = d;
            b = c;
          }
        }
        this.bat = b;
      }
    }
    const k = Math.round(ms / this.bat);
    return k > 0 && Math.abs(ms - k * this.bat) < this.bat * 0.22 ? k * this.bat : ms;
  }
  /* le vrai temps de dessin : une borne posée derrière l'image, qu'on regarde passer.
     Un téléphone bridé à 30 images par seconde (économie d'énergie) n'est pas un téléphone lent */
  sonde() {
    if (this.borne || this.rates > 4 || ++this.tic % 20) return;
    const gl = this.gl;
    let f = null;
    try {
      f = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
      gl.flush();
    } catch {
      /* pas de borne possible ici */
    }
    if (!f) {
      this.rates = 9;
      return;
    }
    this.borne = f;
    const t0 = performance.now(),
      voit = () => {
        const d = performance.now() - t0,
          vu = gl.getSyncParameter(f, gl.SYNC_STATUS) === gl.SIGNALED;
        if (!vu && d < 70 && !gl.isContextLost()) {
          setTimeout(voit, 2);
          return;
        }
        gl.deleteSync(f);
        this.borne = null;
        if (!vu) {
          this.rates++;
          return;
        }
        this.rates = 0;
        this.charges.push(d);
        if (this.charges.length > 7) this.charges.shift();
        this.gpu = [...this.charges].sort((a, b) => a - b)[this.charges.length >> 1];
      };
    setTimeout(voit, 2);
  }
  /* vrai quand l'appareil peine depuis un moment : c'est le moment d'alléger l'image */
  peine(ms) {
    if (ms > 250) return false;
    this.n++;
    this.cum += ms;
    if (this.n < 45) return false;
    const m = this.cum / this.n,
      s = [...this.ecarts].sort((a, b) => a - b),
      bride =
        this.charges.length > 3
          ? this.gpu < 18
          : Math.abs(m - 1000 / 30) < 1.8 && s.length > 5 && s[s.length - 3] - s[2] < 5;
    this.n = this.cum = 0;
    if (m <= 26 || bride) {
      this.lent = 0;
      return false;
    }
    if (++this.lent < 2) return false;
    this.zero();
    return true;
  }
}
