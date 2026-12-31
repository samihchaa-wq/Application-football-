import * as T from 'three';
const v = (...a) => new T.Vector3(...a),
  Q = () => new T.Quaternion();
/* oriente un os : sa direction et son avant au repos → la direction et l'avant voulus */
const B = new T.Matrix4(),
  X = v(),
  Y = v(),
  Z = v();
function base(d, av, q) {
  Y.copy(d).normalize();
  Z.copy(av).addScaledVector(Y, -av.dot(Y));
  if (Z.lengthSq() < 1e-8) Z.set(0.01, 0.02, 1).addScaledVector(Y, -Y.z);
  Z.normalize();
  X.crossVectors(Y, Z);
  B.makeBasis(X, Y, Z);
  return q.setFromRotationMatrix(B);
}
export class Squelette {
  constructor(av) {
    this.a = av;
    this.m = {};
    const R = av.repos;
    this.r = R;
    for (const n of av.noms) this.m[n] = Q();
    const d = (a, b) => R[b].clone().sub(R[a]);
    this.d = {};
    this.b = {};
    const F = v(0, 0, 1);
    for (const c of ['G', 'D']) {
      this.d['bras' + c] = d('bras' + c, 'avbras' + c);
      this.d['avbras' + c] = d('avbras' + c, 'main' + c);
      this.d['cuisse' + c] = d('cuisse' + c, 'tibia' + c);
      this.d['tibia' + c] = d('tibia' + c, 'pied' + c);
    }
    for (const k in this.d) this.b[k] = base(this.d[k], F, Q()).invert();
    /* le coude plie vers l'avant : au repos, l'avant du bras est +z */
    this.L = {
      bras: this.d.brasG.length(),
      avbras: this.d.avbrasG.length(),
      cuisse: this.d.cuisseG.length(),
      tibia: this.d.tibiaG.length(),
    };
    this.bassin = R.bassin.clone();
    this.t = Q();
  }
  /* orientation d'un os dans le monde du personnage */
  met(n, q) {
    this.m[n].copy(q);
  }
  vise(n, dir, avant) {
    base(dir, avant, this.t);
    this.m[n].copy(this.t).multiply(this.b[n]);
  }
  /* où se trouve une articulation, connaissant ses parents */
  ou(n, o = v()) {
    const ch = [];
    let k = n;
    while (k) {
      ch.push(k);
      k = this.a.pere[k];
    }
    o.copy(this.bassin);
    for (let i = ch.length - 2; i >= 0; i--) {
      const p = this.a.pere[ch[i]];
      o.add(v().copy(this.a.os[ch[i]].position).applyQuaternion(this.m[p]));
    }
    return o;
  }
  /* où sont toutes ses articulations, d'un coup : les parents viennent toujours avant */
  places() {
    const { noms, pere, os } = this.a,
      J = (this.j ||= Object.fromEntries(noms.map((n) => [n, v()])));
    for (const n of noms) {
      const p = pere[n];
      if (p) J[n].copy(os[n].position).applyQuaternion(this.m[p]).add(J[p]);
      else J[n].copy(this.bassin);
    }
    return J;
  }
  /* recopie une autre posture */
  copie(S) {
    for (const n in this.m) this.m[n].copy(S.m[n]);
    this.bassin.copy(S.bassin);
  }
  /* passe d'une posture gardée (S, k = 0) à celle-ci (k = 1) */
  depuis(S, k) {
    for (const n in this.m) this.m[n].copy(this.t.copy(S.m[n]).slerp(this.m[n], k));
    this.bassin.lerpVectors(S.bassin, this.bassin, k);
  }
  /* jambe : la cheville va en C, le genou regarde vers G */
  jambe(c, C, G, pied) {
    const H = this.ou('cuisse' + c),
      D = C.clone().sub(H),
      l1 = this.L.cuisse,
      l2 = this.L.tibia;
    let l = D.length();
    const max = (l1 + l2) * 0.9985;
    if (l > max) {
      this.trop = (this.trop || 0) + 1;
      this.pire = Math.max(this.pire || 0, l - max);
      D.multiplyScalar(max / l);
      l = max;
    }
    const u = D.clone().normalize(),
      g = G.clone().addScaledVector(u, -G.dot(u)).normalize(),
      co = (l1 * l1 + l * l - l2 * l2) / (2 * l1 * l),
      si = Math.sqrt(Math.max(0, 1 - co * co)),
      K = u
        .clone()
        .multiplyScalar(co * l1)
        .addScaledVector(g, si * l1),
      d2 = D.clone().sub(K);
    this.vise('cuisse' + c, K, g);
    const av2 = g.clone().addScaledVector(u, 0.0);
    this.vise('tibia' + c, d2, av2);
    this.m['genou' + c].copy(this.m['cuisse' + c]).slerp(this.m['tibia' + c], 0.5);
    if (pied) this.m['pied' + c].copy(pied);
    else this.m['pied' + c].copy(this.m['tibia' + c]);
    this.m['orteil' + c].copy(this.m['pied' + c]);
    return H.add(D);
  }
  bras(c, d1, d2, av, pouce = av) {
    this.vise('bras' + c, d1, av);
    this.vise('avbras' + c, d2, pouce);
    this.m['coude' + c].copy(this.m['bras' + c]).slerp(this.m['avbras' + c], 0.5);
    this.m['main' + c].copy(this.m['avbras' + c]);
    this.m['doigts' + c].copy(this.m['main' + c]);
  }
  /* recopie dans les os affichés */
  pose() {
    const a = this.a;
    if (a.pose) return a.pose(this);
    for (const n of a.noms) {
      const p = a.pere[n],
        o = a.os[n];
      if (p) o.quaternion.copy(this.m[p]).invert().multiply(this.m[n]);
      else {
        o.quaternion.copy(this.m[n]);
        o.position.copy(this.bassin);
      }
    }
  }
}
export const eu = (x, y, z, o = 'YXZ') => Q().setFromEuler(new T.Euler(x, y, z, o));
const rad = Math.PI / 180;
/* la pose de l'image : appui à gauche de l'image, l'autre pied au ballon */
export const OUV = 0.42; /* au repos, la pointe des pieds est déjà ouverte de 24° */
export function poseImage(S) {
  const m = S.m;
  S.bassin.set(0.03, 0.888, 0.06);
  m.bassin.copy(eu(0.0, 0.05, 0.05));
  m.dos.copy(eu(0.0, 0.03, 0.01));
  m.buste.copy(eu(-0.01, 0.02, -0.03));
  m.cou.copy(eu(0.02, -0.02, 0.03));
  m.tete.copy(eu(0.01, -0.04, 0.085));
  for (const c of ['G', 'D']) m['clav' + c].copy(m.buste);
  S.bras('D', v(-0.36, -0.92, -0.1), v(-0.1, -0.965, 0.24), v(0.25, 0.1, 1));
  S.bras('G', v(0.37, -0.92, -0.08), v(0.13, -0.96, 0.25), v(-0.25, 0.1, 1));
  for (const c of ['G', 'D']) {
    const s = c === 'G' ? 1 : -1;
    m['main' + c].copy(m['avbras' + c]).multiply(eu(0, 0, -s * 0.06));
    m['doigts' + c].copy(m['main' + c]).multiply(eu(0, 0, -s * 0.1));
  }
  S.jambe('D', v(-0.215, 0.112, -0.02), v(-0.34, 0, 1), eu(0, OUV - 0.4, 0));
  S.jambe('G', v(0.105, 0.112, 0.06), v(0.22, 0, 1), eu(0, 0.62 - OUV, 0));
  S.pose();
}
export function poseRepos(S) {
  for (const n in S.m) S.m[n].identity();
  S.bassin.copy(S.r.bassin);
  S.pose();
}
/* bras posé : la main va au point voulu, le coude part vers le pôle, le pouce regarde où l'on veut */
Squelette.prototype.brasVers = function (c, M, pole, av, pouce) {
  const A = this.ou('bras' + c),
    D = M.clone().sub(A),
    l1 = this.L.bras,
    l2 = this.L.avbras;
  let l = D.length();
  const max = (l1 + l2) * 0.997;
  if (l > max) {
    D.multiplyScalar(max / l);
    l = max;
  }
  const u = D.clone().normalize(),
    g = pole.clone().addScaledVector(u, -pole.dot(u)).normalize(),
    co = Math.max(-1, Math.min(1, (l1 * l1 + l * l - l2 * l2) / (2 * l1 * l))),
    K = u
      .clone()
      .multiplyScalar(co * l1)
      .addScaledVector(g, Math.sqrt(1 - co * co) * l1);
  this.bras(c, K, D.clone().sub(K), av || v(0, 0.1, 1), pouce);
  return A.add(D);
};
/* un point du corps au repos, là où il est maintenant : il suit son os */
Squelette.prototype.point = function (os, x, y, z, o = v()) {
  const O = this.ou(os);
  return o.set(x, y, z).sub(this.r[os]).applyQuaternion(this.m[os]).add(O);
};
/* ce que font ses bras quand il attend, quelle que soit sa posture. t = secondes, r = graine propre au joueur */
export function brasDe(S, genre, { t = 0, r = 0 } = {}) {
  const m = S.m,
    resp = Math.sin(t * 1.45 + r),
    main = (k, x, y, z, f) => {
      m['main' + k].copy(m['avbras' + k]).multiply(eu(x, y, z));
      m['doigts' + k].copy(m['main' + k]).multiply(eu(0, 0, f));
    },
    tourne = (os, x, y, z) => v(x, y, z).applyQuaternion(m[os]);
  for (const k of ['G', 'D']) {
    const s = k === 'G' ? 1 : -1;
    if (genre === 'hanches') {
      S.brasVers(
        k,
        S.point('bassin', s * 0.192, 1.004 + 0.002 * resp, 0.117),
        tourne('buste', s, -0.1, -0.42),
        tourne('buste', -s * 0.4, 0.1, 1),
      );
      main(k, 0, -s * 0.55, -s * 0.35, -s * 0.45);
    } else if (genre === 'croises') {
      /* la main droite se pose sur l'autre bras, la gauche se glisse dessous */
      const d = k === 'D';
      S.brasVers(
        k,
        S.point('buste', -s * (d ? 0.035 : 0.02), (d ? 1.125 : 1.065) + 0.003 * resp, d ? 0.25 : 0.225),
        tourne('buste', s * 0.8, -1, 0.1),
        tourne('buste', 0, 0.35, 1),
        tourne('buste', 0, 1, 0.25),
      );
      main(k, 0, 0, -s * (d ? 0.5 : 0.3), -s * (d ? 0.5 : 0.2));
    } else if (genre === 'poches') {
      S.brasVers(
        k,
        S.point('bassin', s * 0.186, 0.905 + 0.002 * resp, 0.075),
        tourne('buste', s, 0, -0.75),
        tourne('buste', -s * 0.4, 0.1, 1),
      );
      /* la main descend dans la poche */
      const q = m['avbras' + k].clone();
      S.vise('avbras' + k, v(-s * 0.28, -1, 0.16), v(0, 0.1, 1));
      m['main' + k].copy(m['avbras' + k]);
      m['doigts' + k].copy(m['avbras' + k]);
      m['avbras' + k].copy(q);
    }
  }
}
/* debout, vivant. o : c = côté d'appui (1 = sa gauche), bras = '' | 'hanches' | 'croises' | 'poches', t = secondes, r = graine propre au joueur, regard [x,y] */
export function poseVie(S, o = {}) {
  const m = S.m,
    c = o.c || -1,
    t = o.t || 0,
    r = o.r || 0,
    A = c > 0 ? 'G' : 'D',
    L = c > 0 ? 'D' : 'G';
  const resp = Math.sin(t * 1.45 + r),
    bal = Math.sin(t * 0.52 + r * 2.1),
    lent = Math.sin(t * 0.31 + r * 1.3),
    re = o.regard || [0, 0];
  /* bassin déporté sur la jambe d'appui, épaules qui compensent */
  S.bassin.set(c * (0.03 + 0.004 * bal), 0.888 + 0.0012 * resp, 0.06);
  m.bassin.copy(eu(0, -c * 0.05, -c * (0.05 + 0.006 * bal)));
  m.dos.copy(eu(-0.006 * resp, -c * 0.03, -c * 0.01));
  m.buste.copy(eu(-0.012 - 0.016 * resp, -c * 0.02 + 0.02 * lent, c * (0.03 + 0.004 * bal)));
  m.cou.copy(eu(0.02 + 0.006 * resp, c * 0.02 + re[0] * 0.4 + 0.03 * lent, -c * 0.03));
  m.tete.copy(eu(0.01 + re[1], c * 0.04 + re[0] + 0.05 * lent, -c * (0.08 + 0.012 * bal)));
  for (const k of ['G', 'D']) {
    m['clav' + k].copy(m.buste).multiply(eu(0, 0, (k === 'G' ? 1 : -1) * 0.01 * resp));
  }
  const lb = (k, x1, z1, x2, z2) => {
    const s = k === 'G' ? 1 : -1;
    S.bras(
      k,
      v(s * (x1 + 0.006 * resp), -0.92, z1 + 0.01 * bal),
      v(s * x2, -0.965, z2 + 0.015 * bal),
      v(-s * 0.25, 0.1, 1),
    );
    m['main' + k].copy(m['avbras' + k]).multiply(eu(0, 0, -s * 0.06));
    m['doigts' + k].copy(m['main' + k]).multiply(eu(0, 0, -s * 0.1));
  };
  if (o.bras) brasDe(S, o.bras, { t, r });
  else {
    lb(A, 0.36, -0.1, 0.1, 0.24);
    lb(L, 0.37, -0.08, 0.13, 0.25);
  }
  /* jambes : l'appui sous le bassin, l'autre un peu devant */
  S.jambe(A, v(c * 0.215, 0.112, -0.02), v(c * 0.34, 0, 1), eu(0, c * (0.4 - OUV), 0));
  S.jambe(L, v(-c * 0.105, 0.112, 0.06), v(-c * 0.22, 0, 1), eu(0, -c * (0.62 - OUV), 0));
  S.pose();
}
