/* La vitrine : un seul personnage, en grand. De près pour choisir son visage ; en pied, sur l'herbe, quand il jongle. */
import * as T from 'three';
import { Avatar } from './avatar.js';
import { Squelette, poseVie, eu } from './poses.js';
import { ballon } from './balle.js';
import { gazon } from './sol.js';
import { BOUCHES } from './humeurs.js';
import { FINESSE } from './brins.js';
import { Souple } from './souple.js';
import { Vie } from './vie.js';
import { Jeu } from './jeu.js';
import { Rythme } from './rythme.js';

const rad = Math.PI / 180,
  FOV = 9,
  Y = new T.Vector3(0, 1, 0),
  pince = T.MathUtils.clamp;
/* d'où on le regarde. y, h : milieu et hauteur montrés, dans le repère de la tête ; sans eux, le cadre s'ajuste à la coiffure */
const VUES = {
  corps: { az: -28 },
  face: { az: 0 },
  yeux: { az: 0, y: -0.004, h: 0.3 },
  sourcils: { az: 0, y: 0.012, h: 0.3 },
  nez: { az: -32, y: -0.045, h: 0.3 },
  bouche: { az: 0, y: -0.075, h: 0.3 },
  oreilles: { az: -28 },
  cheveux: { az: -24 },
  barbe: { az: -14 },
  lunettes: { az: -10 },
};

export class Vitrine {
  /* D : les pièces du personnage ; o.pousseur : les longs calculs, à part ; o.calme : l'appareil demande moins d'animations */
  constructor(D, o = {}) {
    this.D = D;
    this.calme = o.calme || (() => false);
    this.surPanne = o.surPanne || (() => {});
    const toile = (this.toile = document.createElement('canvas')),
      gl = toile.getContext('webgl2', {
        alpha: true,
        antialias: true,
        premultipliedAlpha: true,
        powerPreference: 'high-performance',
      });
    if (!gl) throw new Error('3D refusée');
    toile.style.cssText =
      'position:absolute;inset:0;width:100%;height:100%;display:block;pointer-events:none;opacity:0;transition:opacity .14s';
    const rendu = (this.rendu = new T.WebGLRenderer({ canvas: toile, context: gl, alpha: true, antialias: true }));
    rendu.setClearColor(0, 0);
    rendu.toneMapping = T.NoToneMapping;
    this.pr = this.pr0 = pince(devicePixelRatio || 1, 1, 2);
    this.R = new Rythme(gl);
    this.sc = new T.Scene();
    this.plateau = new T.Group();
    this.av = new Avatar(D, { pousseur: o.pousseur });
    this.S = new Squelette(this.av);
    this.bal = ballon();
    this.sol = gazon();
    this.sc.add(this.plateau, this.sol);
    this.plateau.add(this.av.g, this.bal);
    this.cam = new T.PerspectiveCamera(FOV, 1, 0.1, 80);
    this.vie = new Vie();
    this.TI = new Souple(this.S, this.av.U);
    this.JU = null;
    this.vue = '';
    this.az = this.vaz = this.t = this.W = this.H = this.dernier = 0;
    this.cible = null;
    this.but = { y: 1.55, h: 0.6, l: 0.5, el: 0, x: 0, z: 0, f: FOV };
    this.C = { ...this.but };
    this.oeil = new T.Vector3(0, 1.5, 4);
    this.a = new T.Vector3();
    this.b = new T.Vector3();
    this.prete = this.attend = this.tenu = this.sale = false;
    this.vu = true;
    this.hote = null;
    this.surImage = (ms) => {
      this.attend = false;
      try {
        this._image(ms);
      } catch (e) {
        this.surPanne(e);
      }
    };
    this.surRetour = () => {
      this.dernier = 0;
      if (!document.hidden) this.demande();
    };
    document.addEventListener('visibilitychange', this.surRetour);
    toile.addEventListener('webglcontextlost', (e) => {
      e.preventDefault();
      this.surPanne(new Error('3D perdue'));
    });
  }

  /* ---------- où elle s'affiche */
  va(hote) {
    this.hote = hote;
    hote.append(this.toile);
    this.oRes?.disconnect();
    this.oVu?.disconnect();
    this.oRes = new ResizeObserver(() => {
      this.aTailler = 0;
      this._taille();
      this.demande();
    });
    this.oRes.observe(hote);
    this.oVu = new IntersectionObserver((e) => {
      this.vu = e[e.length - 1].isIntersecting;
      if (this.vu) this.demande();
    });
    this.oVu.observe(hote);
    this._taille();
    this.dernier = 0;
    this.demande();
  }
  quitte() {
    this.oRes?.disconnect();
    this.oVu?.disconnect();
    this.toile.remove();
    this.hote = null;
  }
  fini() {
    this.quitte();
    this.mort = true;
    document.removeEventListener('visibilitychange', this.surRetour);
    clearTimeout(this.coupe);
    this.rendu.dispose();
    this.rendu.forceContextLoss();
  }

  /* ---------- ce qu'elle montre */
  /* choix : le réglage complet du personnage ; à appeler après av.prepare(choix), pour que rien ne se fige */
  regle(choix) {
    this.av.regle(choix);
    this.JU?.coiffe();
    this.vie.pose(BOUCHES[choix.bouche]);
    this._vise();
    this.sale = true;
    this.demande();
  }
  /* les gestes, rangés par niveau : il ne fait que ceux du sien */
  joue(gestes, niveau) {
    if (!this.JU) {
      const [un, ...autres] = gestes;
      this.JU = new Jeu(this.S, un, { niveau });
      this.JU.vu = 'D';
      for (const g of autres) this.JU.B.plus(g);
      this.JU.coiffe();
    } else if (niveau !== this.niveau) for (const g of gestes) this.JU.B.plus(g);
    if (niveau === this.niveau) return;
    this.niveau = niveau;
    this._vise();
    if (this.vue === 'corps') this._repart();
  }
  /* passer du visage au jongle change tout : on coupe un instant. Entre deux vues du visage, la caméra glisse */
  regarde(vue) {
    if (vue === this.vue || !VUES[vue]) return;
    const saute = (vue === 'corps') !== (this.vue === 'corps'),
      va = () => {
        this.vue = vue;
        this.vaz = 0;
        this.cible = VUES[vue].az;
        /* en pied et en mouvement, la tête est petite : moins de cheveux, un peu plus larges, sans différence visible */
        FINESSE.v = vue === 'corps' ? 0.6 : 1;
        if (vue === 'corps') this._repart();
        else {
          this.TI.vide();
          this.bal.visible = this.sol.visible = false;
        }
        if (saute || !this.prete) {
          this.az = this.cible;
          this.cible = null;
        }
        /* il prend la pose avant qu'on cadre : la tête n'est pas au même endroit debout et en mouvement */
        this._place();
        this._pose(0);
        this._vise();
        if (saute || !this.prete) Object.assign(this.C, this.but);
        this.sale = true;
        this.demande();
      };
    clearTimeout(this.coupe);
    if (!saute || !this.prete) {
      va();
      return;
    }
    this.toile.style.opacity = 0;
    this.coupe = setTimeout(() => {
      va();
      requestAnimationFrame(() => (this.toile.style.opacity = 1));
    }, 140);
  }
  /* la première image est prête : elle apparaît */
  ouvre() {
    this.prete = true;
    this.toile.style.opacity = 1;
    this.dernier = 0;
    this.demande();
  }
  /* on le tourne du doigt */
  tourne(dx, fini) {
    if (fini) {
      this.tenu = false;
      if (performance.now() - (this.tT || 0) > 90) this.vaz = 0;
      this.demande();
      return;
    }
    const m = performance.now(),
      d = dx * -0.45;
    if (!this.tenu) {
      this.tenu = true;
      this.vaz = 0;
      this.cible = null;
      this.tT = m;
    }
    this.az += d;
    this.vaz = 0.6 * this.vaz + (0.4 * d * 1000) / Math.max(4, m - this.tT);
    this.tT = m;
    this.sale = true;
    this.demande();
  }

  /* ---------- une image */
  demande() {
    if (this.prete && this.hote && !this.attend && !this.mort) {
      this.attend = true;
      requestAnimationFrame(this.surImage);
    }
  }
  _taille() {
    if (!this.hote) return;
    const w = Math.round(this.hote.clientWidth),
      h = Math.round(this.hote.clientHeight);
    if (!w || !h) return;
    this.W = w;
    this.H = h;
    this.rendu.setPixelRatio(this.pr);
    this.rendu.setSize(w, h, false);
    this.sale = true;
  }
  _image(ms) {
    if (this.mort || !this.hote) return;
    const vif = !this.calme(),
      dt = this.dernier ? pince(this.R.regulier(ms - this.dernier) / 1000 || 0, 0, 0.05) : 0;
    if (vif && this.dernier && this.vu && !document.hidden && this.R.peine(ms - this.dernier)) this._allege();
    this.dernier = ms;
    if (!this.W) this._taille();
    /* l'image change de finesse quand le ballon est loin : on ne le voit pas */
    if (this.aTailler && (this.vue !== 'corps' || !this.JU?.bal.vu || ms - this.aTailler > 4000)) {
      this.aTailler = 0;
      this._taille();
    }
    if (!this.vu || !this.W) return;
    let bouge = this.sale;
    this.sale = false;
    const k = vif ? 1 - Math.exp(-dt * 7) : 1,
      { but, C } = this;
    for (const c in but) {
      const e = but[c] - C[c];
      if (Math.abs(e) > 1e-4) {
        C[c] += e * k;
        bouge = true;
      } else C[c] = but[c];
    }
    if (this.cible !== null) {
      const e = ((((this.cible - this.az + 540) % 360) + 360) % 360) - 180;
      if (Math.abs(e) < 0.05 || !vif) {
        this.az = this.cible;
        this.cible = null;
      } else this.az += e * k;
      bouge = true;
    } else if (!this.tenu && Math.abs(this.vaz) > 0.5) {
      this.az += this.vaz * dt;
      this.vaz *= Math.exp(-dt * 3);
      bouge = true;
    }
    if (!vif && !bouge && this.dernierRendu) {
      this.dernier = 0;
      return;
    }
    this.t += dt;
    this._place();
    this._pose(vif ? dt : 0);
    this.rendu.render(this.sc, this.cam);
    this.dernierRendu = true;
    if (vif) {
      this.R.sonde();
      /* la suite du jonglage se prépare entre deux images, par petits morceaux */
      if (this.vue === 'corps' && this.JU?.mur())
        setTimeout(() => {
          const t0 = performance.now();
          while (this.JU && this.vue === 'corps' && this.JU.decide() && performance.now() - t0 < 2);
        }, 0);
    }
    if (vif || bouge || this.tenu) this.demande();
    else this.dernier = 0;
  }
  /* si l'appareil peine, on allège l'image avant qu'elle saccade. Les cheveux restent fins : on compte surtout sur une image un peu moins fine */
  _allege() {
    if (FINESSE.q * 1.1 > this.pr / this.pr0 && FINESSE.q > 0.65) FINESSE.q *= 0.8;
    else if (this.pr > 1.25) {
      this.pr = Math.max(1.25, this.pr - 0.35);
      this.aTailler = performance.now();
    }
  }
  _place() {
    const { C, plateau, cam, W, H } = this,
      f = Math.tan((C.f / 2) * rad),
      asp = W / H || 1,
      d = Math.max(C.h / 2 / f, C.l / 2 / (f * asp)),
      e = C.el * rad;
    plateau.rotation.y = -this.az * rad;
    plateau.position.set(-C.x, 0, -C.z).applyAxisAngle(Y, -this.az * rad);
    this.sol.rotation.y = plateau.rotation.y;
    this.sol.position.copy(plateau.position);
    cam.aspect = asp;
    cam.fov = C.f;
    cam.position.set(0, C.y + Math.sin(e) * d, Math.cos(e) * d);
    cam.lookAt(0, C.y, 0);
    cam.updateProjectionMatrix();
    cam.updateMatrixWorld();
    /* ce qui est sous le cadre n'est pas dessiné */
    const sous = C.y - d * f - 0.09;
    for (const m of this.av.pieces) {
      const g = m.geometry;
      if (!g.boundingBox) g.computeBoundingBox();
      m.visible = m === this.av.tete || g.boundingBox.max.y > sous;
    }
  }
  /* le cadre qu'on veut */
  _vise() {
    const { but, av, plateau } = this,
      v = VUES[this.vue] || VUES.face;
    if (this.vue === 'corps') {
      /* aux deux premiers niveaux le ballon ne monte pas plus haut que la poitrine : on le voit de plus près */
      const bas = this.niveau < 3;
      Object.assign(but, { y: bas ? 0.98 : 1.2, h: bas ? 2.16 : 2.62, l: 1.7, el: 9, x: 0, z: 0.1, f: 20 });
      return;
    }
    plateau.updateMatrixWorld(true);
    const p = av.gt.localToWorld(this.a.set(0, 0, 0)).applyMatrix4(plateau.matrixWorld.clone().invert());
    if (v.h) {
      Object.assign(but, { y: p.y + v.y, h: v.h, l: 0.235, el: 0, x: p.x, z: p.z, f: FOV });
      return;
    }
    let haut = 0.198;
    const bas = -0.235;
    for (const m of av.port.coupe || []) {
      if (!m.geometry.boundingBox) m.geometry.computeBoundingBox();
      haut = Math.max(haut, m.geometry.boundingBox.max.y);
    }
    haut += 0.03;
    Object.assign(but, { y: p.y + (haut + bas) / 2, h: haut - bas, l: 0.36, el: 0, x: p.x, z: p.z + 0.004, f: FOV });
  }

  /* ---------- la vie du personnage */
  _pose(dt) {
    if (this.vue === 'corps') {
      if (this.JU) this._jongle(dt);
      return;
    }
    /* de près, il respire à peine et la tête reste droite : seuls les yeux vivent */
    const { S, av, plateau, vie, a, b } = this,
      e = vie.avance(dt),
      t = this.calme() ? 0 : this.t;
    poseVie(S, { genre: 'ballon', c: -1, t, r: 0, regard: [0, 0] });
    S.m.cou.copy(eu(0.006 * Math.sin(t * 1.45), 0, 0));
    S.m.tete.copy(eu(0.004 * Math.sin(t * 1.45 + 0.5), 0.01 * Math.sin(t * 0.33), 0.006 * Math.sin(t * 0.27)));
    S.pose();
    plateau.updateMatrixWorld(true);
    av.gt.getWorldPosition(a);
    b.copy(this.cam.position).sub(a).normalize();
    const g = (((this.az + 540) % 360) - 180) * rad,
      v = av.vise(a.add(b)),
      w = 1 - T.MathUtils.smoothstep(Math.abs(g), 0.85, 1.45);
    av.humeur({
      ...e,
      gx: pince(v[0] * w + e.gx, -0.0088, 0.0088),
      gy: pince(v[1] * w + e.gy, -0.0064, 0.006),
    });
  }
  _jongle(dt) {
    const { JU, bal, av, a, oeil, plateau } = this,
      e = this.vie.avance(dt),
      B = JU.bal;
    if (dt) {
      JU.avance(dt);
      this.TI.avance(dt);
    }
    bal.visible = B.vu;
    bal.position.copy(B.p);
    bal.quaternion.copy(B.q);
    this._ombres();
    /* il suit le ballon des yeux ; quand il ne l'a plus, il regarde son ami */
    plateau.updateMatrixWorld(true);
    a.set(4 * Math.sin(JU.az), 1.5, 4 * Math.cos(JU.az));
    oeil.lerp(B.vu ? B.p : a, dt ? 1 - Math.exp(-dt * (B.vu ? 26 : 9)) : 1);
    const v = av.vise(plateau.localToWorld(a.copy(oeil)));
    av.humeur({
      ...e,
      gx: pince(v[0] + e.gx * 0.4, -0.0088, 0.0088),
      gy: pince(v[1] + e.gy * 0.4, -0.0064, 0.006),
    });
  }
  _ombres() {
    const { S, sol, JU } = this;
    for (const [z, c] of ['G', 'D'].entries()) {
      const p = S.ou('pied' + c),
        q = S.ou('orteil' + c),
        h = Math.max(0, p.y - 0.112);
      sol.tache(
        z,
        (p.x + q.x) / 2,
        (p.z + q.z) / 2,
        0.17 + 0.15 * h,
        0.66 * Math.exp(-3.5 * h),
        0.8,
        Math.atan2(q.x - p.x, q.z - p.z),
      );
    }
    const b = JU.bal.p;
    sol.tache(2, b.x, b.z, 0.13 + 0.1 * b.y, JU.bal.vu ? 0.7 * Math.exp(-1.3 * b.y) : 0);
    sol.tache(3, S.bassin.x, S.bassin.z, 0.6, 0.46, 0.85);
  }
  _repart() {
    const { JU } = this;
    if (!JU) return;
    this.sol.visible = true;
    this.TI.vide();
    JU.recommence({ niveau: this.niveau, veut: {}, montre: true, attente: 0.1 });
    this.oeil.set(0, 1.5, 4);
    if (this.calme()) {
      /* sans animation : on montre un geste, arrêté */
      const x = JU.L[Math.floor(JU.L.length / 2)];
      while (JU.t < x.t) JU.avance(1 / 60);
    }
    this.sale = true;
    this.demande();
  }
}
