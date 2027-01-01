/* Le joueur vu en petit, à l'écran : le même visage, le même corps et les mêmes cheveux, en version légère, pour en montrer vingt à la fois.
   Deux dessins par joueur : un pour le corps et la tête, un pour les cheveux. Son squelette est celui de l'avatar complet : mêmes poses, mêmes gestes.
   Les volumes viennent de l'équipier (equipier.js) ; ici on les assemble, une fois par avatar différent : deux joueurs identiques partagent les mêmes. */
import * as T from 'three';
import { mat } from './matiere.js';
import { deroule } from './deroule.js';
import * as Br from './brins.js';
import * as Co from './couleurs.js';
import * as X from './traits.js';
import { mesures, PAS } from './mesures.js';
import { monteOs, carrure } from './ossature.js';
import { maillotFrag0, maillotFrag, shortFrag, chaussetteFrag } from './tissus.js';

/* chaque point sait de quelle matière il est */
const ZONE = {
    tete: 0,
    bras: 1,
    maillot: 2,
    col: 3,
    short: 4,
    chaussette: 5,
    chaussure: 6,
    semelle: 7,
    monture: 8,
    verre: 9,
    masse: 10,
    bandeau: 11,
    casquette: 12,
    jambe: 13,
  },
  q8 = (v) => Math.max(-127, Math.min(127, Math.round(v * 127)));

/* ---------- les numéros : une planche, dessinée une fois. La dernière case est le dos du coach */
const COACH = 31;
let PLANCHE = null;
function planche() {
  if (PLANCHE) return PLANCHE;
  const c = document.createElement('canvas');
  c.width = 1024;
  c.height = 512;
  const x = c.getContext('2d'),
    /* rouge : le chiffre ; vert : le chiffre et son contour */
    ecrit = (t, X, Y, l) => {
      x.strokeText(t, X, Y, l);
      x.fillText(t, X, Y, l);
    };
  x.fillStyle = '#000';
  x.fillRect(0, 0, 1024, 512);
  x.textAlign = 'center';
  x.lineJoin = 'round';
  x.strokeStyle = '#0f0';
  x.fillStyle = '#ff0';
  x.font = '900 116px "Sofia Sans Condensed", sans-serif';
  x.lineWidth = 16;
  for (let i = 0; i < COACH; i++) ecrit(i + 1, (i % 8) * 128 + 64, (i >> 3) * 128 + 104);
  x.font = '800 50px "Sofia Sans Condensed", sans-serif';
  x.lineWidth = 9;
  ecrit('COACH', 960, 466, 122);
  PLANCHE = new T.CanvasTexture(c);
  PLANCHE.anisotropy = 4;
  return PLANCHE;
}

/* ---------- la matière du corps et de la tête : une seule, la zone dit quoi dessiner */
const ren = (s, a) =>
  s
    .replace(/\buC1\b/g, a[0])
    .replace(/\buC2\b/g, a[1])
    .replace(/\buMotif\b/g, a[2]);
const SOLEIL = `{float so=dot(N,normalize(vec3(.74,.62,.28)));outgoingLight*=mix(vec3(.36,.43,.57),vec3(1.34,1.26,1.12),smoothstep(-.30,.82,so));outgoingLight/=1.+max(outgoingLight-.80,0.)*.95;}`;
function matFigure(u, noms) {
  const iG = noms.indexOf('brasG'),
    iD = noms.indexOf('brasD');
  return mat({
    cl: 'tissu',
    deux: 'peau',
    cle: 'figurine',
    soleil: SOLEIL,
    side: T.DoubleSide,
    lis: 0.05,
    u,
    vtx0: 'attribute vec3 aRepos;attribute float aZ;varying float vZ,vBras;uniform float uGant;uniform vec2 uSurv;uniform vec3 uGantA,uGantD;',
    /* un survêtement est plus large que la peau, des gants plus épais que la main */
    vtx: `vRest=aRepos;vZ=aZ;vBras=0.;
     if(aZ>1.5&&aZ<2.5){vec4 e=vec4(greaterThan(abs(skinIndex-${iG}.),vec4(.5)))*vec4(greaterThan(abs(skinIndex-${iD}.),vec4(.5)));vBras=dot(skinWeight,1.-e);}
     else if(aZ>.5&&aZ<1.5){float g=dot(vec3(abs(aRepos.x),aRepos.yz)-uGantA,uGantD);if(uGant>.5)transformed+=objectNormal*.0048*smoothstep(-.044,-.036,g);if(uSurv.x>.5)transformed+=objectNormal*.010*(1.-smoothstep(-.036,-.022,g));}
     else if(uSurv.y>.5){if(aZ>12.5)transformed+=objectNormal*.034;else if(aZ>4.5&&aZ<5.5)transformed+=objectNormal*.014*smoothstep(.09,.15,aRepos.y)*smoothstep(.47,.38,aRepos.y);}`,
    fv: 'if(aZ>1.5&&aZ<2.5){vec4 q=projectionMatrix*(mvPosition+vec4(0.,0.,.050*(1.-smoothstep(.965,1.06,vRest.y)),0.));gl_Position.z=q.z/q.w*gl_Position.w;}',
    frag0:
      'varying float vZ,vBras;uniform sampler2D uVis,uNumT;uniform vec4 uOeil;uniform float uClin,uRose,uMotif,uSm,uGant,uCha;uniform vec2 uSurv;uniform vec3 uGantA,uGantD,uGantC,uPeau,uM1,uM2,uC3,uS1,uS2,uCh1,uCh2,uB1,uB3,uLu,uChe,uBan,uCas,uChaC,uDos,uNumC,uNumO;vec2 uvT=vec2(0.);float bd(float d,float w){return smoothstep(-w,w,d);}' +
      maillotFrag0,
    frag: `vec2 gx=dFdx(vRest.xy),gy=dFdy(vRest.xy);float pz=max(length(dFdx(vRest)),length(dFdy(vRest)))*.7+1e-5;
     if(vZ<.5){uvT=vRest.xy;float ferme=0.;if(uClin>.5){/* les yeux fermés : la peau prise juste au-dessus, et le trait des cils */vec2 e=vec2(abs(fract(uvT.x)-.5)-uOeil.x,uvT.y-uOeil.y)/uOeil.zw;if(dot(e,e)<1.){uvT.y=uOeil.y+uOeil.w*1.08;ferme=smoothstep(.34,.12,abs(e.y+.30+.25*e.x*e.x));}}vec3 t=texture2D(uVis,vec2(uvT.x,(1.+2.*clamp(uvT.y,.004,.996))/3.),-1.).rgb;diffuseColor.rgb=t*t*(1.-.72*ferme);coul2=diffuseColor.rgb;part2=texture2D(uVis,vec2(uvT.x,clamp(uvT.y,.01,.99)/3.)).r;}
     else if(vZ<1.5||vZ>12.5){vec3 P=vRest;vec3 q=(vec3(abs(P.x),P.yz)-vec3(.142,.512,.150))/vec3(.050,.045,.050);float k=exp(-dot(q,q))*.40+smoothstep(.80,.74,P.y)*step(.26,abs(P.x))*.30;coul2=uPeau*mix(vec3(1.),vec3(1.,.82,.78),k*uRose);diffuseColor.rgb=coul2;part2=1.;
      if(vZ<1.5){float g=dot(vec3(abs(P.x),P.yz)-uGantA,uGantD);if(uSurv.x>.5){float m=1.-bd(g+.026,pz);diffuseColor.rgb=mix(coul2,uM1*mix(1.,.72,bd(g+.046,pz)),m);part2=1.-m;}else if(uGant>.5){float m=bd(g+.040,pz);diffuseColor.rgb=mix(coul2,mix(uM1,uGantC,bd(g+.004,pz)),m);part2=1.-m;}}
      else if(uSurv.y>.5){float a=atan(abs(P.x)-.135,P.z-.098);diffuseColor.rgb=mix(uS1,uS2,bd(.20-abs(a-1.62),pz*8.)*uSm);part2=0.;}}
     else if(vZ<2.5){${ren(maillotFrag, ['uM1', 'uM2', 'uMotif'])}
      vec3 P=vRest;
      /* la veste : épaules de couleur, fermeture devant */if(uSurv.x>.5){diffuseColor.rgb=mix(uM1,uC3,bd(P.y-1.262,pz));diffuseColor.rgb*=1.-.45*(1.-smoothstep(.0012,.0020+pz*1.5,abs(P.x)))*step(.05,P.z);}
      /* la chasuble : sans manches, un peu plus courte que le maillot */else if(uCha>.5){float m=(1.-bd(dot(vec2(abs(P.x)/.943,P.y)-vec2(.176,1.36),vec2(.968,.250))+.007,pz))*bd(P.y-.932,pz);diffuseColor.rgb=mix(diffuseColor.rgb,uChaC,m);}
      if(uDos.x>-.5&&P.z<.05){vec2 q=vec2(-P.x,P.y-1.168)/uDos.yz+.5;if(q.x>0.&&q.x<1.&&q.y>0.&&q.y<1.){vec2 e=1./(uDos.yz*vec2(8.,4.)),v=(vec2(mod(uDos.x,8.),3.-floor(uDos.x/8.))+q)/vec2(8.,4.);vec2 n=textureGrad(uNumT,v,gx*e,gy*e).rg;diffuseColor.rgb=mix(diffuseColor.rgb,mix(uNumO,uNumC,n.r),n.g);}}}
     else if(vZ<3.5)diffuseColor.rgb=uC3;
     else if(vZ<4.5)${ren(shortFrag, ['uS1', 'uS2', 'uSm'])}
     else if(vZ<5.5){if(uSurv.y>.5){float a=atan(abs(vRest.x)-.135-(.505-vRest.y)*.1,vRest.z-.098+(.505-vRest.y)*.137);diffuseColor.rgb=mix(uS1,uS2,bd(.24-abs(a-1.62),pz*10.)*uSm);}else ${ren(chaussetteFrag, ['uCh1', 'uCh2', 'uSm'])}}
     else if(vZ<6.5)diffuseColor.rgb=uB1;else if(vZ<7.5)diffuseColor.rgb=uB3;else if(vZ<8.5)diffuseColor.rgb=uLu;else if(vZ<9.5)diffuseColor.rgb=vec3(.012,.014,.020);else if(vZ<10.5)diffuseColor.rgb=uChe*.62;else if(vZ<11.5)diffuseColor.rgb=uBan;
     /* la casquette : ses six coutures, son bouton, le pli de la visière */else{float k=vRest.z>.5?smoothstep(.0,.10,vRest.y):min(smoothstep(0.,.05+fwidth(vRest.x),abs(fract(vRest.x+.5)-.5)/max(1.-vRest.y,.2)),1.-.6*step(.93,vRest.y));diffuseColor.rgb=uCas*mix(.62,1.,k);}`,
  });
}

/* ---------- les couleurs d'un avatar, telles que le peintre et les matières les demandent */
const rvb = (c) => [c.r, c.g, c.b];
export function couleurs(c) {
  const p = Co.tonsPeau(Co.PEAUX[c.peau]),
    k = new T.Color(Co.CHEVEUX[c.cheveuxC]),
    cl = Co.clarte(k),
    b = c.barbeC == null ? Co.barbeDe(k) : new T.Color(Co.CHEVEUX[c.barbeC]);
  return {
    peau: rvb(new T.Color(p.c)),
    ton: p.ton,
    rose: 0.35 + 0.65 * p.rose,
    reflets: Co.reflets(cl),
    lunettes: rvb(new T.Color(c.lunettesC || '#1c1d22')),
    /* pour le peintre */
    peint: {
      iris: rvb(new T.Color(Co.IRIS[c.iris])),
      levreC: rvb(Co.melange(p.c, '#c23a44', 0.46 + 0.1 * p.rose)),
      brins: rvb(k),
      ras: rvb(Co.poilPeint(k, cl)),
      barbeC: rvb(b),
      sourcilC: rvb(Co.sourcil(k, cl, p.c)),
    },
  };
}

/* ---------- les volumes d'un avatar : le corps à sa carrure, la tête, et ce qui va autour. D : les pièces communes ; r : le calcul de l'équipier */
export class Modele {
  constructor(D, c, coul, r) {
    Object.assign(this, { c, coul, porte: 0 });
    this.cou = (mesures(c).ff.cou || 0) * PAS.cou;
    const P = [],
      ajoute = (z, n, p, N, I, o = {}) => P.push({ z: ZONE[z], n, p, N, I, ...o }),
      T0 = D.os.tete,
      iT = D.os.noms.indexOf('tete');
    ajoute('tete', r.tete.n, r.tete.P, r.tete.N, r.tete.I, { u: r.tete.U, si: r.tete.SI, sw: r.tete.SW });
    corps(D, c, this.cou).forEach((p, i) => {
      const b = D.corps[i];
      ajoute(b.mat === 'peau' ? b.zone : b.mat, b.n, p, b.no, b.i, { r: b.r, oc: b.oc, si: b.si, sw: b.sw });
    });
    for (const o of r.objets) ajoute(o.z, o.P.length / 3, o.P, o.N, o.I, { r: o.R });
    for (const [g, z] of lunettes(D, c, r.branches)) {
      const A = g.attributes;
      ajoute(
        z,
        A.position.count,
        A.position.array.map((v, i) => v + T0[i % 3]),
        A.normal.array,
        g.index.array,
      );
    }
    const n = P.reduce((s, p) => s + p.n, 0),
      G = (this.geo = new T.BufferGeometry()),
      pos = new Float32Array(n * 3),
      no = new Int8Array(n * 4),
      oc = new Uint8Array(n * 4).fill(255),
      re = new Float32Array(n * 3),
      zo = new Uint8Array(n * 4),
      si = new Uint8Array(n * 4),
      sw = new Uint8Array(n * 4),
      I = new Uint16Array(P.reduce((s, p) => s + p.I.length, 0));
    let v = 0,
      k = 0;
    for (const p of P) {
      const ent = p.N instanceof Int8Array;
      pos.set(p.p, v * 3);
      if (p.r) re.set(p.r, v * 3);
      if (p.si) {
        si.set(p.si, v * 4);
        sw.set(p.sw, v * 4);
      }
      for (let i = 0; i < p.n; i++) {
        const d = (v + i) * 4;
        zo[d] = p.z;
        for (let c = 0; c < 3; c++) no[d + c] = ent ? p.N[i * 3 + c] : q8(p.N[i * 3 + c]);
        if (p.oc) for (let c = 0; c < 3; c++) oc[d + c] = p.oc[i * 3 + c];
        if (p.u) {
          re[(v + i) * 3] = p.u[i * 2];
          re[(v + i) * 3 + 1] = p.u[i * 2 + 1];
        }
        /* ce qui tient à la tête la suit */
        if (!p.si) {
          si[d] = iT;
          sw[d] = 255;
        }
      }
      for (const i of p.I) I[k++] = i + v;
      v += p.n;
    }
    const a = (nom, A, t, norm) => G.setAttribute(nom, new T.BufferAttribute(A, t, norm));
    a('position', pos, 3);
    a('normal', no, 4, true);
    a('oc', oc, 4, true);
    a('aRepos', re, 3);
    a('aZ', zo, 4);
    a('skinIndex', si, 4);
    a('skinWeight', sw, 4, true);
    G.setIndex(new T.BufferAttribute(I, 1));

    const t = (this.image = new T.DataTexture(r.visage, 256, 384));
    t.wrapS = T.RepeatWrapping;
    t.magFilter = T.LinearFilter;
    t.minFilter = T.LinearMipmapLinearFilter;
    t.generateMipmaps = true;
    t.needsUpdate = true;

    const b = r.cheveux;
    if (b) {
      const F = (this.brins = new T.BufferGeometry()),
        a = (nom, A, t, norm) => F.setAttribute(nom, new T.BufferAttribute(A, t, norm));
      a('position', b.p, 3);
      a('normal', b.no, 4, true);
      a('aTg', b.tg, 4, true);
      a('aVi', b.vi, 4, true);
      a('aVj', b.vj, 4, true);
      a('aLa', b.la, 4, true);
      F.setIndex(new T.BufferAttribute(b.I, 1));
      F.userData.brins = { n: b.n, nt: b.nt, l: b.l, f: 1, gros: 0.1 };
    }
  }
  fini() {
    this.geo.dispose();
    this.image.dispose();
    this.brins?.dispose();
  }
}
/* le corps à une carrure donnée : le même calcul que pour l'avatar complet, gardé d'un joueur à l'autre */
function corps(D, c, cou) {
  const K = (D.carrures ||= new Map()),
    cle = [c.corpulence, c.epaules, cou].join();
  if (!K.has(cle)) {
    const o = squelette(D);
    o.pieces = D.corps.map((p) => {
      const g = new T.BufferGeometry();
      g.setAttribute('position', new T.BufferAttribute(p.p.slice(), 3));
      return { geometry: g, userData: { zone: p.zone } };
    });
    carrure(o, c.corpulence, c.epaules, cou);
    K.set(
      cle,
      o.pieces.map((p) => p.geometry.attributes.position.array),
    );
  }
  return K.get(cle);
}
function squelette(D) {
  const o = { g: new T.Group(), os: {}, repos: {}, pere: {}, pieces: [] };
  monteOs(o, D);
  return o;
}
/* les lunettes : celles de l'avatar complet, avec moins de points */
function lunettes(D, c, branches) {
  if (!c.lunettes || c.lunettes === 'aucune') return [];
  const q = D.relief,
    { z } = q,
    borne = (x, m) => Math.max(0, Math.min(m, x)),
    R = {
      z(x, y) {
        const u = borne(((x - q.x0) / (q.x1 - q.x0)) * (q.l - 1), q.l - 1.001),
          v = borne(((y - q.y0) / (q.y1 - q.y0)) * (q.h - 1), q.h - 1.001),
          i = Math.floor(u),
          j = Math.floor(v),
          k = j * q.l + i,
          a = z[k] + (z[k + 1] - z[k]) * (u - i),
          b = z[k + q.l] + (z[k + q.l + 1] - z[k + q.l]) * (u - i);
        return a + (b - a) * (v - j);
      },
    };
  X.finesse(0.2);
  try {
    const l = X.lunettes(R, {
      F: X.deforme(mesures(c).t),
      forme: c.lunettes,
      ecart: 0.0487 + (c.ecart || 0) * 0.0026,
      dehors: (_, y, z) => (branches.find((b) => Math.abs(b[0] - z) < 1e-6) || [0, 0])[1],
      verre: c.lunettes === 'sport' || c.lunettes === 'soleil',
    });
    return l ? [...l.monture.map((g) => [g, 'monture']), ...l.verre.map((g) => [g, 'verre'])] : [];
  } finally {
    X.finesse(1);
  }
}

/* ---------- sans 3D : le même squelette et ses couleurs, rien d'autre */
export class Silhouette {
  constructor(D, c) {
    Object.assign(this, squelette(D));
    carrure(this, c.corpulence, c.epaules, (mesures(c).ff.cou || 0) * PAS.cou);
    this.peau = Co.PEAUX[c.peau];
    this.poil = c.coupe === 'aucune' ? this.peau : Co.CHEVEUX[c.cheveuxC];
    this.large = 1 + 0.09 * (c.corpulence || 0);
    this.taille = 1 + (c.taille || 0) * 0.035;
    /* le visage, puis les cheveux : deux points chacun */
    this.crane = [
      [0.07, 0.07],
      [0.125, 0.062],
      [0.135, -0.04],
      [0.19, -0.022],
    ].map(([y, z]) => new T.Vector3(0, y, z));
  }
  habille(t, o = {}) {
    Object.assign(this, { t, o });
  }
  pose(S) {
    S.places();
  }
  clin() {}
  fini() {
    this.g.removeFromParent();
  }
  /* J : ses articulations ; m : leurs orientations. Rend les membres : deux bouts, épaisseur, couleur */
  traits(J, m) {
    const { t, o, peau, large: l } = this,
      [b, j] = o.survet || [0, 0],
      mi = (a, b, k) => J[a].clone().lerp(J[b], k),
      [menton, front, nuque, haut] = this.crane.map((v) => v.clone().applyQuaternion(m.tete).add(J.tete)),
      L = [
        [mi('cuisseG', 'cuisseD', 0.1), mi('cuisseG', 'cuisseD', 0.9), 0.27 * l, t.s1],
        [mi('bassin', 'buste', 0.35), mi('buste', 'cou', 0.45), 0.31 * l, o.chasuble || t.m1],
        [J.cou, menton, 0.11, peau],
        [menton, front, 0.2, peau],
        [nuque, haut, 0.215, o.casquette || this.poil],
      ];
    for (const c of ['G', 'D']) {
      const bras = mi('bras' + c, 'avbras' + c, 0.6),
        cuisse = mi('cuisse' + c, 'tibia' + c, 0.62);
      L.push(
        [J['bras' + c], bras, 0.12 * l, t.m1],
        [bras, J['avbras' + c], 0.085 * l, b ? t.m1 : peau],
        [J['avbras' + c], J['doigts' + c], 0.075 * l, b ? t.m1 : t.gants || peau],
        [J['cuisse' + c], cuisse, 0.19 * l, t.s1],
        [cuisse, J['tibia' + c], 0.13 * l, j ? t.s1 : peau],
        [J['tibia' + c], J['pied' + c], 0.105 * l, t.c1],
        [J['pied' + c], J['orteil' + c], 0.1, t.b1],
      );
    }
    return L;
  }
}

/* ---------- le joueur affiché */
function envoie() {
  if (this.boneTexture) this.boneTexture.needsUpdate = true;
}
export class Figurine {
  constructor(D, m) {
    Object.assign(this, squelette(D));
    this.m = m;
    m.porte++;
    const { c, coul } = m,
      { repos: R } = this;
    /* la carrure déplace les épaules après coup, comme sur l'avatar complet : le tissu suit */
    carrure(this, c.corpulence, c.epaules, m.cou);
    /* ses os ne sont pas des objets de la scène : pose() écrit elle-même où ils sont (vingt joueurs, vingt-sept os chacun) */
    this.g.clear();
    this.sq = new T.Skeleton(this.noms.map(() => null));
    this.sq.update = envoie;
    this.gt = new T.Group();
    this.g.add(this.gt);
    this.T0 = new T.Vector3(...D.os.tete).sub(R.tete);
    const k = (x) => ({ value: new T.Color().setRGB(...(x || [0, 0, 0])) }),
      oeil = [deroule(0.0487, -0.001, 0.125), deroule(0.0487 + 0.034, 0.0225, 0.115)];
    this.u = {
      uVis: { value: m.image },
      uOeil: {
        value: new T.Vector4(oeil[0][0] - 0.5, oeil[0][1], oeil[1][0] - oeil[0][0], oeil[1][1] - oeil[0][1]),
      },
      uClin: { value: 0 },
      uRose: { value: coul.rose },
      uTon: { value: coul.ton },
      uPeau: k(coul.peau),
      uLu: k(coul.lunettes),
      uChe: k(coul.peint.brins),
      uBan: { value: new T.Color(c.bandeau || '#000000') },
      uMotif: { value: 0 },
      uSm: { value: 1 },
      uGant: { value: 0 },
      uGantA: { value: R.mainG.clone() },
      uGantD: { value: R.mainG.clone().sub(R.avbrasG).normalize() },
      uCha: { value: 0 },
      uSurv: { value: new T.Vector2() },
      uDos: { value: new T.Vector3(-1, 0.3, 0.3) },
      uNumT: { value: planche() },
      ...Object.fromEntries(
        'uGantC uM1 uM2 uC3 uS1 uS2 uCh1 uCh2 uB1 uB3 uCas uChaC uNumC uNumO'.split(' ').map((n) => [n, k()]),
      ),
    };
    this.corps = new T.SkinnedMesh(m.geo, matFigure(this.u, this.noms));
    this.corps.frustumCulled = false;
    this.corps.boundingSphere = new T.Sphere(new T.Vector3(0, 0.9, 0), 1.2);
    this.corps.bindMode = T.DetachedBindMode;
    this.g.add(this.corps);
    this.corps.bind(this.sq, new T.Matrix4());
    if (m.brins) {
      this.mp = Br.matBrins({ deux: k(coul.peint.barbeC) });
      this.mp.color.setRGB(...coul.peint.brins);
      this.mp.userData.U.uCh.value.fromArray(coul.reflets);
      this.poils = new T.Mesh(m.brins, this.mp);
      this.poils.frustumCulled = false;
      this.poils.onBeforeRender = Br.avant;
      this.gt.add(this.poils);
    }
    this.taille = 1 + (c.taille || 0) * 0.035;
    this.g.scale.setScalar(this.taille);
  }
  /* t : la tenue (choix.js). num : le numéro ; numC : sa couleur ; chasuble : sa couleur, ou rien ; survet : [les bras, les jambes] couverts ; casquette : sa couleur */
  habille(t, o = {}) {
    const u = this.u,
      c = (n, x) => u[n].value.set(x);
    c('uM1', t.m1);
    c('uM2', t.m2 || t.m1);
    c('uC3', t.col || '#f3ece6');
    c('uS1', t.s1);
    c('uS2', t.s2 || t.s1);
    c('uCh1', t.c1);
    c('uCh2', t.c2 || t.c1);
    c('uB1', t.b1);
    c('uB3', t.b3 || Co.melange(t.b1, '#000000', 0.1));
    u.uMotif.value = t.motif || 0;
    u.uSm.value = t.s2 ? 1 : 0;
    u.uGant.value = t.gants ? 1 : 0;
    if (t.gants) c('uGantC', t.gants);
    u.uCha.value = o.chasuble ? 1 : 0;
    if (o.chasuble) c('uChaC', o.chasuble);
    u.uSurv.value.fromArray((o.survet || [0, 0]).map(Number));
    if (o.casquette) c('uCas', o.casquette);
    const coach = o.num === 'coach',
      l = coach ? 0.34 : 0.38;
    u.uDos.value.set(coach ? COACH : o.num ? (o.num - 1) % COACH : -1, l, l);
    if (o.num) {
      c('uNumC', o.numC || '#ffffff');
      c('uNumO', o.chasuble || t.m1);
    }
  }
  /* la posture S, os par os : où il est, comment il est tourné */
  pose(S) {
    const J = S.places(),
      { noms, repos } = this,
      b = this.sq.boneMatrices;
    for (let i = 0, o = 0; i < noms.length; i++, o += 16) {
      const n = noms[i],
        { x, y, z, w } = S.m[n],
        j = J[n],
        r = repos[n],
        a0 = 1 - 2 * (y * y + z * z),
        a1 = 2 * (x * y + z * w),
        a2 = 2 * (x * z - y * w),
        b0 = 2 * (x * y - z * w),
        b1 = 1 - 2 * (x * x + z * z),
        b2 = 2 * (y * z + x * w),
        c0 = 2 * (x * z + y * w),
        c1 = 2 * (y * z - x * w),
        c2 = 1 - 2 * (x * x + y * y);
      b[o] = a0;
      b[o + 1] = a1;
      b[o + 2] = a2;
      b[o + 4] = b0;
      b[o + 5] = b1;
      b[o + 6] = b2;
      b[o + 8] = c0;
      b[o + 9] = c1;
      b[o + 10] = c2;
      b[o + 12] = j.x - a0 * r.x - b0 * r.y - c0 * r.z;
      b[o + 13] = j.y - a1 * r.x - b1 * r.y - c1 * r.z;
      b[o + 14] = j.z - a2 * r.x - b2 * r.y - c2 * r.z;
      b[o + 15] = 1;
    }
    this.gt.quaternion.copy(S.m.tete);
    this.gt.position.copy(this.T0).applyQuaternion(S.m.tete).add(J.tete);
  }
  clin(oui) {
    this.u.uClin.value = +oui;
  }
  fini() {
    this.g.removeFromParent();
    this.corps.material.dispose();
    this.mp?.dispose();
    this.sq.dispose();
    this.m.porte--;
  }
}
