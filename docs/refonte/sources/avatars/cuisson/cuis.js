/* Deux choses que seul l'avatar complet sait donner aux joueurs vus en petit : son visage peint à plat, et un cheveu sur dix, plus large.
   Sert à préparer d'avance leurs pièces (legers.mjs). L'appli n'en a pas besoin. */
import * as T from 'three';
import { CUIT, jumeau } from '../moteur/matiere.js';
import * as Br from '../moteur/brins.js';
const q8 = (v) => Math.max(-127, Math.min(127, Math.round(v * 127)));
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
export function image(av, rendu, taille) {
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
/* ---------- les poils : on garde les premiers de chaque couche (ils sont rangés pour ça). Cheveux courts : beaucoup de brins, peu de points ; cheveux longs : l'inverse */
export function poils(av, o) {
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
