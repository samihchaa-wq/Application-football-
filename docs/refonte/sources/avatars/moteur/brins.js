/* les cheveux et les poils un par un : le dessin. Chaque brin est un ruban très fin qui fait toujours face à l'œil. La pousse est dans pousse.js. */
import * as T from 'three';
import { mat, couvre } from './matiere.js';
export * from './pousse.js';
/* des tableaux de la pousse à la forme à dessiner */
export function forme(b) {
  const F = new T.BufferGeometry(),
    A = (n, a, k, q) => F.setAttribute(n, new T.BufferAttribute(a, k, q));
  A('position', b.p, 3);
  A('normal', b.no, 4, true);
  A('aTg', b.tg, 4, true);
  A('aVi', b.vi, 4, true);
  A('aVj', b.vj, 4, true);
  A('aLa', b.la, 1, true);
  F.setIndex(new T.BufferAttribute(b.I, 1));
  /* longueur moyenne des mèches */ let L = 0,
    N = 0;
  {
    const v = b.p.length / 3 / b.n;
    for (let i = 0; i < b.n; i += Math.max(1, b.n >> 7)) {
      const o = i * v * 3,
        e = ((i + 1) * v - 1) * 3;
      L += Math.hypot(b.p[e] - b.p[o], b.p[e + 1] - b.p[o + 1], b.p[e + 2] - b.p[o + 2]);
      N++;
    }
    L /= N || 1;
  }
  F.userData.brins = { n: b.n, nt: b.nt, l: b.l, f: b.f, long: L };
  return F;
}
/* ---------- la matière d'un brin. reflet = (finesse du blanc, du coloré, force du blanc, du coloré) ; relief = (tons différents, racine foncée, arrondi du brin) */
const H_ = { value: 900 },
  v4 = new T.Vector4();
/* vu de loin, un cheveu est plus fin qu'un point de l'écran : on en dessine moins, et plus larges. L'œil voit la même matière, l'appareil travaille beaucoup moins.
   FINESSE.q : part des cheveux gardée quand l'appareil peine (1 = tous) */
/* v : part gardée dans la vue en cours, où la tête est plus petite */
export const FINESSE = {
  q: 1,
  v: 1,
  mini: 0.02,
  plein: 0 /* 1 : tous les poils, à leur vraie largeur (pour peindre le visage à plat) */,
};
const vA = new T.Vector3();
export function avant(r, _, cam) {
  r.getCurrentViewport(v4);
  H_.value = v4.w;
  const g = this.geometry,
    b = g.userData.brins,
    M = this.matrixWorld.elements;
  if (!b) return;
  if (FINESSE.plein) {
    g.setDrawRange(0, Infinity);
    const u = this.material.userData.B;
    if (u) u.uLarg.value = u.uGros.value = 1;
    return;
  }
  const e = Math.hypot(M[0], M[1], M[2]) || 1,
    d = Math.max(0.05, -vA.setFromMatrixPosition(this.matrixWorld).applyMatrix4(cam.matrixWorldInverse).z),
    px =
      (cam.isPerspectiveCamera ? d : 1) /
      (cam.projectionMatrix.elements[5] * v4.w) /
      e /* px : un demi-point de l'écran, en mètres sur la tête */,
    /* la tonte : des poils déjà minuscules, qu'élargir transformerait en gros points */ fq = FINESSE.q * FINESSE.v,
    fi = b.nt <= 3 ? Math.max(0.85, fq) : fq,
    q = Math.max(FINESSE.mini, Math.min(1, b.l / px) * fi),
    f = b.f || 1,
    n = Math.max(1, Math.min(b.n, Math.ceil((b.n * q) / f)));
  g.setDrawRange(0, n * (b.nt - 1) * 6);
  const u = this.material.userData.B;
  u.uLarg.value = b.n / (n * f);
  u.uGros.value = q * (b.gros || 1);
  /* plus la mèche est longue, plus sa pointe est libre */ if (u.uBal)
    u.uBalL.value = Math.min(1, Math.max(0, ((b.long || 0) - 0.01) / 0.06));
}
/* les brins d'une barbe : l'image peinte dessous fait déjà tout. De loin on en montre moins, jamais de plus larges */
export function avantFin(r, _, cam) {
  r.getCurrentViewport(v4);
  H_.value = v4.w;
  const g = this.geometry,
    b = g.userData.brins,
    M = this.matrixWorld.elements;
  if (!b) return;
  const u = this.material.userData.B;
  u.uLarg.value = u.uGros.value = 1;
  if (FINESSE.plein) {
    g.setDrawRange(0, 0);
    return;
  }
  const e = Math.hypot(M[0], M[1], M[2]) || 1,
    d = Math.max(0.05, -vA.setFromMatrixPosition(this.matrixWorld).applyMatrix4(cam.matrixWorldInverse).z),
    px = (cam.isPerspectiveCamera ? d : 1) / (cam.projectionMatrix.elements[5] * v4.w) / e,
    q = Math.min(1, Math.max(0, (b.l / px - 0.18) * 2.2)) * FINESSE.q;
  g.setDrawRange(0, Math.round(b.n * q) * (b.nt - 1) * 6);
}
/* un poil du visage bouge avec le point de peau où il est planté : ses racines sont déplacées par les muscles, puis lues ici */
export class Racines {
  constructor(L) {
    this.n = L.reduce((s, c) => s + c.n, 0);
    const p = new Float32Array(this.n * 3),
      q = new Float32Array(this.n * 3);
    let o = 0;
    for (const c of L) {
      c.deb = o;
      p.set(c.rac, o * 3);
      q.set(c.nor, o * 3);
      o += c.n;
    }
    const g = (this.geometry = new T.BufferGeometry());
    g.setAttribute('position', new T.BufferAttribute(p, 3));
    g.setAttribute('normal', new T.BufferAttribute(q, 3));
    this.h = Math.ceil(this.n / 256);
    this.d = new Float32Array(256 * this.h * 8);
    this.tex = new T.DataTexture(this.d, 256, this.h * 2, T.RGBAFormat, T.FloatType);
    this.v = -1;
  }
  repos() {
    const r = (this.r = this.geometry.attributes.position.array.slice()),
      o = 256 * this.h * 4;
    for (let i = 0; i < this.n; i++) for (let k = 0; k < 3; k++) this.d[o + i * 4 + k] = r[i * 3 + k];
  }
  suit() {
    const a = this.geometry.attributes.position;
    if (a.version === this.v) return;
    this.v = a.version;
    const p = a.array,
      { r, d } = this;
    for (let i = 0; i < this.n; i++) for (let k = 0; k < 3; k++) d[i * 4 + k] = p[i * 3 + k] - r[i * 3 + k];
    this.tex.needsUpdate = true;
  }
  fini() {
    this.tex.dispose();
    this.geometry.dispose();
  }
}
export function matBrins(o = {}) {
  const u = {
    ...(o.balance ? { uBal: o.balance, uBalL: { value: 0 } } : {}),
    uDep: { value: null },
    uSer: { value: new T.Vector3(1, 0, 0) },
    uDg: { value: 0 },
    uVh: H_,
    uGros: { value: 1 },
    uLarg: { value: o.large ?? 1 },
    uFin: { value: o.pointe ?? 0.15 },
    uB: { value: new T.Vector4(...(o.reflet || [80, 12, 0.05, 0.5])) },
    uD: { value: new T.Vector4(...(o.relief || [0.34, 0.42, 0.3, 0])) },
    ...(o.deux ? { uCoB: o.deux } : {}),
  };
  const m = mat({
    poil: 1,
    cl: 'cheveux',
    cle: 'brins' + (o.balance ? 'B' : '') + (o.suit ? 'S' : '') + (o.deux ? '2' : ''),
    side: T.DoubleSide,
    vtx0:
      (o.suit ? 'uniform highp sampler2D uDep;uniform vec3 uSer;uniform float uDg;float sPat=1.;' : '') +
      (o.deux ? 'attribute vec4 aLa;varying float vQui;' : 'attribute float aLa;') +
      (o.balance ? 'uniform vec4 uBal;uniform float uBalL;' : '') +
      'attribute vec4 aTg,aVi,aVj;uniform float uVh,uLarg,uFin;varying vec3 vTg;varying vec4 vBr;uniform vec3 uCle;',
    vtx:
      'vOc=vec3(1.);' +
      (o.balance ? 'transformed+=uBal.xyz*(uBalL*aVj.z*aVj.z);' : '') +
      (o.deux ? 'vQui=aLa.y;' : '') +
      (o.suit
        ? '{int id=gl_VertexID/int(uSer.x)+int(uSer.y);ivec2 ou=ivec2(id&255,id>>8);/* la patte se fond dans une coupe dégradée : poils plus courts, puis plus rares */if(uDg>0.){vec3 rc=texelFetch(uDep,ou+ivec2(0,int(uSer.z)),0).xyz;sPat=1.-uDg*smoothstep(-.098,-.030,rc.y);transformed=mix(rc,transformed,mix(.26,1.,sPat));}transformed+=texelFetch(uDep,ou,0).xyz;}'
        : ''),
    fv: `{vec3 tg=normalize(normalMatrix*aTg.xyz),E=normalize(-mvPosition.xyz),Bt=cross(tg,E);Bt/=max(length(Bt),1e-3);float t=aVj.z,l=${o.deux ? 'aLa.x*16.' : 'aLa'}*510e-6*uLarg*mix(.7,1.,smoothstep(0.,.2,t))*mix(1.,uFin,smoothstep(.45,1.,t)),px=-mvPosition.z/(projectionMatrix[1][1]*uVh),l2=max(l,px*.62);
      vBr=vec4(sign(aTg.w),t,aVj.w,l/l2);${o.suit ? 'if(uDg>0.)vBr.w*=step(fract(aVj.w*53.7),sPat*1.5-.02);' : ''}vTg=tg;mvPosition.xyz+=Bt*sign(aTg.w)*l2;gl_Position=projectionMatrix*mvPosition;vVue=-mvPosition.xyz;
      vec3 Lo=normalize(uCle*mat3(modelViewMatrix)),q=Lo*Lo;float so=q.x*(Lo.x>0.?aVi.x:aVi.y)+q.y*(Lo.y>0.?aVi.z:aVi.w)+q.z*(Lo.z>0.?aVj.x:aVj.y),ao=(aVi.x+aVi.y+aVi.z*1.5+aVi.w*.5+aVj.x+aVj.y)/6.;vOc=vec3(ao,1.,so);}`,
    frag0:
      (o.deux ? 'varying float vQui;uniform vec3 uCoB;' : '') +
      'varying vec3 vTg;varying vec4 vBr;uniform float uGros;uniform vec4 uB,uD;vec3 bN,bT;',
    frag: `${o.deux ? 'diffuseColor.rgb=mix(diffuseColor.rgb,uCoB,step(.5,vQui));' : ''}{float r=vBr.z-.5,t=vBr.y;diffuseColor.a=clamp(vBr.w+(fract(vBr.z*37.)-.5)*.12,0.,1.);if(diffuseColor.a<.04)discard;float r2=fract(vBr.z*13.7)-.5;/* moins de cheveux, plus larges : on adoucit leurs écarts de teinte */diffuseColor.rgb*=(1.+r*uD.x*mix(.45,1.,uGros))*mix(1.-uD.y,1.+uD.y*.35,smoothstep(0.,.8,t))*(1.+r2*vec3(.16,0.,-.14));}`,
    norm: `bT=normalize(vTg);bN=N;{vec3 Np=N-bT*dot(N,bT);float ln=length(Np);/* un cheveu debout n'a pas de face : il prend la lumière du crâne */Np=normalize(mix(N,Np/max(ln,1e-3),smoothstep(.15,.70,ln)));float x=vBr.x;vec3 Nc=normalize(E-bT*dot(E,bT))*sqrt(max(1.-x*x,0.))+normalize(cross(bT,E))*x;N=normalize(mix(Np,Nc,uD.z));}`,
    eclat: `{float r=vBr.z-.5,g=smoothstep(-.2,.5,dot(bN,uCle));vec3 h=normalize(uCle+E),T1=normalize(bT+bN*(-.09+r*.14)),T2=normalize(bT+bN*(.13+r*.20));float a1=dot(T1,h),a2=dot(T2,h),s1=pow(max(1.-a1*a1,0.),uB.x),s2=pow(max(1.-a2*a2,0.),uB.y);/* li : cheveux clairs = ombres plus douces et plus chaudes, moins d'éclats */float li=clamp((uCh.x-.1)/.65,0.,1.),ma=max(diffuse.r,max(diffuse.g,diffuse.b)),/* hc : blond et roux, dont l ombre tire vers le brun doré ; gris et blanc restent neutres */hc=smoothstep(0.,.42,li)*smoothstep(.25,.60,1.-min(diffuse.r,min(diffuse.g,diffuse.b))/max(ma,1e-3)),k2=mix(mix(.30,.56,li),1.,clamp(a.x*1.9,0.,1.))*mix(mix(.50,.72,li),1.16,a.z);L=lum(uChD,N,1.95);L=mix(L,vec3(dot(L,vec3(.3,.59,.11))),uCh.x)*pow(vec3(k2),mix(mix(vec3(1.,1.06,1.14),vec3(1.,1.02,1.05),li),vec3(.68,1.09,1.62),hc))*mix(1.42,1.60,li)+.10*k2;refl=refl*.12+(vec3(1.,.96,.90)*uB.z*s1+(.03+diffuseColor.rgb*1.6)*uB.w*s2)*a.z*g*mix(uCh.y,.62,li);}`,
    u,
  });
  couvre(m);
  m.userData.B = u;
  return m;
}
