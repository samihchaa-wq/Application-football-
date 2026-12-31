import * as T from 'three';
import { SH } from './lumiere.js';
/* La lumière est celle des dessins, mesurée puis cuite dans la matière : elle suit la caméra, et ne coûte presque rien au téléphone.
   oc = ombres douces cuites par point : creux, ciel, ombre portée d'en haut */
const S = {};
for (const k in SH) S[k] = SH[k].map((v) => new T.Vector3(...v));
export const TEINTES = {
  peau: ['#f4e3cf', '#f2dcb4', '#cda179'],
  cheveux: ['#d3c4bb', '#d8ccc6', '#cfc4b4'],
  tissu: ['#dccdd2', '#eee4e8', '#dccfd4'],
  cuir: ['#d0b9a8', '#dccdc0', '#c9b5a4'],
  neutre: ['#dcd2d2', '#eee6e6', '#e0d6d6'],
};
export const CLE = new T.Vector3(0.36, 0.52, 0.78).normalize();
const lin = (c) => new T.Color(c);
/* images de lumière : la couleur reçue, lue d'après l'orientation de la surface */
const img = (u, w, h) => {
  const t = new T.DataTexture(u, w, h);
  t.minFilter = t.magFilter = T.LinearFilter;
  t.needsUpdate = true;
  return t;
};
/* elles arrivent avec la tête : à poser avant la première matière */
const IM = {};
let CHEV;
export function poseLumieres(L) {
  if (CHEV) return;
  for (const [k, w, h] of [
    ['clair', 64, 64],
    ['fonce', 64, 64],
    ['peint', 64, 80],
    ['ombre', 64, 6],
    ['ore', 96, 48],
    ['nezA', 64, 64],
    ['nezB', 64, 64],
    ['chevD', 64, 64],
    ['chevR', 64, 64],
  ])
    IM[k] = img(L[k], w, h);
  CHEV = L.chev;
}
const f4 = (x) => x.toFixed(4);
const lit0 = `vec3 lum(sampler2D t,vec3 N,float mx){
#ifdef CUIRE
return vec3(1.);
#endif
vec2 m=N.xy/sqrt(1.+max(N.z,-.2));vec3 q=texture2D(t,m*(.5/1.1)*(63./64.)+.5).rgb;return q*q*mx;}vec3 omb(sampler2D t,float a,float y){vec3 q=texture2D(t,vec2(a*(63./64.)+.5/64.,y)).rgb;return q*q*2.;}`;
const PEAU0 =
    'uniform sampler2D uOre;uniform float uOreA;uniform sampler2D uLA,uLB,uPt,uOm,uNA,uNB,uOr;uniform float uTon;float pNez=0.;',
  CHEV0 = 'uniform sampler2D uChD,uChR;uniform vec2 uCh;';
/* les cheveux : une lumière qui teinte la mèche, plus un reflet satiné qui ne dépend pas de sa couleur ; uCh = (teinte retirée, force du reflet) */
const chevL = (o) => {
  const [mD, mR, p, e, pw] = CHEV.map(f4);
  return `vec3 a=clamp(vOc,0.,1.);float kt=clamp((a.x-.05)/.75,0.,1.),kk=mix(${p},1.,kt*kt*(3.-2.*kt))*mix(${e},1.,pow(a.z,${pw}));vec3 k3=pow(vec3(kk),vec3(1.,1.08,1.22));vec3 L=lum(uChD,N,${mD});L=mix(L,vec3(dot(L,vec3(.3,.59,.11))),uCh.x)*k3;vec3 refl=lum(uChR,N,${mR})*k3*uCh.y;${o?.eclat || ''}`;
};
/* la peau : lumière (claire ou foncée selon le teint), ombre portée, creux, puis la peinture du visage (joues, orbites) */
const peauL = (
  pt,
  dos,
) => `float dsO=0.;vec3 a=clamp(vOc,0.,1.);vec3 L=mix(lum(uLA,N,2.5),lum(uLB,N,2.5),uTon),Om=mix(omb(uOm,a.z,.5/6.)*omb(uOm,a.x,1.5/6.)${pt ? '*omb(uOm,a.y,2.5/6.)' : ''},omb(uOm,a.z,3.5/6.)*omb(uOm,a.x,4.5/6.)${pt ? '*omb(uOm,a.y,5.5/6.)' : ''},uTon);
      ${pt && dos ? `/* de biais, les plis des oreilles ne font pas de points brillants ; de face, rien ne change */if(vOre.z>.3){float sx=vRest.x>0.?1.:-1.,w=smoothstep(.10,.36,vAx.z*sx)*smoothstep(.3,.8,vOre.z)*smoothstep(.40,.54,vOre.x)*uOreA;if(w>0.){vec3 ns=normalize(N+vec3(0.,0.,1.1));L=mix(L,min(L,mix(lum(uLA,ns,2.5),lum(uLB,ns,2.5),uTon)),w);}}` : ''}${pt ? `{vec2 u=vec2(abs(vRest.x)/.150,(vRest.y+.170)/.380);u=clamp(u,0.,1.);u=vec2((u.x*31.+.5)/64.,(u.y*79.+.5)/80.);vec3 p=mix(texture2D(uPt,u).rgb,texture2D(uPt,u+vec2(.5,0.)).rgb,uTon);p=p*p*2.;L*=mix(vec3(1.),p,smoothstep(-.03,.045,vRest.z));if(pNez>0.)L=mix(L,mix(lum(uNA,N,2.5),lum(uNB,N,2.5),uTon),pNez);}${dos ? `{/* les oreilles : creux rouge du côté de l'ombre, clair du côté de la lumière */float wo=vZo.y*smoothstep(-.1,.35,vAv);if(wo>0.){vec2 u=clamp(vec2((abs(vRest.x)-.094)/.046,(vRest.y+.082)/.094),0.,1.);u=vec2((u.x*23.+.5)/96.+(vRest.x>0.?.25:0.),(u.y*47.+.5)/48.);vec3 p=mix(texture2D(uOr,u).rgb,texture2D(uOr,u+vec2(.5,0.)).rgb,uTon);L*=mix(vec3(1.),p*p*2.,wo);}}{/* vue de côté, l'oreille est lue sur sa carte : bourrelet, pli, conque */float sx=vRest.x>0.?1.:-1.,ds=smoothstep(.34,.76,abs(vAx.z))*step(0.,vAx.z*sx)*uOreA;if(ds>0.&&vOre.z>.3){vec4 t=texture2D(uOre,vOre.xy);ds*=smoothstep(.35,.85,vOre.z);dsO=ds;float dn=ds*t.a;if(dn>0.){vec3 n2=normalize(vAx*sx-vAy*(t.g-.5)*6.-cross(vAx,vAy)*(t.r-.5)*6.);vec3 l2=mix(lum(uLA,n2,2.5),lum(uLB,n2,2.5),uTon)*1.05,l0=mix(lum(uLA,vAx*sx,2.5),lum(uLB,vAx*sx,2.5),uTon);/* peau foncee : le reflet reste chaud et discret */float g2=max(l2.g/max(l0.g,1e-3),1e-3);l2=mix(l2,l0*pow(g2,.62)*vec3(1.05,1.,.93),uTon*.85);L=mix(L,l2,dn);Om=mix(Om,vec3(1.),dn);N=normalize(mix(N,n2,dn));}L*=mix(vec3(1.),pow(vec3(max(t.b,.05)),vec3(1.0,1.9,2.3)),ds);}}` : ''}` : ''}L*=Om;${dos ? 'if(!gl_FrontFacing&&vRest.z<.072)L=mix(vec3(.42,.20,.12),L,' + (pt ? 'max(step(.02,dsO),step(.5,vOre.z))' : '0.') + ');' : ''}`;
/* la lumière reçue, selon la matière (c) ; z = suffixe des réglages */
const lumiere = (c, z, o) =>
  c === 'peau'
    ? peauL(z[0] === 'V', z !== 'VP') +
      "/* l'éclat satiné, mesuré sur les dessins : net sur les peaux foncées, à peine visible sur les claires */float nh=max(dot(N,vec3(.2583,.2519,.9326)),0.);vec3 refl=(vec3(1.,.81,.48)*.046*uTon*pow(nh,40.)+vec3(.9,1.,1.05)*.012*(1.-uTon)*pow(nh,60.))*a.x*a.z;" +
      (z[0] === 'V' ? 'refl*=1.-pBar;' : '')
    : c === 'cheveux'
      ? chevL(o)
      : `vec3 refl=vec3(0.);
#ifdef CUIRE
vec3 L=vec3(1.);
#else
vec3 L=max(uS${z}[0]+uS${z}[1]*N.y+uS${z}[2]*N.z+uS${z}[3]*N.x+uS${z}[4]*N.x*N.y+uS${z}[5]*N.y*N.z+uS${z}[6]*(3.*N.z*N.z-1.)+uS${z}[7]*N.x*N.z+uS${z}[8]*(N.x*N.x-N.y*N.y),vec3(.05));
#endif
       vec3 a=clamp(vOc,0.,1.);vec3 K=mix(uK0${z},vec3(1.),smoothstep(.15,1.,a.x))*mix(uK1${z},vec3(1.),pow(min(a.y*1.25,1.),1.5))*mix(uK2${z},vec3(1.),pow(a.z,1.35));
       {vec3 q=L*K;q=mix(q,vec3(dot(q,vec3(.3,.59,.11))),uDes${z});L=mix(pow(q,vec3(uExp${z})),vec3(1.),uPlat);}`;
/* pour mesurer : la page d'essai peut demander les normales, les ombres ou le genre de matière au lieu des couleurs */
const mesure = (cl, vis) =>
  ({
    n: `outgoingLight=N*.5+.5;`,
    o: 'outgoingLight=a;',
    m: `outgoingLight=vec3(${cl === 'peau' ? '1.,0.,0.' : cl === 'cheveux' ? '0.,1.,0.' : '0.,0.,1.'});`,
    p: 'outgoingLight=vRest*vec3(3.,2.,3.)+vec3(.5,.6,.5);',
    a: 'outgoingLight=diffuseColor.rgb;',
    q:
      cl === 'peau'
        ? vis
          ? 'outgoingLight=vec3(pNez,vZo.y,0.);'
          : 'outgoingLight=vec3(pNez,0.,0.);'
        : 'outgoingLight=vec3(0.);',
  })[globalThis.VUE] || '';
/* ---------- peindre le visage à plat, pour les joueurs vus en petit : la peau est déroulée comme une étiquette autour de la tête.
   l'appareil photo est posé dans le repère de la tête, uCuT = tour (0, 1, -1 : les bords se recollent derrière). La même formule sert à poser l'image sur la tête légère (deroule) */
export const CUIT = { t: { value: 0 }, px: { value: 1 / 1024 } };
const DER = [0.02, 0.7, -0.272, 0.476]; /* axe, part serrée devant, bas, hauteur */
export function deroule(x, y, z, s = 0) {
  let a = Math.atan2(x, z + DER[0]);
  if (s && a * s < 0 && z < -0.05) a += s * 2 * Math.PI;
  const g = a < 0 ? -1 : 1,
    t = Math.abs(a) / Math.PI,
    f = (q) => (q > 1 ? 2 - f(2 - q) : DER[1] * (1 - (1 - q) * (1 - q)) + (1 - DER[1]) * q);
  return [0.5 + 0.5 * g * f(t), (y - DER[2]) / DER[3]];
}
export const DEROULE = DER;
const uvG = `vec2 deroule(vec3 q,float tour){float a=atan(q.x,q.z+${DER[0]});if(tour*a<0.)a+=tour*6.2831853;vec2 d=vec2(a<0.?-1.:1.,abs(a)/3.14159265);float t=d.y>1.?2.-d.y:d.y,f=${DER[1].toFixed(3)}*(1.-(1.-t)*(1.-t))+${(1 - DER[1]).toFixed(3)}*t;return vec2(.5+.5*d.x*(d.y>1.?2.-f:f),(q.y-(${DER[2]}))/${DER[3]});}`;
/* un poil n'a pas d'épaisseur sur l'image : on l'ouvre dans le plan de la peau, au moins d'un demi-point */
const cuirePoil = `vec3 tg=normalize(mat3(modelViewMatrix)*aTg.xyz),E=normalize(vec3(q.x,0.,q.z+${DER[0]})),Bt=cross(tg,E);Bt/=max(length(Bt),.3);float t=aVj.z,l=aLa*510e-6*mix(.7,1.,smoothstep(0.,.2,t))*mix(1.,uFin,smoothstep(.45,1.,t)),l2=max(l,${DER[3]}*uCuX*.6);vBr=vec4(sign(aTg.w),t,aVj.w,l/l2);vTg=tg;q+=Bt*sign(aTg.w)*l2;{float ao=(aVi.x+aVi.y+aVi.z*1.5+aVi.w*.5+aVj.x+aVj.y)/6.;vOc=vec3(ao,1.,mix(ao,1.,.5));}`;
const cuireV = (poil) =>
  `{vec3 q=mvPosition.xyz;vVue=vec3(0.,0.,1.);${poil ? cuirePoil : ''}vec2 uv=deroule(q,uCuT);vCuA=uv.x;vCuP=q;gl_Position=vec4(uv*2.-1.,1.-2.*clamp(length(vec2(q.x,q.z+${DER[0]}))/.30,0.,1.),1.);}`;
/* uTon, le teint : 0 = lumière des peaux claires, 1 = celle des peaux foncées ; l'avatar donne le sien */
const TON = { value: 0 };
/* l'image : la couleur (racine carrée, pour garder les tons foncés). L'autre : la part qui reçoit la lumière de la peau, et si quelque chose est peint là */
const cuireF = (cl, o) =>
  `{${o.poil ? 'if(diffuseColor.a<hasard1(gl_FragCoord.xy))discard;' : 'if(diffuseColor.a<.5)discard;'}/* un triangle à cheval sur le bord traverserait toute l'image */if(abs(deroule(vCuP,uCuT).x-vCuA)>mix(.03,.003,smoothstep(.0,.05,length(vCuP.xz))))discard;${cl === 'peau' && o.visage && !o.piece ? 'if(!gl_FrontFacing)discard;' : ''}float pp=${cl === 'peau' ? (o.deux ? '1.-part2' : '1.') : o.deux === 'peau' ? 'part2' : '0.'};${o.poil ? 'outgoingLight*=.60;' : ''}gl_FragColor=vec4(sqrt(clamp(outgoingLight,0.,1.)),1.);gPart=vec4(pp,0.,0.,1.);}`;
/* la même matière, pour peindre à plat : elle partage tous les réglages de la vraie */
const JUM = new WeakMap();
export function jumeau(m) {
  let t = JUM.get(m);
  if (!t && m.userData.o) {
    t = mat({ ...m.userData.o, c: '#ffffff' });
    t.color = m.color;
    Object.assign(t.userData.U, m.userData.U);
    t.userData.B = m.userData.B;
    t.alphaToCoverage = false;
    t.blending = T.NoBlending;
    t.side = T.DoubleSide;
    JUM.set(m, t);
  }
  return t;
}
export function mat(o) {
  const cl = o.cl || 'tissu',
    m = new T.MeshBasicMaterial({
      color: o.c || '#ffffff',
      side: o.side || (cl === 'peau' ? T.DoubleSide : T.FrontSide),
      transparent: !!o.trans,
      depthWrite: !o.trans,
    });
  m.toneMapped = false;
  if (o.trans) {
    m.polygonOffset = true;
    m.polygonOffsetFactor = -2;
    m.polygonOffsetUnits = -2;
  }
  const t = TEINTES[cl] || TEINTES.neutre,
    U = {
      uS: { value: S[cl] || S.tissu },
      uK0: { value: lin(t[0]) },
      uK1: { value: lin(t[1]) },
      uK2: { value: lin(t[2]) },
      uExp: { value: o.g ?? 1 },
      uBr: { value: new T.Vector3(o.br ?? 0, o.brn ?? 24, o.lis ?? 0) },
      uBrC: { value: lin(o.brC || '#ffffff') },
      uCle: { value: CLE },
      uPlat: { value: o.plat ?? 0 },
      uDes: { value: o.des ?? 0 },
    };
  if (cl === 'peau' || o.deux === 'peau')
    Object.assign(U, {
      uLA: { value: IM.clair },
      uLB: { value: IM.fonce },
      uPt: { value: IM.peint },
      uOm: { value: IM.ombre },
      uNA: { value: IM.nezA },
      uNB: { value: IM.nezB },
      uOr: { value: IM.ore },
      uOre: ORE.t,
      uOreA: ORE.a,
      uTon: TON,
    });
  if (cl === 'cheveux' || o.deux === 'cheveux')
    Object.assign(U, { uChD: { value: IM.chevD }, uChR: { value: IM.chevR }, uCh: { value: new T.Vector2(0.25, 1) } });
  if (o.deux) {
    const t2 = TEINTES[o.deux];
    Object.assign(U, {
      uSb: { value: S[o.deux] },
      uK0b: { value: lin(t2[0]) },
      uK1b: { value: lin(t2[1]) },
      uK2b: { value: lin(t2[2]) },
      uExpb: { value: 1 },
      uDesb: { value: 0 },
    });
  }
  m.userData.U = U;
  m.userData.o = o;
  m.customProgramCacheKey = () =>
    'av3' +
    (globalThis.VUE || '') +
    (o.cle || '') +
    (o.frag || '') +
    (o.vtx || '') +
    (o.fin || '') +
    (o.norm || '') +
    (o.fv || '') +
    (o.side || '') +
    (cl === 'peau') +
    (cl === 'cheveux' || o.deux === 'cheveux' ? 'C' : '') +
    (o.visage ? 'V' : '') +
    (o.piece ? 'P' : '');
  m.onBeforeCompile = (s) => {
    const cu = globalThis.VUE === 'C';
    Object.assign(s.uniforms, U, o.u || {}, cu ? { uCuT: CUIT.t, uCuX: CUIT.px } : {});
    s.vertexShader = s.vertexShader
      .replace(
        '#include <common>',
        '#include <common>\n' +
          (cu ? 'uniform float uCuT,uCuX;varying float vCuA;varying vec3 vCuP;' + uvG : '') +
          'attribute vec3 oc;centroid varying vec3 vOc,vRest,vN,vVue;' +
          (cl === 'peau' && o.visage
            ? o.piece
              ? 'varying float vAv;'
              : 'varying float vAv;varying vec2 vZo;varying vec3 vOre,vAx,vAy;' + 'attribute vec3 aOre;'
            : '') +
          (o.vtx0 || ''),
      )
      .replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\nvOc=oc;vRest=position;' +
          (cl === 'peau' && o.visage
            ? 'vAv=normal.z;' +
              (o.piece
                ? ''
                : 'vOre=aOre;\n#ifdef USE_SKINNING\n{mat3 mo=normalMatrix*mat3(skinMatrix);vAx=normalize(mo[0]);vAy=normalize(mo[1]);}\n#else\nvAx=vec3(0.);vAy=vec3(0.);\n#endif\n')
            : '') +
          (o.vtx || ''),
      )
      .replace(
        '#include <project_vertex>',
        `#include <project_vertex>
      vVue=-mvPosition.xyz;
      #if defined(USE_ENVMAP)||defined(USE_SKINNING)
       vN=transformedNormal;
      #else
       vN=normalMatrix*normal;
      #endif
      ${cu ? cuireV(o.poil) : o.fv || ''}`,
      );
    s.fragmentShader = s.fragmentShader
      .replace(
        '#include <common>',
        '#include <common>\n' +
          (cu
            ? '#define CUIRE\nlayout(location=1) out highp vec4 gPart;varying float vCuA;varying vec3 vCuP;uniform float uCuT;' +
              uvG +
              'float hasard1(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}'
            : '') +
          'centroid varying vec3 vOc,vRest,vN,vVue;' +
          (cl === 'peau' && o.visage
            ? o.piece
              ? 'varying float vAv;'
              : 'varying float vAv;varying vec2 vZo;varying vec3 vOre,vAx,vAy;'
            : '') +
          'uniform vec3 uS[9],uK0,uK1,uK2,uBr,uBrC,uCle;uniform float uExp,uPlat,uDes;' +
          (o.deux
            ? 'uniform vec3 uSb[9],uK0b,uK1b,uK2b;uniform float uExpb,uDesb;vec3 coul2=vec3(0.);float part2=0.,mt2=1.;'
            : '') +
          (cl === 'peau' || o.deux === 'peau' || cl === 'cheveux' ? lit0 : '') +
          (cl === 'peau' || o.deux === 'peau' ? PEAU0 : '') +
          (cl === 'cheveux' || o.deux === 'cheveux' ? CHEV0 : '') +
          (o.frag0 || ''),
      )
      .replace('#include <color_fragment>', '#include <color_fragment>\nfloat brille=1.;' + (o.frag || ''))
      .replace(
        '#include <opaque_fragment>',
        `{vec3 N=normalize(vN);${o.side === T.DoubleSide && !o.piece ? 'if(!gl_FrontFacing)N=-N;' : ''}vec3 E=normalize(vVue);${o.norm || ''}
       ${lumiere(cl, cl === 'peau' && o.visage ? (o.piece ? 'VP' : 'V') : '', o)}outgoingLight=diffuseColor.rgb*L+refl;${o.deux ? `if(part2>0.){${lumiere(o.deux, 'b').replace('clamp(vOc,0.,1.)', o.ocP || 'clamp(vOc,0.,1.)')}outgoingLight=mix(outgoingLight,coul2*L+refl*mt2,part2);}` : ''}
       ${cu ? `outgoingLight=diffuseColor.rgb*L;${o.deux ? 'if(part2>0.)outgoingLight=mix(outgoingLight,coul2*L,part2);' : ''}` : ''}float sp=pow(max(dot(N,normalize(uCle+E)),0.),uBr.y)*uBr.x*a.x*a.z*brille;if(${cu ? 'false' : 'true'})outgoingLight+=uBrC*sp;
       float fr=pow(1.-clamp(dot(N,E),0.,1.),3.);if(${cu ? 'false' : 'true'})outgoingLight+=uBrC*uBr.z*fr*a.x*smoothstep(-.4,.6,N.y+N.x*.4);${mesure(cl, cl === 'peau' && o.visage && !o.piece)}}
      ${o.fin || ''}
      ${cu ? cuireF(cl, o) : '#include <opaque_fragment>'}`,
      );
  };
  return m;
}
/* la carte de l'oreille vue de côté */
export const ORE = { t: { value: img(new Uint8Array([128, 128, 128, 255]), 1, 1) }, a: { value: 0 } };
export function carteOreille(q) {
  if (!q) return;
  ORE.t.value = img(q.d, q.w, q.h);
  ORE.a.value = 1;
}
/* pose oc sur une forme faite à la volée */
export function ocle(g) {
  if (!g.attributes.oc) {
    const n = g.attributes.position.count,
      a = g.attributes.ao,
      o = new Float32Array(n * 3).fill(1);
    if (a) for (let i = 0; i < n; i++) o[i * 3] = a.getX(i);
    g.setAttribute('oc', new T.BufferAttribute(o, 3));
  }
  return g;
}

/* un bord de cheveu couvre une partie du pixel, sans jamais rendre l'image transparente (sinon le fond de la page passe à travers) */
export const couvre = (m) => {
  m.alphaToCoverage = true;
  m.blending = T.CustomBlending;
  m.blendEquation = T.AddEquation;
  m.blendSrc = T.OneFactor;
  m.blendDst = T.ZeroFactor;
  m.blendSrcAlpha = T.OneFactor;
  m.blendDstAlpha = T.OneFactor;
  return m;
};
