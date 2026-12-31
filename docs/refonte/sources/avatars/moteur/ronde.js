/* La brésilienne. Chaque joueur a son jongleur (jeu.js) ; la ronde décide qui reçoit, quand, de quel geste et tourné vers où. Le ballon ne touche jamais le sol.
   Le terrain : x en travers de l'écran, y vers le bas ; un mètre vers le fond n'y fait qu'un demi-mètre. Un joueur compte dans ses mètres à lui : ech unités de terrain chacun.
   Un angle vaut 0 pour qui nous regarde, et monte vers la droite de l'écran. */
import * as T from 'three';
import { Banque, Jeu, AMI, DEPUIS, LIEU } from './jeu.js';

const TAU = 2 * Math.PI,
  PLAT = 0.5,
  G = 9.81,
  HAUT = new T.Vector3(0, 1, 0),
  v3 = (x = 0, y = 0, z = 0) => new T.Vector3(x, y, z),
  borne = (x, a, b) => Math.max(a, Math.min(b, x)),
  ang = (a) => ((((a + Math.PI) % TAU) + TAU) % TAU) - Math.PI,
  hasard = (a, b) => a + (b - a) * Math.random(),
  /* un renvoi de la cuisse ou de l'épaule ne va pas loin ; en mètres */ PORTEE = {
    epaule: 4.5,
    cuisse: 5.5,
    front: 6,
    pose: 6.5,
    croise: 7,
    tete: 8,
    teteSautee: 9,
    talon: 9,
    talonSaute: 9,
    pigeon: 9,
  },
  /* on ne reçoit pas de partout un ballon qui vient de loin */ DE_PRES = { epaule: 9, nuque: 9, pose: 9, sol: 10 },
  /* il se prépare un peu avant que le ballon parte vers lui */ AVANCE = 1.95;

/* ---------- un joueur de la ronde. S : son squelette ; o : là où il s'est planté */
class Membre {
  constructor(S, B, t, { x, y, cap, ech }) {
    this.JU = new Jeu(S, B.D, { banque: B, repere: [0, 0, cap] });
    this.JU.installe(t, [0, 0, cap]);
    this.ech = ech;
    this.o = [x, y];
    /* sa place, là où il devrait être */ this.place = [x, y];
    this.regard = [0, 0];
    this.la = t;
    this.eu = t - 9 * Math.random();
  }
  /* là où sont ses pieds, sur le terrain */
  racine(R = this.JU.rep) {
    return [this.o[0] + this.ech * R[0], this.o[1] + this.ech * PLAT * R[1]];
  }
  /* un point près de lui → le terrain : x, y, h la hauteur, p ce qu'il y a de profondeur entre lui et le point */
  monde(P, R, o = {}) {
    const e = this.ech,
      c = Math.cos(R[2]),
      s = Math.sin(R[2]);
    o.p = e * (P.z * c - P.x * s);
    o.x = this.o[0] + e * (R[0] + P.x * c + P.z * s);
    o.y = this.o[1] + PLAT * (e * R[1] + o.p);
    o.h = e * P.y;
    return o;
  }
  /* un point du terrain, vu de lui quand il se tient en R */
  vers(W, R, o = v3()) {
    const e = this.ech,
      X = (W.x - this.o[0]) / e - R[0],
      Z = (W.y - this.o[1]) / e / PLAT - R[1],
      c = Math.cos(R[2]),
      s = Math.sin(R[2]);
    return o.set(X * c - Z * s, W.h / e, X * s + Z * c);
  }
  direction(x, y) {
    const [a, b] = this.racine();
    return Math.atan2(x - a, (y - b) / PLAT);
  }
  loin(x, y) {
    const [a, b] = this.racine();
    return Math.hypot(x - a, (y - b) / PLAT) / this.ech;
  }
  /* sa place, dans ses mètres. Pour si peu, il ne bouge pas */
  ici() {
    const e = this.ech,
      M = this.JU.milieu(),
      X = (this.place[0] - this.o[0]) / e,
      Z = (this.place[1] - this.o[1]) / e / PLAT;
    return Math.hypot(X - M[0], Z - M[1]) < 0.25 ? [M[0], M[1]] : [X, Z];
  }
  ecart() {
    return Math.hypot(this.place[0] - this.racine()[0], (this.place[1] - this.racine()[1]) / PLAT) / this.ech;
  }
}

export class Ronde {
  constructor() {
    this.t = 0;
    this.M = new Set();
    /* les possessions : celle qui a le ballon (ou vient de le rendre), puis la suivante */ this.P = [];
    this.vieux = [];
    this.B = null;
    this.b = { x: 0, y: 0, h: 0, p: 0, q: new T.Quaternion(), vu: false, ech: 1 };
    this.w = v3(-3, 1, 0);
    this.k = [new T.Quaternion(), new T.Quaternion(), v3()];
    this.reprise = 0;
    /* la demi-largeur de ce qu'on voit */ this.demi = 14;
  }
  /* L : les gestes chargés, par niveau */
  gestes(L) {
    this.B ||= new Banque(L[0]);
    for (const D of L) this.B.plus(D);
  }
  /* il est arrivé à sa place : il entre dans le jeu */
  entre(S, o) {
    const m = new Membre(S, this.B, this.t, o);
    this.M.add(m);
    return m;
  }
  /* il a le ballon, ou va le recevoir : on ne le retire pas maintenant */
  occupe(m) {
    return this.P.some((p) => p.m === m && !(p.pret && this.t > p.fin + 0.3));
  }
  /* il s'en va, ou change de place. Faux s'il doit d'abord finir */
  sort(m, tout) {
    if (!tout && this.occupe(m)) return false;
    this.M.delete(m);
    const p = this.P[this.P.length - 1];
    if (p?.suiv && (p.suiv.m === m || p.suiv.apres === m)) this.replanifie(p);
    return true;
  }
  /* tout s'arrête : une autre scène, ou tout le monde change de place */
  arrete() {
    for (const { m, fin } of this.P)
      if (m && this.t < fin && this.M.has(m)) {
        this.coupe(m);
        m.JU.oublie();
      }
    this.P = [];
    this.cours = null;
    this.b.vu = false;
    this.reprise = this.t + 0.8;
  }
  /* il s'arrête au milieu d'un geste : voir troupe.js */
  coupe() {}

  /* ---------- qui, et comment */
  prets(sauf) {
    return [...this.M].filter((m) => m !== sauf && !m.part && this.t - m.la > 0.45);
  }
  /* à qui m passe un ballon qui lui vient de W : pas au même, pas toujours au voisin, pas dans son dos */
  choisis(m, W, passeur) {
    const L = this.prets(m);
    if (!L.length) return m;
    const n = L.length + 1,
      dW = W ? m.direction(W.x, W.y) : null;
    let mieux = null,
      min = 1e9;
    for (const c of L) {
      const [x, y] = c.racine(),
        d = m.loin(x, y),
        a = dW === null ? 0 : Math.abs(ang(m.direction(x, y) - dW));
      let k = 1.1 * Math.random();
      if (n > 2 && c === passeur) k += n > 3 ? 2.2 : 0.9;
      if (n > 5) k += 0.9 * this.vieux.slice(0, Math.min(6, n >> 1)).includes(c);
      if (a > 1.6) k += 1.3 * (a - 1.6);
      if (n > 6 && d < 3.4) k += 0.7;
      /* une courte, puis une longue */ if (n > 4) k -= 0.05 * Math.abs(d - this.portee);
      if (c.toi && Math.abs(c.direction(...m.racine())) > 1.7) k += 0.5;
      k -= 0.02 * Math.min(40, this.t - c.eu);
      if (k < min) {
        min = k;
        mieux = c;
      }
    }
    return mieux;
  }
  /* tourné entre celui qui lui passe le ballon et celui à qui il va le rendre, et jamais tout à fait de dos : son corps cacherait le ballon */
  oriente(m, dP, dS) {
    const c0 = m.JU.milieu()[2],
      f = (x) => {
        const a = Math.abs(ang(x)) / (Math.PI / 4);
        return a < 1 ? 0.13 * a * a : 0.13 + 1.9 * (a - 1) ** 2;
      };
    let mieux = c0,
      min = 1e9;
    for (let i = 0; i < 48; i++) {
      const c = ang((i * TAU) / 48),
        dos = Math.PI - Math.abs(c);
      let k = f(dP - c) + 1.1 * f(dS - c) + 0.75 * Math.exp(-dos * dos * 2.4) + 0.05 * (1 - Math.cos(c));
      k += 0.035 * ang(c - c0) ** 2;
      if (m.toi) k += 3 * Math.max(0, Math.abs(c) - 1.04) ** 2;
      if (k < min) {
        min = k;
        mieux = c;
      }
    }
    return mieux;
  }
  /* la première touche de celui qui va recevoir */
  premiere(m, d) {
    const J = m.JU;
    return J.pris(
      J.permis('r').filter((k) => !(d > (DE_PRES[k] || 99))),
      'r',
    );
  }
  /* où il se tiendra pour recevoir de W et rendre à c */
  repere(m, W, c) {
    const dP = W ? m.direction(W.x, W.y) : 0;
    const a = m.JU.milieu()[2],
      cap = this.oriente(m, dP, c && c !== m ? m.direction(...c.racine()) : dP);
    /* par le plus court */
    return [...m.ici(), a + ang(cap - a)];
  }
  /* l'ami, vu de lui : sa vraie place, et une place plus proche dans la même direction, celle pour laquelle les gestes ont été calculés */
  ami(m, W, R, t) {
    const P = m.vers(W, R),
      l = Math.hypot(P.x, P.z),
      k = l < 0.6 ? 1 : borne(l, 4, 6) / l;
    return {
      ami: 1,
      t,
      P,
      pres: k === 1 ? null : v3(P.x * k, P.y, P.z * k),
      az: l < 0.6 ? 0 : Math.atan2(P.x, P.z),
    };
  }
  /* celui à qui le ballon était promis n'est plus là : un autre le prend */
  replanifie(p) {
    const s = p.suiv;
    if (!this.M.has(s.m) || s.m.part) {
      const m = p.m && this.M.has(p.m) ? this.choisis(p.m, null) : this.prets()[0];
      if (!m) return this.arrete();
      Object.assign(s, { m, k: 'pied', c: null, apres: null, t: Math.max(s.t, this.t + 1.3) });
    } else s.apres = null;
  }

  /* ---------- une possession : p.t la première touche, p.fin quand le ballon repart, p.suiv à qui */
  commence() {
    const L = this.prets();
    if (!L.length || this.t < this.reprise) return;
    /* le premier ballon vient de l'extérieur de l'image, vers quelqu'un qu'on voit de face */
    const face = L.filter((m) => Math.cos(m.JU.rep[2]) > -0.3),
      m = (face.length ? face : L)[Math.floor(Math.random() * (face.length || L.length))],
      [x, y] = m.racine(),
      s = x > 0.5 ? 1 : x < -0.5 ? -1 : Math.random() < 0.5 ? 1 : -1,
      T_ = 1.25,
      t = this.t + AVANCE;
    this.portee = 5;
    this.P = [
      {
        W: { x: s * (this.demi + 1.2 * m.ech), y: y + 0.8 * m.ech, h: 0.5 * m.ech, p: 0 },
        ech: m.ech,
        fin: t - T_,
        t: -1,
        pret: 1,
        suiv: { m, k: 'pied', t, apres: null },
      },
    ];
    this.w.set(hasard(-4, -2), hasard(-1, 1), -2 * s);
  }
  genere(A) {
    const s = A.suiv,
      m = s.m,
      J = m.JU,
      W = A.W,
      seul = A.m === m,
      c = s.apres && this.M.has(s.apres) && !s.apres.part && s.apres !== m ? s.apres : this.choisis(m, W, A.m),
      R = this.repere(m, seul ? null : W, c),
      p = { m, t: s.t, fin: 1e9, pret: 0, ech: m.ech, R },
      ici = m.monde(v3(0, 0.4, 0.4), R),
      Xc = c.racine(),
      d = c === m ? 0 : Math.hypot(Xc[0] - ici.x, Xc[1] - ici.y) / m.ech;
    J.but = R;
    J.vu = Math.abs(Math.sin(R[2])) > 0.3 ? (Math.sin(R[2]) > 0 ? 'D' : 'G') : null;
    J.recoit({
      t: s.t,
      k: s.k,
      c: s.c,
      de: this.ami(m, W, R, A.fin),
      passe: c === m ? (k) => k === 'pied' : (k) => !(d > (PORTEE[k] || 99)),
      vers: (g, cote, t) => {
        p.fin = t;
        const D = c === m ? 0 : m.loin(...Xc),
          e = c === m ? null : this.choisis(c, ici, m),
          k = c === m ? 'pied' : this.premiere(c, D),
          /* seul, il se le remet haut, sur l'autre pied */ cc = c === m ? (cote === 'G' ? 'D' : 'G') : null,
          vol =
            c === m
              ? hasard(0.98, 1.12)
              : Math.max(AMI[g] || 1, DEPUIS[k] || 1) * (1 + 0.3 * borne((D - 4) / 9, 0, 1)) * hasard(0.98, 1.04),
          Rc = c === m ? R : this.repere(c, ici, e),
          [x, y, z] = LIEU[k] || LIEU.pied;
        p.suiv = { m: c, k, c: cc, t: t + vol, apres: e };
        p.vise = c.monde(v3(cc === 'G' ? -x : x, y, z), Rc);
        return { ...this.ami(m, p.vise, R, t + vol), arrive: 1 };
      },
    });
    this.P.push(p);
    this.cours = p;
  }
  /* ses gestes sont calculés : on sait exactement où il touche le ballon, et d'où il le rend */
  prete(p) {
    const J = p.m.JU,
      X = J.passe,
      a = J.E.find((e) => e.x === X[0]),
      z = J.E.filter((e) => e.x === X[X.length - 1]).pop();
    p.A = [a.P, [...J.repere(a.t)]];
    p.Z = [z.P1 || z.P, [...J.repere(p.fin)]];
    J.repere(this.t);
    J.passe = null;
    p.pret = 1;
    p.W = p.m.monde(...p.Z);
    p.X = X;
    p.m.eu = this.t;
    if (p.suiv.m !== p.m) this.portee = p.m.loin(...p.suiv.m.racine());
    if (this.vieux[0] !== p.m) this.vieux.unshift(p.m);
    this.vieux.length = Math.min(8, this.vieux.length);
    this.cours = null;
  }

  /* ---------- une image. temps : ce qu'on peut calculer d'avance pendant cette image, en millisecondes */
  avance(dt, temps = 2) {
    const t = (this.t += dt);
    if (!this.P.length) this.commence();
    /* ses gestes se calculent par petits morceaux ; s'il le faut, on finit d'un coup */
    const p = this.cours;
    if (p) {
      const J = p.m.JU,
        t0 = performance.now(),
        presse = t > p.t - 1.25;
      while (J.reste && (presse || performance.now() - t0 < temps)) J.decide();
      if (!J.reste) this.prete(p);
    } else {
      const A = this.P[this.P.length - 1];
      if (A && A.pret && this.P.length < 3 && t > A.suiv.t - AVANCE) {
        if (!this.M.has(A.suiv.m) || A.suiv.m.part) this.replanifie(A);
        if (this.P.length) this.genere(A);
      }
    }
    while (this.P[1] && t >= this.P[1].t) {
      if (!this.P[1].pret) this.finit(this.P[1]);
      this.P.shift();
    }
    const qui = this.porteur();
    for (const m of this.M) this.vit(m, dt, qui);
    if (this.cours && !this.cours.m.JU.reste) this.prete(this.cours);
    this.ballon(t, dt);
  }
  finit(p) {
    const J = p.m.JU;
    while (J.reste) J.decide();
    if (this.cours === p) this.prete(p);
  }
  /* celui que tout le monde regarde : il a le ballon, ou va l'avoir */
  porteur() {
    const [a, b] = this.P;
    return a ? (a.m && this.t < a.fin ? a.m : b?.m || a.suiv?.m || null) : null;
  }
  vit(m, dt, qui) {
    const J = m.JU,
      t = this.t,
      b = this.b;
    if (t >= (m.pense || 0)) {
      m.pense = t + 0.12 + 0.1 * Math.random();
      /* sans le ballon, il s'ouvre vers celui qui l'a ou va l'avoir */
      const [x, y] = qui && qui !== m ? qui.racine() : [0, 0];
      m.cap = m.direction(0.6 * x, 0.6 * y);
      if (m.toi) m.cap = borne(m.cap, -1.04, 1.04);
    }
    const M = J.milieu();
    J.oisif([...m.ici(), M[2] + ang(m.cap - M[2])]);
    /* la tête suit le ballon */
    let g = 0,
      h = 0.04;
    if (b.vu) {
      const P = m.vers(b, J.rep, this.k[2]),
        a = Math.atan2(P.x, P.z);
      g = Math.abs(a) > 2.3 ? 0 : borne(a, -1.05, 1.05);
      h = borne(Math.atan2(1.55 - P.y, Math.max(0.5, Math.hypot(P.x, P.z))), -0.4, 0.45);
    }
    const k = 1 - Math.exp(-7 * dt);
    m.regard[0] += (g - m.regard[0]) * k;
    m.regard[1] += (h - m.regard[1]) * k;
    J.vit(t, dt, m.regard);
  }

  /* ---------- le ballon */
  ballon(t, dt) {
    const [a, n] = this.P,
      b = this.b,
      [q, r, ax] = this.k;
    b.vu = false;
    if (!a) return;
    if (a.m && t < a.fin) {
      /* chez lui : c'est son jongleur qui dit où il est */
      const J = a.m.JU,
        o = J.ballon(t, J.bal),
        e = J.E[o.i];
      a.m.monde(o.p, J.rep, b);
      b.ech = a.m.ech;
      b.vu = true;
      q.setFromAxisAngle(HAUT, J.rep[2]);
      if (e !== this.e) {
        this.e = e;
        this.w.copy(J.effet(e)).applyQuaternion(q);
      }
      if (o.tenu) {
        /* posé sur lui : il tourne avec ce qui le porte */
        r.copy(q).multiply(J.S.m[J.porteur(e)]);
        if (this.lie !== e) {
          this.lie = e;
          this.li = r.clone().invert().multiply(b.q);
        }
        b.q.copy(r).multiply(this.li);
        return;
      }
    } else {
      if (n && !n.pret && t > a.fin) this.finit(n);
      if (t < a.fin || !n) return;
      const A = a.m ? a.m.monde(...a.Z, (this.wa ||= {})) : a.W,
        B = n.pret ? n.m.monde(...n.A, (this.wb ||= {})) : a.vise || a.W,
        d = n.t - a.fin,
        u = borne((t - a.fin) / d, 0, 1),
        l = (x, y) => x + (y - x) * u;
      b.ech = l(a.ech, n.ech);
      b.x = l(A.x, B.x);
      b.y = l(A.y, B.y);
      b.p = l(A.p, B.p);
      b.h = l(A.h, B.h) + 0.5 * G * b.ech * d * d * u * (1 - u);
      b.vu = true;
      if (a.m && this.e !== a) {
        /* le dernier contact lui a donné son effet */ this.e = a;
        const J = a.m.JU,
          e = J.E.find((e) => e.x === a.X[a.X.length - 1]);
        if (e) this.w.copy(J.effet(e)).applyQuaternion(q.setFromAxisAngle(HAUT, J.rep[2]));
      }
    }
    this.lie = null;
    const w = this.w.length();
    if (w > 1e-4) b.q.premultiply(q.setFromAxisAngle(ax.copy(this.w).divideScalar(w), w * dt)).normalize();
  }
}
