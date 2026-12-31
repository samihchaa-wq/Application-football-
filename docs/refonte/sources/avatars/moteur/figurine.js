/* Le joueur vu en petit : le même visage et les mêmes cheveux, en version légère, pour en montrer vingt à la fois.
   cuis()     part de l'avatar complet : elle peint son visage à plat dans une petite image, garde un cheveu sur dix (plus large) et une tête simple.
   Figurine   affiche le résultat : deux dessins par joueur, un pour le corps et la tête, un pour les poils. Son squelette est celui de l'avatar complet : mêmes poses, mêmes gestes. */
import * as T from 'three';
import { mat, CUIT, DEROULE, deroule, jumeau } from './matiere.js';
import * as Br from './brins.js';
import * as X from './traits.js';
import { plat, haut } from './semis.js';
import { Avatar, tenue0, maillotFrag0, maillotFrag, shortFrag, chaussetteFrag } from './avatar.js';
const ZONE = {
  tete: 0,
  peau: 1,
  maillot: 2,
  col: 3,
  short: 4,
  chaussette: 5,
  chaussure: 6,
  semelle: 7,
  monture: 8,
  verre: 9,
  masse: 10,
};
const lisse = (a, b, x) => {
  const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
const q8 = (v) => Math.max(-127, Math.min(127, Math.round(v * 127)));
/* ---------- le corps léger, commun à tous : des points pris dans le corps complet */
export function corpsLeger(av, L) {
  const P = [];
  av.D.corps.forEach((p, k) => {
    const l = L.corps[k];
    if (!l) return;
    const g = av.pieces[k].geometry,
      n = l.v.length,
      G = new T.BufferGeometry(),
      pr = (nom, t, T_, norm) => {
        const s =
            nom === 'position'
              ? { array: g.userData.p1 || g.attributes.position.array, itemSize: 3 }
              : nom === 'aRepos'
                ? g.attributes.aRepos
                : g.attributes[nom],
          a = new T_(n * t);
        for (let i = 0; i < n; i++) for (let c = 0; c < t; c++) a[i * t + c] = s.array[l.v[i] * s.itemSize + c];
        G.setAttribute(nom, new T.BufferAttribute(a, t, norm));
      };
    pr('position', 3, Float32Array);
    pr('normal', 3, Float32Array);
    pr('oc', 3, Uint8Array, true);
    pr('aRepos', 3, Float32Array);
    pr('skinIndex', 4, Uint8Array);
    pr('skinWeight', 4, Float32Array);
    if (p.mat === 'peau') {
      const a = G.attributes.position.array,
        b = G.attributes.normal.array;
      for (let i = 0; i < n; i++) {
        const x = Math.abs(a[i * 3]),
          y = a[i * 3 + 1],
          z = a[i * 3 + 2],
          e =
            p.zone === 'jambe'
              ? 0.011 * lisse(0.59, 0.625, y) + 0.007 * lisse(0.462, 0.43, y)
              : 0.009 * lisse(0.15, 0.115, (x / 0.943 - 0.185) * 0.3547 - (y - 1.335) * 0.9238 - (z - 0.045) * 0.1444);
        for (let c = 0; c < 3; c++) a[i * 3 + c] -= b[i * 3 + c] * e;
      }
    }
    P.push({ G, i: l.i, zone: p.zone, mat: p.mat, n });
  });
  return P;
}
/* ---------- peindre le visage à plat */
const plein = new T.PlaneGeometry(2, 2),
  K = 4;
let resout = null;
/* seize points pour un : l'image réduite est lisse ; ce que rien n'a couvert prend la couleur d'à côté */
function matResout() {
  if (!resout)
    resout = new T.RawShaderMaterial({
      glslVersion: T.GLSL3,
      depthTest: false,
      depthWrite: false,
      uniforms: { a: { value: null }, b: { value: null }, ac: { value: null }, bc: { value: null }, s: { value: 0 } },
      vertexShader: 'in vec3 position;void main(){gl_Position=vec4(position,1.);}',
      fragmentShader: `precision highp float;uniform sampler2D a,b,ac,bc;uniform int s;out vec4 c0;
   void main(){int t=s/${K},m=t/2;ivec2 g=ivec2(gl_FragCoord.xy);bool bas=g.y<m;int ky=bas?${K * 2}:${K};ivec2 o=ivec2(g.x*${K},bas?g.y*ky:(g.y-m)*${K});vec4 c=vec4(0.);float p=0.,w=0.;for(int y=0;y<ky;y++)for(int x=0;x<${K};x++){vec4 n=texelFetch(b,o+ivec2(x,y),0);if(n.a>.5){vec4 q=texelFetch(a,o+ivec2(x,y),0);if(n.r<.5&&texelFetch(bc,o+ivec2(x,y),0).a>.5)q=texelFetch(ac,o+ivec2(x,y),0);w+=1.;p+=n.r;c+=q;}}
   for(int r=1;r<40&&w<1.;r++)for(int k=0;k<8;k++){float an=float(k)*.7854;ivec2 e=o+2+ivec2(vec2(cos(an),sin(an))*float(r*4));e.x=(e.x+s)%s;e.y=clamp(e.y,0,s-1);vec4 n=texelFetch(b,e,0);if(n.a>.5){w+=1.;p+=n.r;c+=texelFetch(a,e,0);}}
   c0=w<.5?vec4(.5,.5,.5,1.):bas?vec4(vec3(p/w),1.):vec4(c.rgb/w,1.);}`,
    });
  return resout;
}
/* ce qui se peint : la peau, qui porte déjà sa barbe et ses sourcils ; puis les cheveux couchés sur le crâne */
const aPeindre = (av) => [
  [
    av.tete,
    ...av.vi.g.children,
    /* les côtés tondus se peignent aussi */ ...(av.port.coupe || []).filter((m) => m.material === av.M.brinsRas),
  ].filter((m) => m.isMesh && m.visible),
  (av.port.coupe || []).filter((m) => m.material === av.M.brins),
];
const CIBLE = {
  count: 2,
  type: T.UnsignedByteType,
  format: T.RGBAFormat,
  depthBuffer: true,
  generateMipmaps: false,
  minFilter: T.NearestFilter,
  magFilter: T.NearestFilter,
  samples: 0,
};
function image(av, rendu, taille) {
  const S = taille * K,
    grand = new T.WebGLRenderTarget(S, S, CIBLE),
    grandC = new T.WebGLRenderTarget(S, S, CIBLE),
    petit = new T.WebGLRenderTarget(taille, taille * 1.5, {
      type: T.UnsignedByteType,
      format: T.RGBAFormat,
      depthBuffer: false,
      generateMipmaps: true,
      minFilter: T.LinearMipmapLinearFilter,
      magFilter: T.LinearFilter,
    });
  petit.texture.wrapS = T.RepeatWrapping;
  av.g.updateMatrixWorld(true);
  CUIT.px.value = 1 / S;
  const [L, LC] = aPeindre(av),
    tout = [...L, ...LC],
    mats = tout.map((m) => m.material),
    cam = new T.Camera(),
    av0 = globalThis.VUE,
    cible = rendu.getRenderTarget(),
    cc = rendu.getClearColor(new T.Color()),
    ca = rendu.getClearAlpha(),
    ac = rendu.autoClear,
    vis = [];
  cam.matrixWorldAutoUpdate = false;
  cam.matrixWorld.copy(av.gt.matrixWorld);
  cam.matrixWorldInverse.copy(cam.matrixWorld).invert();
  /* on ne dessine que ces pièces-là */ av.g.traverse((m) => {
    if (m.isMesh && !L.includes(m) && m.visible) {
      m.visible = false;
      vis.push(m);
    }
  });
  tout.forEach((m) => {
    m.material = jumeau(m.material);
  });
  globalThis.VUE = 'C';
  Br.FINESSE.plein = 1;
  rendu.autoClear = false;
  rendu.setClearColor(0, 0);
  rendu.setRenderTarget(grand);
  rendu.clear();
  const peint = () => {
    for (const t of [0, 1, -1]) {
      CUIT.t.value = t;
      rendu.render(av.g, cam);
    }
  };
  try {
    peint();
    L.forEach((m) => {
      m.visible = false;
    });
    LC.forEach((m) => {
      m.visible = true;
    });
    rendu.setRenderTarget(grandC);
    rendu.clear();
    if (LC.length) peint();
  } finally {
    globalThis.VUE = av0;
    Br.FINESSE.plein = 0;
    tout.forEach((m, i) => {
      m.material = mats[i];
      m.visible = true;
    });
    vis.forEach((m) => {
      m.visible = true;
    });
  }
  matResout();
  resout.uniforms.a.value = grand.textures[0];
  resout.uniforms.b.value = grand.textures[1];
  resout.uniforms.ac.value = grandC.textures[0];
  resout.uniforms.bc.value = grandC.textures[1];
  resout.uniforms.s.value = S;
  const pl = new T.Mesh(plein, resout);
  pl.frustumCulled = false;
  rendu.setRenderTarget(petit);
  rendu.render(pl, cam);
  rendu.setRenderTarget(cible);
  rendu.setClearColor(cc, ca);
  rendu.autoClear = ac;
  grand.dispose();
  grandC.dispose();
  return petit;
}
/* prépare les programmes de la carte graphique sans figer l'écran ; à attendre avant le premier cuis() */
const faux = (L) => {
  const s = new T.Scene();
  s.traverse = (f) => L.forEach(f);
  s.traverseVisible = () => {};
  return s;
};
export async function chauffe(av, rendu) {
  const [L, LC] = aPeindre(av),
    tout = [...L, ...LC],
    mats = tout.map((m) => m.material),
    av0 = globalThis.VUE,
    c0 = rendu.getRenderTarget(),
    t = new T.WebGLRenderTarget(4, 4, CIBLE),
    p = new T.WebGLRenderTarget(4, 4, { depthBuffer: false }),
    cam = new T.Camera(),
    P = [];
  try {
    globalThis.VUE = 'C';
    tout.forEach((m) => {
      m.material = jumeau(m.material);
    });
    rendu.setRenderTarget(t);
    P.push(rendu.compileAsync(faux(tout), cam));
    rendu.setRenderTarget(p);
    P.push(rendu.compileAsync(faux([new T.Mesh(plein, matResout())]), cam));
  } finally {
    globalThis.VUE = av0;
    tout.forEach((m, i) => {
      m.material = mats[i];
    });
    rendu.setRenderTarget(c0);
  }
  await Promise.all(P);
  t.dispose();
  p.dispose();
}
/* ---------- la tête légère et le nez, avec leur place dans l'image */
function tete(av, L) {
  const P = [],
    N = [],
    U = [],
    SI = [],
    SW = [],
    I = [],
    T0 = av.T0,
    g = av.tete.geometry,
    A = g.attributes,
    ajoute = (p, n, si, sw) => {
      P.push(...p);
      N.push(...n);
      U.push(null);
      SI.push(...si);
      SW.push(...sw);
      return P.length / 3 - 1;
    };
  const iT = av.noms.indexOf('tete');
  const fo = av.U.fond.value,
    fa = av.U.fondA.value,
    chevelu = (av.port.coupe || []).length && fo.x > 0,
    /* le volume de la barbe : le même que sur la grande tête */ Z = av.pB.Z,
    pu = [0, 0, 0],
    eh = [0, 0];
  for (const v of L.v) {
    const q = [0, 1, 2].map((c) => A.position.array[v * 3 + c]);
    if (chevelu) {
      /* sous les cheveux, le crâne se retire de 3 mm */ const r = [0, 1, 2].map((c) => A.aRepos.array[v * 3 + c]),
        h = r[1] + fa * Math.max(0, -r[2] - 0.03),
        k = (0.003 * lisse(fo.y + (fo.z - fo.y) * 0.7, fo.z + 0.02, h) * A.aLis.array[v]) / 255;
      for (let c = 0; c < 3; c++) q[c] -= A.normal.array[v * 3 + c] * k;
    }
    if (Z) {
      plat(A.aRepos.array[v * 3], A.aRepos.array[v * 3 + 1], A.aRepos.array[v * 3 + 2], pu);
      haut(Z, pu[0], pu[1], eh);
      for (let c = 0; c < 3; c++) q[c] += A.normal.array[v * 3 + c] * eh[0];
      q[1] -= eh[1];
    }
    ajoute(
      q,
      [0, 1, 2].map((c) => A.normal.array[v * 3 + c]),
      [0, 1, 2, 3].map((c) => A.skinIndex.array[v * 4 + c]),
      [0, 1, 2, 3].map((c) => A.skinWeight.array[v * 4 + c]),
    );
  }
  const tri = [];
  for (let k = 0; k < L.i.length; k += 3) tri.push([L.i[k], L.i[k + 1], L.i[k + 2]]);
  /* le nez : une rangée sur six, un point sur quatre */ const G = av.vi.nez.g.attributes,
    NT = 68,
    rg = [0, 5, 10, 15, 20, 25, 30, 36, 41, 45],
    pt = 17,
    b0 = P.length / 3;
  for (const j of rg)
    for (let i = 0; i < pt; i++) {
      const v = j * NT + i * 4;
      ajoute(
        [0, 1, 2].map((c) => G.position.array[v * 3 + c] + T0.getComponent(c)),
        [0, 1, 2].map((c) => G.normal.array[v * 3 + c]),
        [iT, 0, 0, 0],
        [1, 0, 0, 0],
      );
    }
  for (let j = 0; j < rg.length - 1; j++)
    for (let i = 0; i < pt; i++) {
      const a = b0 + j * pt + i,
        b = b0 + j * pt + ((i + 1) % pt),
        c = a + pt,
        d = b + pt;
      if (j) tri.push([a, c, b]);
      else if (i < pt - 0) tri.push([a, c, b]);
      tri.push([b, c, d]);
    }
  /* la place de chaque point dans l'image ; derrière la tête, un triangle à cheval sur le bord garde ses points du même côté */
  const loc = (v) => [P[v * 3] - T0.x, P[v * 3 + 1] - T0.y, P[v * 3 + 2] - T0.z],
    uv = P.length / 3,
    Uv = [];
  for (let v = 0; v < uv; v++) Uv.push(deroule(...loc(v)));
  const dbl = new Map();
  for (const t of tri) {
    const a = t.map((v) => Uv[v][0]),
      m = Math.max(...a);
    const w = t.map((v, k) => {
      if (m - a[k] <= 0.5) return v;
      let d = dbl.get(v);
      if (d === undefined) {
        d = ajoute(
          P.slice(v * 3, v * 3 + 3),
          N.slice(v * 3, v * 3 + 3),
          SI.slice(v * 4, v * 4 + 4),
          SW.slice(v * 4, v * 4 + 4),
        );
        Uv.push([Uv[v][0] + 1, Uv[v][1]]);
        dbl.set(v, d);
      }
      return d;
    });
    I.push(...w);
  }
  return {
    n: P.length / 3,
    P: new Float32Array(P),
    N: new Float32Array(N),
    SI: new Uint8Array(SI),
    SW: new Float32Array(SW),
    U: new Float32Array(Uv.flat()),
    I: new Uint16Array(I),
  };
}
/* ---------- les poils : on garde les premiers de chaque couche (ils sont rangés pour ça). Cheveux courts : beaucoup de brins, peu de points ; cheveux longs : l'inverse */
function poils(av, o) {
  const L = [];
  (av.port.coupe || []).forEach((m) => {
    const b = m.geometry.userData.brins;
    if (b && m.material !== av.M.brinsRas) L.push({ b, g: m.geometry.attributes });
  });
  if (!L.length) return null;
  /* la part de chaque couche suit la surface qu'elle couvre */ const aire = (c) => {
      const p = c.g.position.array,
        nt = c.b.nt,
        k = Math.min(c.b.n, 200);
      let s = 0;
      for (let i = 0; i < k; i++)
        for (let j = 0; j < nt - 1; j++) {
          const a = (i * nt + j) * 6;
          s += Math.hypot(p[a + 6] - p[a], p[a + 7] - p[a + 1], p[a + 8] - p[a + 2]);
        }
      return (s / k) * c.b.n * c.b.l;
    },
    lg = (c) => aire(c) / c.b.n / c.b.l,
    long = L.reduce((s, c) => s + aire(c) * lg(c), 0) / L.reduce((s, c) => s + aire(c), 0),
    NTP = long > 0.11 ? 7 : long > 0.05 ? 6 : long > 0.025 ? 5 : 4,
    budget = o.tri / (2 * (NTP - 1)),
    part = L.map((c) => Math.pow(aire(c), 0.7)),
    st = part.reduce((a, b) => a + b, 0) || 1,
    E = [];
  let lar = 0;
  L.forEach((c, i) => {
    c.k = Math.min(c.b.n, Math.max(12, Math.round((budget * part[i]) / st)));
  });
  for (const c of L) {
    const gr = Math.min(99, c.b.n / (c.k * (c.b.f || 1)));
    for (let i = 0; i < c.k; i++) E.push({ c, i, gr, o: (i + 0.5) / c.k });
  }
  /* on mélange les couches : dessiner la moitié de la liste montre la moitié de chacune */ E.sort((a, b) => a.o - b.o);
  const n = E.length,
    m = n * NTP * 2,
    p = new Float32Array(m * 3),
    no = new Int8Array(m * 4),
    tg = new Int8Array(m * 4),
    vi = new Uint8Array(m * 4),
    vj = new Uint8Array(m * 4),
    la = new Uint8Array(m * 4),
    I = new (m > 65535 ? Uint32Array : Uint16Array)(n * (NTP - 1) * 6);
  E.forEach((e, k) => {
    const { c, i, gr } = e,
      { nt } = c.b,
      G = c.g,
      Q = [];
    for (let j = 0; j < NTP; j++) {
      const u = (j / (NTP - 1)) * (nt - 1),
        a = Math.min(nt - 2, Math.floor(u)),
        v = u - a,
        x = (i * nt + a) * 2,
        y = x + 2,
        w = [];
      for (let q = 0; q < 3; q++) w.push(G.position.array[x * 3 + q] * (1 - v) + G.position.array[y * 3 + q] * v);
      Q.push([w, x, y, v]);
    }
    for (let j = 0; j < NTP; j++) {
      const w = Q[j][0],
        a = Q[Math.max(0, j - 1)][0],
        b = Q[Math.min(NTP - 1, j + 1)][0],
        d = Math.max(
          Math.hypot(w[0] - a[0], w[1] - a[1], w[2] - a[2]),
          Math.hypot(w[0] - b[0], w[1] - b[1], w[2] - b[2]),
        ),
        O = [w[0], w[1] - 0.045, w[2] + 0.022],
        l = Math.hypot(...O) || 1,
        e = Math.min(0.004, ((d * d) / (8 * l)) * 0.6) / l;
      Q[j][4] = O.map((x) => x * e);
    }
    for (const q of Q) for (let c = 0; c < 3; c++) q[0][c] += q[4][c];
    for (let j = 0; j < NTP; j++) {
      const [w, x, y, v] = Q[j],
        a = Q[Math.max(0, j - 1)][0],
        b = Q[Math.min(NTP - 1, j + 1)][0],
        t = [b[0] - a[0], b[1] - a[1], b[2] - a[2]],
        l = Math.hypot(...t) || 1,
        h = (k * NTP + j) * 2;
      for (let z = 0; z < 2; z++) {
        const d = h + z,
          li = (A, q, n) => A.array[x * n + q] * (1 - v) + A.array[y * n + q] * v;
        for (let q = 0; q < 3; q++) {
          p[d * 3 + q] = w[q];
          no[d * 4 + q] = li(G.normal, q, 4);
          tg[d * 4 + q] = q8(t[q] / l);
        }
        tg[d * 4 + 3] = z ? 127 : -127;
        for (let q = 0; q < 4; q++) {
          vi[d * 4 + q] = li(G.aVi, q, 4);
          vj[d * 4 + q] = q === 3 ? G.aVj.array[x * 4 + 3] : li(G.aVj, q, 4);
        }
        /* largeur : un cheveu en remplace plusieurs */ const W = G.aLa.array[x] * gr;
        la[d * 4] = Math.min(255, Math.round(W / 16));
        if (!j && !z) lar += W;
      }
      if (j < NTP - 1) {
        const q = (k * (NTP - 1) + j) * 6;
        I[q] = h;
        I[q + 1] = h + 1;
        I[q + 2] = h + 2;
        I[q + 3] = h + 1;
        I[q + 4] = h + 3;
        I[q + 5] = h + 2;
      }
    }
  });
  return { p, no, tg, vi, vj, la, I, n, nt: NTP, l: (lar / n / 255) * 510e-6 * 0.92, f: 1, gros: 0.1 };
}
/* la masse sombre qui reste sous les cheveux crépus */
function masse(av, L) {
  const c = av.choix.coupe,
    l = (L.bases || {})[c],
    m = (av.port.coupe || []).find((m) => !m.geometry.userData.brins);
  if (!l || !m) return [];
  const A = m.geometry.attributes,
    G = new T.BufferGeometry(),
    n = l.v.length,
    p = new Float32Array(n * 3),
    q = new Float32Array(n * 3),
    g = av.U.sous.value;
  l.v.forEach((v, i) => {
    const x = [0, 1, 2].map((k) => A.position.array[v * 3 + k]),
      d = [x[0], x[1] - 0.045, x[2] + 0.022],
      e = Math.hypot(...d) || 1,
      ep = A.aFil.array[v * 4 + 3],
      k = (Math.max(ep - 0.6, 0) * 0.001 * (1 - g) * 0.8 + 0.003 * (1 - lisse(2, 8, ep))) / e;
    for (let c = 0; c < 3; c++) {
      p[i * 3 + c] = x[c] - d[c] * k;
      q[i * 3 + c] = A.normal.array[v * 3 + c];
    }
  });
  G.setAttribute('position', new T.BufferAttribute(p, 3));
  G.setAttribute('normal', new T.BufferAttribute(q, 3));
  G.setIndex(new T.BufferAttribute(Uint16Array.from(l.i), 1));
  return [[G, ZONE.masse]];
}
/* ---------- tout ce qu'il faut garder d'un joueur */
const lin = (c) => c.getHex(T.LinearSRGBColorSpace),
  rvb = (c) => [c.r, c.g, c.b];
export function cuis(av, rendu, L, o = {}) {
  const c = av.choix,
    U = av.U,
    M = av.M,
    t = image(av, rendu, o.taille || 256);
  let lu = null;
  if (c.lunettes && c.lunettes !== 'aucune' && av.lu) {
    X.finesse(0.2);
    try {
      lu = X.lunettes(av.R, av.lu);
    } finally {
      X.finesse(av.fin);
    }
  }
  return {
    image: t.texture,
    cible: t,
    tete: tete(av, L.tete),
    poils: poils(av, { tri: o.tri || 7200 }),
    objets: [
      ...(lu ? [...lu.monture.map((g) => [g, ZONE.monture]), ...lu.verre.map((g) => [g, ZONE.verre])] : []),
      ...masse(av, L),
    ],
    corps: { c: c.corpulence || 0, e: c.epaules || 0, t: c.taille || 0, co: av.cou || 0 },
    ton: U.ton.value,
    peau: rvb(U.peau.value),
    rose: U.rose.value,
    chev: rvb(M.brins.color),
    chevR: M.brins.userData.U.uCh.value.toArray(),
    barbe: rvb(M.brinsB.color),
    lun: rvb(M.lunettes.color),
    tenue: {
      m1: rvb(U.m1.value),
      m2: rvb(U.m2.value),
      m3: rvb(U.m3.value),
      motif: U.motif.value,
      s1: rvb(U.s1.value),
      s2: rvb(U.s2.value),
      sm: U.sm.value,
      c1: rvb(U.c1.value),
      c2: rvb(U.c2.value),
      b1: rvb(M.chaussure.color),
      b3: rvb(M.semelle.color),
    },
  };
}
/* ---------- la matière du corps et de la tête : une seule, la zone dit quoi dessiner */
const ren = (s, a) =>
  s
    .replace(/\buC1\b/g, a[0])
    .replace(/\buC2\b/g, a[1])
    .replace(/\buMotif\b/g, a[2]);
function matFigure(u, noms) {
  const iG = noms.indexOf('brasG'),
    iD = noms.indexOf('brasD');
  return mat({
    cl: 'tissu',
    deux: 'peau',
    cle: 'figurine',
    side: T.DoubleSide,
    lis: 0.05,
    u,
    vtx0: 'attribute vec3 aRepos;attribute float aZ;varying float vZ,vBras;',
    vtx: `vRest=aRepos;vZ=aZ;vBras=0.;if(aZ>1.5&&aZ<2.5){vec4 e=vec4(greaterThan(abs(skinIndex-${iG}.),vec4(.5)))*vec4(greaterThan(abs(skinIndex-${iD}.),vec4(.5)));vBras=dot(skinWeight,1.-e);}`,
    fv: 'if(aZ>1.5&&aZ<2.5){vec4 q=projectionMatrix*(mvPosition+vec4(0.,0.,.050*(1.-smoothstep(.965,1.06,vRest.y)),0.));gl_Position.z=q.z/q.w*gl_Position.w;}',
    frag0:
      'varying float vZ,vBras;uniform sampler2D uVis;uniform vec4 uOeil;uniform float uClin,uRose,uMotif,uSm;uniform vec3 uPeau,uM1,uM2,uC3,uS1,uS2,uCh1,uCh2,uB1,uB3,uLu,uChe;vec2 uvT=vec2(0.);float bd(float d,float w){return smoothstep(-w,w,d);}' +
      maillotFrag0,
    frag: `if(vZ<.5){uvT=vRest.xy;float ferme=0.;if(uClin>.5){/* les yeux fermés : la peau prise juste au-dessus, et le trait des cils */vec2 e=vec2(abs(fract(uvT.x)-.5)-uOeil.x,uvT.y-uOeil.y)/uOeil.zw;if(dot(e,e)<1.){uvT.y=uOeil.y+uOeil.w*1.08;ferme=smoothstep(.34,.12,abs(e.y+.30+.25*e.x*e.x));}}vec3 t=texture2D(uVis,vec2(uvT.x,(1.+2.*clamp(uvT.y,.004,.996))/3.),-1.).rgb;diffuseColor.rgb=t*t*(1.-.72*ferme);coul2=diffuseColor.rgb;part2=texture2D(uVis,vec2(uvT.x,clamp(uvT.y,.01,.99)/3.)).r;}
     else if(vZ<1.5){vec3 P=vRest;vec3 q=(vec3(abs(P.x),P.yz)-vec3(.142,.512,.150))/vec3(.050,.045,.050);float k=exp(-dot(q,q))*.40+smoothstep(.80,.74,P.y)*step(.26,abs(P.x))*.30;coul2=uPeau*mix(vec3(1.),vec3(1.,.82,.78),k*uRose);diffuseColor.rgb=coul2;part2=1.;}
     else if(vZ<2.5)${ren(maillotFrag, ['uM1', 'uM2', 'uMotif'])}
     else if(vZ<3.5)diffuseColor.rgb=uC3;
     else if(vZ<4.5)${ren(shortFrag, ['uS1', 'uS2', 'uSm'])}
     else if(vZ<5.5)${ren(chaussetteFrag, ['uCh1', 'uCh2', 'uSm'])}
     else if(vZ<6.5)diffuseColor.rgb=uB1;else if(vZ<7.5)diffuseColor.rgb=uB3;else if(vZ<8.5)diffuseColor.rgb=uLu;else if(vZ<9.5)diffuseColor.rgb=vec3(.012,.014,.020);else diffuseColor.rgb=uChe*.62;`,
  });
}
/* les poils : la matière des cheveux, avec la couleur de la barbe en plus */
function matPoils(u) {
  const m = Br.matBrins({ deux: u });
  return m;
}
/* ---------- le joueur affiché */
export class Figurine {
  constructor(D, base, q) {
    this.q = q;
    this.g = new T.Group();
    this.os = {};
    this.repos = {};
    this.pere = {};
    Avatar.prototype._os.call(this, D);
    this.g.updateMatrixWorld(true);
    this.sq = new T.Skeleton(this.noms.map((n) => this.os[n]));
    this.T0 = new T.Vector3(...D.os.tete);
    this.gt = new T.Group();
    this.os.tete.add(this.gt);
    this.gt.position.copy(this.T0).sub(this.repos.tete);
    /* le corps, à la carrure voulue */ const pieces = base.map((p) => {
      const G = new T.BufferGeometry();
      G.setAttribute('position', new T.BufferAttribute(p.G.attributes.position.array.slice(), 3));
      return { geometry: G, userData: { zone: p.zone }, p };
    });
    this.pieces = pieces;
    Avatar.prototype._carrure.call(this, q.corps.c, q.corps.e, q.corps.co);
    const lun = q.objets,
      t = q.tete,
      n = t.n + base.reduce((s, p) => s + p.n, 0) + lun.reduce((s, [g]) => s + g.attributes.position.count, 0),
      ni = t.I.length + base.reduce((s, p) => s + p.i.length, 0) + lun.reduce((s, [g]) => s + g.index.count, 0);
    const P = new Float32Array(n * 3),
      N = new Int8Array(n * 4),
      O = new Uint8Array(n * 4).fill(255),
      R = new Float32Array(n * 3),
      Z = new Uint8Array(n * 4),
      SI = new Uint8Array(n * 4),
      SW = new Uint8Array(n * 4),
      I = new Uint16Array(ni);
    let v = 0,
      k = 0;
    const iT = this.noms.indexOf('tete');
    const poids = (d, A, s) => {
      let r = 255,
        m = 0;
      for (let c = 0; c < 4; c++) {
        const w = Math.round(A[s + c] * 255);
        SW[d * 4 + c] = w;
        r -= w;
        if (w > SW[d * 4 + m]) m = c;
      }
      SW[d * 4 + m] += r;
    };
    for (let i = 0; i < t.n; i++) {
      P.set(t.P.subarray(i * 3, i * 3 + 3), i * 3);
      for (let c = 0; c < 3; c++) N[i * 4 + c] = q8(t.N[i * 3 + c]);
      R[i * 3] = t.U[i * 2];
      R[i * 3 + 1] = t.U[i * 2 + 1];
      SI.set(t.SI.subarray(i * 4, i * 4 + 4), i * 4);
      poids(i, t.SW, i * 4);
    }
    I.set(t.I);
    v = t.n;
    k = t.I.length;
    pieces.forEach(({ geometry, p }) => {
      const A = p.G.attributes,
        z = ZONE[p.mat === 'peau' ? 'peau' : p.mat];
      P.set(geometry.attributes.position.array, v * 3);
      R.set(A.aRepos.array, v * 3);
      SI.set(A.skinIndex.array, v * 4);
      for (let i = 0; i < p.n; i++) {
        const d = v + i;
        for (let c = 0; c < 3; c++) {
          N[d * 4 + c] = q8(A.normal.array[i * 3 + c]);
          O[d * 4 + c] = A.oc.array[i * 3 + c];
        }
        Z[d * 4] = z;
        poids(d, A.skinWeight.array, i * 4);
      }
      for (const i of p.i) I[k++] = i + v;
      v += p.n;
    });
    for (const [g, z] of lun) {
      const A = g.attributes,
        c = A.position.count;
      for (let i = 0; i < c; i++) {
        const d = v + i;
        for (let j = 0; j < 3; j++) {
          P[d * 3 + j] = A.position.array[i * 3 + j] + this.T0.getComponent(j);
          N[d * 4 + j] = q8(A.normal.array[i * 3 + j]);
        }
        Z[d * 4] = z;
        SI[d * 4] = iT;
        SW[d * 4] = 255;
      }
      for (const i of g.index.array) I[k++] = i + v;
      v += c;
    }
    const G = (this.geo = new T.BufferGeometry()),
      a = (nom, A, t, norm) => G.setAttribute(nom, new T.BufferAttribute(A, t, norm));
    a('position', P, 3);
    a('normal', N, 4, true);
    a('oc', O, 4, true);
    a('aRepos', R, 3);
    a('aZ', Z, 4);
    a('skinIndex', SI, 4);
    a('skinWeight', SW, 4, true);
    G.setIndex(new T.BufferAttribute(I, 1));
    const c = (x) => ({ value: new T.Color().setRGB(...x) }),
      w = q.tenue,
      eye = [deroule(0.0487, -0.001, 0.125), deroule(0.0487 + 0.034, 0.0225, 0.115)];
    this.u = {
      uVis: { value: q.image },
      uOeil: { value: new T.Vector4(eye[0][0] - 0.5, eye[0][1], eye[1][0] - eye[0][0], eye[1][1] - eye[0][1]) },
      uClin: { value: 0 },
      uRose: { value: q.rose },
      uTon: { value: q.ton },
      uMotif: { value: w.motif },
      uSm: { value: w.sm },
      uPeau: c(q.peau),
      uM1: c(w.m1),
      uM2: c(w.m2),
      uC3: c(w.m3),
      uS1: c(w.s1),
      uS2: c(w.s2),
      uCh1: c(w.c1),
      uCh2: c(w.c2),
      uB1: c(w.b1),
      uB3: c(w.b3),
      uLu: c(q.lun),
      uChe: c(q.chev),
    };
    this.corps = new T.SkinnedMesh(G, matFigure(this.u, this.noms));
    this.corps.frustumCulled = false;
    this.g.add(this.corps);
    this.g.updateMatrixWorld(true);
    this.corps.bind(this.sq, new T.Matrix4());
    if (q.poils) {
      const b = q.poils,
        F = new T.BufferGeometry(),
        a = (nom, A, t, norm) => F.setAttribute(nom, new T.BufferAttribute(A, t, norm));
      a('position', b.p, 3);
      a('normal', b.no, 4, true);
      a('aTg', b.tg, 4, true);
      a('aVi', b.vi, 4, true);
      a('aVj', b.vj, 4, true);
      a('aLa', b.la, 4, true);
      F.setIndex(new T.BufferAttribute(b.I, 1));
      F.userData.brins = { n: b.n, nt: b.nt, l: b.l, f: b.f, gros: b.gros };
      const m = (this.mp = matPoils({ value: new T.Color().setRGB(...q.barbe) }));
      m.color.setRGB(...q.chev);
      m.userData.U.uCh.value.fromArray(q.chevR);
      this.poils = new T.Mesh(F, m);
      this.poils.frustumCulled = false;
      this.poils.onBeforeRender = Br.avant;
      this.gt.add(this.poils);
    }
    this.g.scale.setScalar(1 + q.corps.t * 0.035);
  }
  fini() {
    this.geo.dispose();
    this.corps.material.dispose();
    if (this.poils) {
      this.poils.geometry.dispose();
      this.mp.dispose();
    }
    this.sq.dispose();
    if (this.q.cible) this.q.cible.dispose();
  }
}
