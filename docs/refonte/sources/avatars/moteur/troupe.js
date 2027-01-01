/* Ceux qu'on voit sur la pelouse de l'accueil : les joueurs de la ronde, ceux qui attendent au bord, le coach, le jardinier.
   terrain.js dit où chacun doit aller ; ici on l'habille, on le fait marcher, attendre, jouer (ronde.js), et on le pose à l'écran.
   Une personne q de terrain.js : x, y, vx, vy (en mètres du terrain), role ('rond', 'file', 'coach', 'traceur', 'pilote'), avatar, ten (le maillot du match), num, gb (gardien), cha (en chasuble), niv, toi, s.x (il rapetisse un instant quand on le touche), p (sa place).
   vers : le cap qu'il veut prendre ; rien s'il est arrivé.
   On lui rend : pret (son corps est chargé), plante (il joue : ses pieds décident où il est), cap (où il regarde), ech (ses mètres, en mètres du terrain), gr (sa taille). */
import * as T from 'three';
import { Squelette, poseVie } from './poses.js';
import { foulee, pousse, assis, cadence } from './foulee.js';
import { tenue, survet, numero, chasuble } from './choix.js';
import { Ronde } from './ronde.js';

const TAU = 2 * Math.PI,
  PLAT = 0.5,
  borne = (x, a, b) => Math.max(a, Math.min(b, x)),
  ang = (a) => ((((a + Math.PI) % TAU) + TAU) % TAU) - Math.PI,
  hasard = (a, b) => a + (b - a) * Math.random(),
  lisse = (x) => x * x * (3 - 2 * x),
  /* un joueur de taille moyenne : ses mètres, pour une unité de taille de terrain.js */ E = 0.94,
  /* le jardinier, à la mesure de ses machines */ JARDIN = 0.86,
  /* le corps, membre par membre, pour son ombre : deux articulations, leurs épaisseurs, 1 pour un pied ; de combien on dépasse la seconde */ TRACES = [
    ...['G', 'D'].flatMap((c) => [
      ['pied' + c, 'orteil' + c, 0.04, 0.036, 1, 0.03],
      ['tibia' + c, 'pied' + c, 0.056, 0.042, 0, 0],
      ['cuisse' + c, 'tibia' + c, 0.088, 0.06, 0, 0],
      ['bras' + c, 'avbras' + c, 0.056, 0.042, 0, 0],
      ['avbras' + c, 'main' + c, 0.042, 0.036, 0, 0.08],
      ['bras' + c, 'cuisse' + c, 0.07, 0.105, 0, 0],
    ]),
    ['buste', 'bassin', 0.13, 0.13, 0, 0],
    ['buste', 'tete', 0.13, 0.078, 0, 0.05],
    ['tete', 'tete', 0.15, 0.15, 0, 0.11],
  ],
  JARDINIER = {
    m1: '#f1e9d4',
    m2: '#f1e9d4',
    col: '#f1e9d4',
    s1: '#33445a',
    s2: '#33445a',
    c1: '#33445a',
    c2: '#33445a',
    b1: '#3b2f28',
    motif: 0,
  };

class Acteur {
  constructor(q, t) {
    Object.assign(this, {
      q,
      f: null,
      S: null,
      m: null,
      ph: Math.random(),
      v: 0,
      cap: 0,
      vc: 0,
      fondu: 1,
      genre: '',
      n: 0,
    });
    this.r = hasard(0, 20);
    this.t0 = t;
    this.regard = [0, 0];
    this.attT = 0;
    this.bras = '';
    this.clinT = t + hasard(0.5, 5);
    this.essai = 0;
    if (q.role === 'coach') this.bras = 'poches';
  }
}

export class Troupe {
  /* G : le groupe où poser les joueurs ; joueur(avatar, options), gestes(niveau) : equipe.js ; fige : l'appareil demande moins d'animations ; change : quelqu'un vient d'arriver */
  constructor(G, { joueur, gestes, fige = false, change = () => {} }) {
    Object.assign(this, { G, joueur, gestes, fige, change });
    this.A = new Map();
    this.ronde();
    this.t = 0;
    this.n = 0;
    this.niveau = 0;
    this.veut = 0;
  }

  /* ---------- venir, s'habiller, partir */
  charge(a) {
    const { q } = a;
    if (a.voulu === q.avatar && a.cle) return;
    const casquette = q.role === 'coach',
      cle = JSON.stringify([q.avatar || null]);
    if (a.cle === cle) return (a.voulu = q.avatar);
    if (performance.now() < a.essai) return;
    a.voulu = q.avatar;
    a.cle = cle;
    const moi = (a.attend = this.joueur(q.avatar, { casquette }).then(
      (f) => {
        if (a.attend !== moi || a.fini) return f.fini();
        this.prend(a, f);
        this.change();
      },
      (e) => {
        /* le réseau a lâché : on retente dans un instant */
        if (a.attend !== moi) return;
        a.cle = null;
        a.essai = performance.now() + 3000;
        console.warn('joueur', e?.message || e);
      },
    ));
  }
  prend(a, f) {
    const S = new Squelette(f);
    if (a.S) S.copie(a.S);
    a.f?.fini();
    Object.assign(a, { f, S, S0: new Squelette(f), habit: null });
    f.g.visible = false;
    this.G.add(f.g);
    if (a.m) a.m.JU.change(S);
    a.q.pret = 1;
    a.q.gr = f.taille;
    a.q.ech = this.ech * f.taille;
  }
  retire(a) {
    a.fini = 1;
    if (a.m) this.R.sort(a.m, 1);
    a.f?.fini();
    this.A.delete(a.q);
  }
  ronde() {
    this.R = new Ronde();
    /* arrêté au milieu d'un geste, sa posture s'efface en douceur */
    this.R.coupe = ({ a }) => {
      a.S0.copie(a.S);
      a.fondu = 0;
      a.duree = 0.45;
    };
  }
  /* une nouvelle pelouse */
  vide() {
    for (const a of [...this.A.values()]) this.retire(a);
    this.ronde();
    if (this.L) this.R.gestes(this.L);
  }
  /* le jeu s'arrête : une autre scène */
  arrete() {
    this.R.arrete();
  }
  habille(a) {
    const { q, f } = a,
      k = q.ten,
      cle = [k, q.num, q.cha, q.gb, q.sh, q.role === 'coach'].join();
    if (a.habit === cle) return;
    a.habit = cle;
    if (q.role === 'traceur' || q.role === 'pilote') return f.habille(JARDINIER, {});
    if (q.role === 'coach') {
      const t = survet(k);
      return f.habille(t, { num: 'coach', numC: '#ffffff', survet: [1, 1], casquette: t.col });
    }
    const z = q.cha ? chasuble(k) : null;
    f.habille(tenue(k, { gardien: q.gb, pieds: q.sh }), { num: q.num, numC: z ? '#14211a' : numero(k), chasuble: z });
  }
  /* les gestes des deux premiers niveaux d'abord : le jeu commence sans attendre les autres */
  apprend(n) {
    if (n <= this.veut || this.fige) return;
    this.veut = n;
    this.gestes(n).then(
      (L) => {
        if (L.length <= this.niveau) return;
        this.niveau = L.length;
        this.R.gestes((this.L = L));
      },
      () => setTimeout(() => (this.veut = this.niveau), 3000),
    );
  }

  /* ---------- une image. c : le terrain ; L : ceux qui y sont */
  avance(c, L, dt) {
    const t = (this.t += dt),
      n = ++this.n;
    this.ech = c.Tj * E;
    let niv = 0;
    for (const q of L) {
      let a = this.A.get(q);
      if (!a) {
        this.A.set(q, (a = new Acteur(q, t)));
        a.cap = q.cap ?? (q.x < 0 ? 1.5 : -1.5);
        a.neuf = 1;
      }
      a.n = n;
      this.charge(a);
      a.ech = (q.role === 'traceur' ? c.Tj * JARDIN : this.ech) * (a.f?.taille || 1);
      if (a.f) q.ech = a.ech;
      if (q.role === 'rond') niv = Math.max(niv, (q.niv || 0) + 1);
    }
    for (const a of [...this.A.values()]) if (a.n !== n) this.retire(a);
    if (niv) this.apprend(this.niveau < 2 ? 2 : niv);
    if (this.fige) return;
    this.joue(c, dt);
    for (const a of this.A.values()) if (a.f && !a.m) this.vit(a, c, dt);
  }
  /* la ronde : qui y entre, qui en sort, et ses gestes */
  joue(c, dt) {
    const { R } = this;
    let gene = 0;
    for (const a of this.A.values()) {
      const { q } = a,
        la = q.role === 'rond' && q.p && !q.sort;
      if (a.m) {
        const m = a.m;
        m.ech = a.ech;
        m.toi = q.toi;
        m.JU.niv = (q.niv || 0) + 1;
        if (la) m.place = c.xy(q.p);
        const part = !la || m.ecart() > 0.8;
        if (part) {
          m.part = 1;
          if (R.sort(m)) {
            /* il quitte sa place : il marche, à partir de là où il est */
            [q.x, q.y] = m.racine();
            q.vx = q.vy = 0;
            a.cap = ang(m.JU.rep[2]);
            a.m = null;
            q.plante = 0;
          } else if (la) gene = 1;
        } else m.part = 0;
      } else if (la && a.f && R.B) {
        const [x, y] = c.xy(q.p),
          d = Math.hypot(x - q.x, (y - q.y) / PLAT) / a.ech;
        if (d < 0.16 && a.v < 1.3) {
          a.m = R.entre(a.S, { x: q.x, y: q.y, cap: a.cap, ech: a.ech });
          a.m.a = a;
          a.neuf = 0;
          q.plante = 1;
          this.passe(a, 'jeu', 0.4);
        }
      }
    }
    /* celui qui a le ballon doit changer de place : on arrête, chacun rejoint la sienne, et ça repart */
    if (gene) R.arrete();
    R.demi = c.demi();
    R.avance(dt, 2);
    for (const a of this.A.values())
      if (a.m) {
        [a.q.x, a.q.y] = a.m.racine();
        a.q.cap = a.cap = a.m.JU.rep[2];
        this.fond(a, dt);
      }
  }
  /* il change d'allure : la posture d'avant s'efface dans la nouvelle, en d secondes */
  passe(a, genre, d) {
    if (a.genre && a.genre !== genre) {
      a.S0.copie(a.S);
      a.fondu = 0;
      a.duree = d;
    }
    a.genre = genre;
  }
  fond(a, dt) {
    if (a.fondu >= 1) return;
    a.fondu = Math.min(1, a.fondu + dt / a.duree);
    a.S.depuis(a.S0, lisse(a.fondu));
  }
  /* ceux qui ne jouent pas : ils marchent, courent, attendent */
  vit(a, c, dt) {
    const { q, S } = a,
      e = a.ech,
      t = this.t + a.r,
      vx = (q.vx || 0) / e,
      vz = (q.vy || 0) / e / PLAT,
      v = Math.hypot(vx, vz);
    a.el = (a.el || 0) + ((v - a.v) / Math.max(dt, 1e-3) - (a.el || 0)) * Math.min(1, dt * 8);
    a.v = v;
    if (q.role === 'pilote') {
      assis(S, {
        regard: [0.42 * Math.sin(t * 0.8) * lisse(borne(Math.sin(t * 0.37) + 0.2, 0, 0.8) / 0.8), 0],
        tr: q.tr || 0,
      });
      return;
    }
    if (q.role === 'traceur') {
      a.cap = Math.PI / 2 - q.d;
      a.ph += cadence(v) * dt;
      pousse(S, { v, ph: a.ph }, {});
      return;
    }
    /* en marchant il regarde devant lui ; arrivé, il se tourne vers le jeu, sans montrer son dos */
    const va = q.vers != null,
      face = Math.atan2(-q.x, -q.y / PLAT),
      cible = va ? q.vers : q.role === 'coach' ? ang(face) * 0.92 : q.role === 'file' ? ang(face) * 0.8 : face;
    if (a.neuf) {
      /* il attend hors de l'image, puis il y entre en courant */
      a.cap = cible;
      a.vc = a.el = 0;
      a.fondu = 1;
      if (va) a.genre = '';
      a.neuf = !va;
    }
    const d = ang(cible - a.cap),
      av = a.cap;
    if (va || Math.abs(d) > 0.35) a.tourne = 1;
    else if (Math.abs(d) < 0.05) a.tourne = 0;
    const max = !va ? 3.2 : v > 1 ? 7 : 5;
    a.vc += (borne(d * (va ? 9 : 5), -max, max) * (a.tourne ? 1 : 0) - a.vc) * Math.min(1, dt * 12);
    a.cap = q.cap = ang(a.cap + a.vc * dt);
    const w = ang(a.cap - av) / Math.max(dt, 1e-3);
    /* il se penche dans le virage, sans à-coup */
    a.vire = a.neuf ? 0 : (a.vire || 0) + (w - (a.vire || 0)) * Math.min(1, dt * 7);
    /* le ballon des yeux, s'il y en a un */
    const b = c.b,
      k = 1 - Math.exp(-6 * dt);
    let g = 0;
    if (c.mode === 'cercle' && b.vu > 0.1 && !va) {
      const x = ang(Math.atan2(b.x - q.x, (b.y - q.y) / PLAT) - a.cap);
      g = Math.abs(x) > 2.3 ? 0 : borne(x, -1, 1);
    }
    a.regard[0] += (g - a.regard[0]) * k;
    a.regard[1] += ((va ? 0 : 0.06) - a.regard[1]) * k;
    const tourne = lisse(borne(Math.abs(w) / 1.2, 0, 1));
    a.sur = (a.sur || 0) + (tourne - (a.sur || 0)) * Math.min(1, dt * 9);
    if (v > 0.12 || a.sur > 0.08 || a.trot > t) {
      this.passe(a, 'pas', 0.28);
      const sur = a.trot > t ? 1 : a.sur,
        ralenti = v < 0.12 ? (a.trot > t ? 2.4 : 1.7) : 1;
      a.ph += cadence(v) * ralenti * dt;
      foulee(S, { v, ph: a.ph, elan: borne(a.el, -6, 6), vire: a.vire, regard: a.regard, sur });
    } else {
      this.passe(a, 'debout', 0.4);
      /* de temps en temps, il change d'attitude */
      if (t > a.attT) {
        const x = Math.random(),
          bras =
            q.role === 'coach'
              ? a.bras === 'poches'
                ? 'croises'
                : 'poches'
              : x < 0.4
                ? 'hanches'
                : x < 0.7
                  ? 'croises'
                  : '';
        if (a.attT) {
          a.attT = t + (q.role === 'coach' ? hasard(7, 12) : hasard(3, 8));
          /* ou il trottine sur place, pour rester chaud */
          if (q.role === 'file' && x > 0.82) a.trot = t + hasard(1.4, 2.6);
          else if (bras !== a.bras) {
            a.bras = bras;
            a.genre = 'autre';
            this.passe(a, 'debout', 0.55);
          }
        } else {
          a.attT = t + hasard(2, 7);
          if (q.role !== 'coach') a.bras = bras;
        }
      }
      poseVie(S, { c: a.r > 10 ? 1 : -1, bras: a.bras, t, r: a.r, regard: a.regard });
    }
    this.fond(a, dt);
  }

  /* ---------- à l'écran. ya : le terrain a tourné d'autant ; C = {CO, SI, LEV} : comment il est couché */
  pose(c, ya, { LEV, COUCHE }) {
    const cs = Math.cos(ya),
      sn = Math.sin(ya),
      bord = c.demi() + 1.4 * c.Tj,
      t = this.t;
    for (const a of this.A.values()) {
      const { f, q, S } = a;
      if (!f) continue;
      const pilote = q.role === 'pilote';
      if (this.fige) this.immobile(a, c);
      this.habille(a);
      const e = pilote ? q.taille * JARDIN : a.ech * Math.max(0.04, q.s?.x ?? 1);
      let X = q.x * cs - q.y * sn,
        Z = q.x * sn + q.y * cs;
      const cap = pilote ? Math.PI / 2 - q.d - ya : a.cap - ya;
      if (pilote) {
        /* assis à l'arrière du tracteur */
        X -= Math.sin(cap) * 0.36 * q.taille;
        Z -= Math.cos(cap) * 0.36 * q.taille * PLAT;
      }
      f.g.visible = !(q.w && c.t < q.w) && (pilote || Math.abs(q.x) < bord);
      Object.assign(a, { X, Z, e, capE: cap });
      if (!f.g.visible) continue;
      f.g.position.set(X, LEV, Z);
      f.g.rotation.set(-COUCHE, cap, 0);
      f.g.scale.setScalar(e);
      if (t > a.clinT) a.clinT = t + hasard(2, 5.5);
      f.clin(a.clinT - t < 0.13);
      S.pose();
    }
  }
  /* l'appareil demande moins d'animations : chacun est à sa place, tourné vers le jeu */
  immobile(a, c) {
    const { q, S } = a,
      face = ang(Math.atan2(-q.x, -q.y / PLAT));
    a.cap = q.role === 'traceur' ? Math.PI / 2 - q.d : q.role === 'rond' ? borne(face, -2.3, 2.3) : 0.8 * face;
    if (q.role === 'pilote') assis(S);
    else if (q.role === 'traceur') pousse(S, { v: 0.9, ph: 0.2 }, {});
    else
      poseVie(S, {
        c: a.r > 10 ? 1 : -1,
        bras: q.role === 'rond' ? '' : a.bras || (a.r % 2 > 1 ? 'hanches' : 'croises'),
        t: a.r,
        r: a.r,
        regard: [0, 0.05],
      });
  }
  /* sans 3D, chaque membre est un trait épais : dessine(q, membres, taille). Un membre : ses deux bouts [x, y, h], son épaisseur, sa couleur ; du plus loin au plus proche */
  membres(dessine) {
    for (const a of this.A.values()) {
      const { f, S, q, e } = a;
      if (!f?.g.visible || q.role === 'pilote') continue;
      const J = S.j,
        c = Math.cos(a.capE) * e,
        s = Math.sin(a.capE) * e,
        lieu = (p) => [q.x + p.x * c + p.z * s, q.y + PLAT * (p.z * c - p.x * s), e * p.y],
        loin = (p) => 0.5 * p.y * e + 0.866 * (p.z * c - p.x * s);
      dessine(
        q,
        f
          .traits(J, S.m)
          .map(([a, b, l, h]) => [lieu(a), lieu(b), l, h, loin(a) + loin(b)])
          .sort((a, b) => a[4] - b[4]),
        e,
      );
    }
  }
  /* les ombres : trace(x, z, h, u, v, k, r, pied, taille), dans le repère de pose() */
  ombres(trace) {
    for (const a of this.A.values()) {
      if (!a.f?.g.visible || a.q.role === 'pilote') continue;
      const J = a.S.j,
        { X, Z, e } = a,
        c = Math.cos(a.capE) * e,
        s = Math.sin(a.capE) * e;
      for (const [n, o, r, r1, pied, plus] of TRACES) {
        const p = J[n],
          A = n === o ? J.cou : p;
        let q = J[o];
        if (plus) {
          const l = plus / (Math.hypot(q.x - A.x, q.y - A.y, q.z - A.z) || 1);
          q = { x: q.x + (q.x - A.x) * l, y: q.y + (q.y - A.y) * l, z: q.z + (q.z - A.z) * l };
        }
        const P = n === o ? q : p;
        trace(
          X + P.x * c + P.z * s,
          Z + PLAT * (P.z * c - P.x * s),
          e * (P.y - (pied ? 0.112 : 0)),
          X + q.x * c + q.z * s,
          Z + PLAT * (q.z * c - q.x * s),
          e * (q.y - (pied ? 0.036 : 0)),
          r * e,
          r1 * e,
          pied,
          e,
        );
      }
    }
  }
}
