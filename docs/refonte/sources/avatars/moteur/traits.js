import * as T from 'three';
import { mat } from './matiere.js';
/* ---------- le relief du visage : profondeur z au point (x,y), lissée */
export function relief(q) {
  const Z = q.z,
    { x0, y0, pas, nx, ny } = q;
  const lu = (i, j) => Z[Math.max(0, Math.min(ny - 1, j)) * nx + Math.max(0, Math.min(nx - 1, i))],
    cr = (a, b, c, d, t) =>
      0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - 3 * c + d - a) * t * t * t);
  const z = (x, y) => {
    const u = (x - x0) / pas,
      v = (y - y0) / pas,
      i = Math.floor(u),
      j = Math.floor(v),
      s = u - i,
      t = v - j,
      L = [];
    for (let k = -1; k < 3; k++) L.push(cr(lu(i - 1, j + k), lu(i, j + k), lu(i + 1, j + k), lu(i + 2, j + k), s));
    return cr(...L, t);
  };
  const n = (x, y, e = 0.003) =>
    new T.Vector3(-(z(x + e, y) - z(x - e, y)) / (2 * e), -(z(x, y + e) - z(x, y - e)) / (2 * e), 1).normalize();
  return { z, n };
}
import { ss, g2, transforme } from './forme.js';
export * from './forme.js';
export function appliqueForme(geo, D) {
  const p = geo.attributes.position,
    n = geo.attributes.normal;
  if (!geo.userData.p0) {
    geo.userData.p0 = p.array.slice();
    geo.userData.n0 = n.array.slice();
  }
  const P = geo.userData.p0,
    N = geo.userData.n0;
  if (!D) {
    p.array.set(P);
    n.array.set(N);
  } else transforme(P, N, D, p.array, n.array);
  p.needsUpdate = n.needsUpdate = true;
  geo.computeBoundingSphere();
}
/* ---------- outils de surface */
let DT = 1;
export const finesse = (v) => {
  DT = v;
};
const fin_ = (n, m) => Math.max(m, Math.round(n * DT));
export function nappe(nu, nv, f, o = {}) {
  if (!o.brut) {
    nu = fin_(nu, 6);
    nv = fin_(nv, 5);
  }
  const P = [],
    U = [],
    I = [],
    A = [];
  for (let j = 0; j <= nv; j++)
    for (let i = 0; i <= nu; i++) {
      const q = f(i / nu, j / nv);
      P.push(q[0], q[1], q[2]);
      U.push(q[3] ?? i / nu, q[4] ?? j / nv);
      A.push(q[5] ?? 1);
    }
  for (let j = 0; j < nv; j++)
    for (let i = 0; i < nu; i++) {
      const a = j * (nu + 1) + i,
        b = a + 1,
        c = a + nu + 1,
        d = c + 1;
      o.inv ? I.push(a, c, b, b, c, d) : I.push(a, b, c, b, d, c);
    }
  const g = new T.BufferGeometry();
  g.setAttribute('position', new T.Float32BufferAttribute(P, 3));
  g.setAttribute('uv', new T.Float32BufferAttribute(U, 2));
  g.setAttribute('ao', new T.Float32BufferAttribute(A, 1));
  g.setIndex(I);
  g.computeVertexNormals();
  if (o.ferme) {
    const n = g.attributes.normal;
    for (let j = 0; j <= nv; j++) {
      const a = j * (nu + 1),
        b = a + nu;
      const v = new T.Vector3(n.getX(a) + n.getX(b), n.getY(a) + n.getY(b), n.getZ(a) + n.getZ(b)).normalize();
      n.setXYZ(a, v.x, v.y, v.z);
      n.setXYZ(b, v.x, v.y, v.z);
    }
  }
  if (o.boucle) {
    const n = g.attributes.normal,
      k = nv * (nu + 1);
    for (let i = 0; i <= nu; i++) {
      const v = new T.Vector3(
        n.getX(i) + n.getX(k + i),
        n.getY(i) + n.getY(k + i),
        n.getZ(i) + n.getZ(k + i),
      ).normalize();
      n.setXYZ(i, v.x, v.y, v.z);
      n.setXYZ(k + i, v.x, v.y, v.z);
    }
  }
  return g;
}
export function tube(P, r, o = {}) {
  /* un fil qui suit des points ; r nombre ou fonction du trajet */ const c = new T.CatmullRomCurve3(
      P.map((p) => new T.Vector3(...p)),
      !!o.boucle,
      'centripetal',
    ),
    n = fin_(o.n || 48, 8),
    m = fin_(o.m || 10, 5),
    F = c.computeFrenetFrames(n, !!o.boucle);
  return nappe(
    m,
    n,
    (u, t) => {
      const i = Math.min(n, Math.round(t * n)),
        p = c.getPointAt(o.boucle ? t % 1 : t),
        a = u * Math.PI * 2,
        R = typeof r === 'function' ? r(t) : r;
      let k = R;
      if (!o.boucle) {
        const e = o.bout ?? 0.04,
          q = Math.min(t, 1 - t);
        if (q < e) k = R * Math.sqrt(Math.max(0, 1 - (1 - q / e) ** 2));
      }
      const N = F.normals[i],
        B = F.binormals[i];
      return [
        p.x + (N.x * Math.cos(a) + B.x * Math.sin(a)) * k,
        p.y + (N.y * Math.cos(a) + B.y * Math.sin(a)) * k,
        p.z + (N.z * Math.cos(a) + B.z * Math.sin(a)) * k,
      ];
    },
    { ferme: 1, inv: o.inv, boucle: o.boucle, brut: 1 },
  );
}
/* ---------- les yeux : dessinés par formule sur une petite calotte posée sur la peau, donc nets à toute taille */
/* w demi-largeur, hu/hl ouverture haut/bas, oy hauteur, pu/pl rondeur, ki/ke/kb épaules (nez, tempe, bas), inc pente, cil trait du haut */
export const YEUX = {
  amande: {
    w: 0.0247,
    hu: 0.015,
    hl: 0.018,
    oy: 0.002,
    pu: 2.15,
    pl: 2.15,
    ki: 0.62,
    ke: 0.7,
    kb: 0.48,
    inc: 0.02,
    cil: 0.0027,
  },
  ronds: {
    w: 0.0232,
    hu: 0.0174,
    hl: 0.02,
    oy: 0.0018,
    pu: 2.15,
    pl: 2.15,
    ki: 0.56,
    ke: 0.58,
    kb: 0.5,
    inc: 0.0,
    cil: 0.0027,
  },
  grands: {
    w: 0.0264,
    hu: 0.0182,
    hl: 0.0211,
    oy: 0.0024,
    pu: 2.15,
    pl: 2.15,
    ki: 0.6,
    ke: 0.66,
    kb: 0.52,
    inc: 0.02,
    cil: 0.0029,
  },
  rieurs: {
    w: 0.0246,
    hu: 0.014,
    hl: 0.0095,
    oy: 0.0024,
    pu: 2.1,
    pl: 2.0,
    ki: 0.6,
    ke: 0.64,
    kb: 0.6,
    inc: 0.0,
    cil: 0.003,
  },
  doux: {
    w: 0.0244,
    hu: 0.0146,
    hl: 0.0175,
    oy: 0.002,
    pu: 2.2,
    pl: 2.15,
    ki: 0.54,
    ke: 0.8,
    kb: 0.54,
    inc: -0.11,
    cil: 0.0027,
  },
  vifs: {
    w: 0.0252,
    hu: 0.0132,
    hl: 0.0153,
    oy: 0.0016,
    pu: 2.1,
    pl: 2.2,
    ki: 0.78,
    ke: 0.64,
    kb: 0.56,
    inc: 0.15,
    cil: 0.0029,
  },
};
const oeilFrag0 = `varying vec2 vPl;varying vec3 vTu,vTv;uniform vec4 uF;uniform vec4 uG;uniform vec3 uIris,uTrait,uPli,uBlanc;uniform vec2 uReg;uniform float uOuv,uCote,uRi,uAile;`;
const oeilFrag = `
 float ci=cos(uG.x),si=sin(uG.x);vec2 p=vec2(ci*vPl.x+si*vPl.y,-si*vPl.x+ci*vPl.y);
 float x=p.x/uF.x,ax=min(abs(x),1.),kr=mix(.66,.80,step(0.,x)),hO=uF.y*pow(1.-pow(ax,uG.y),kr),bO=-uF.z*pow(1.-pow(ax,uG.z),kr),haut=mix(bO+.0006,hO,uOuv),bas=bO;
 float px=max(fwidth(vPl.x),fwidth(vPl.y)),aa=px*.75+1e-6,fl=aa+.00035;/* bords un peu fondus, comme un rendu */
 float inB=smoothstep(-aa,aa,haut-p.y)*smoothstep(-aa,aa,p.y-bas)*step(abs(x),1.);
 vec2 g=vec2(uReg.x*uCote,uReg.y);vec2 q=p-g-vec2(0.,.0008);vec2 qi=vec2(q.x*1.115,q.y);float d=length(qi);
 float ir=smoothstep(fl,-fl,d-uRi),pu=smoothstep(.0016+aa,-.0010-aa,length(vec2(q.x*1.16,q.y-.0006))-uRi*.63),bord=smoothstep(uRi*.80,uRi*1.0,d);
 float omb=smoothstep(.0002,.0100,haut-p.y);
 vec3 blanc=uBlanc*mix(vec3(.66,.60,.60),vec3(1.),omb)*mix(vec3(.86,.80,.79),vec3(1.),smoothstep(1.,.62,ax));
 vec3 iris=uIris*mix(.86,1.22,smoothstep(.5,-1.,q.y/uRi));iris=mix(iris,uIris*.42,bord*.75);iris*=mix(.62,1.,omb);
 vec3 oeil=mix(blanc,iris,ir);oeil=mix(oeil,vec3(.0085,.0060,.0055),pu*ir);
 vec2 r1=vec2(q.x*uCote,q.y)-vec2(.0064,.0068);float re=smoothstep(aa,-aa,length(r1*vec2(1.06,1.))-.0031);
 /* le trait des cils : fin, un peu plus épais au milieu et vers l'extérieur */
 float xe=x,ae=abs(xe),hE=ae<1.?mix(-uF.z*pow(1.-pow(ae,uG.z),kr)+.0006,uF.y*pow(1.-pow(ae,uG.y),kr),uOuv):0.;
 float ep=uG.w*smoothstep(1.035,.80,xe)*smoothstep(-1.02,-.35,xe)*mix(.72,1.,smoothstep(-.5,.35,xe));
 float cils=smoothstep(-aa,aa,p.y-hE+.0010*uOuv+.0004)*smoothstep(-aa,aa,hE+ep*.70-p.y)*smoothstep(.0001,.0007,ep);
 if(uAile>0.){vec2 a0=vec2(uF.x*.80,mix(-uF.z*pow(1.-pow(.80,uG.z),.80),uF.y*pow(1.-pow(.80,uG.y),.80),uOuv)+uG.w*.25),b0=vec2(uF.x*1.02+.0056*uAile,mix(-.004,uF.y*.44+.0018*uAile,uOuv)),u0=b0-a0;float t0=clamp(dot(p-a0,u0)/dot(u0,u0),0.,1.);vec2 c0=a0+u0*t0;c0.y-=.0022*t0*(1.-t0)*2.;cils=max(cils,smoothstep(aa,-aa,length(p-c0)-mix(uG.w*.42,.00025,t0)));}
 float basL=smoothstep(.0008+aa,.0001,abs(p.y-bas-.0002))*step(ax,.985)*.30*smoothstep(-1.,.3,x)*uOuv;
 float creux=p.y>haut?(1.-smoothstep(0.,.0085,p.y-haut-ep*.6))*(1.-smoothstep(.55,1.08,ae))*.20*uOuv:p.y<bas?(1.-smoothstep(0.,.0060,bas-p.y))*(1.-smoothstep(.6,1.05,ae))*.10:0.;
 vec3 co=uPli;float al=creux*(1.-inB);
 co=mix(co,oeil,inB);al=max(al,inB);co=mix(co,uTrait,basL);al=max(al,basL);co=mix(co,uTrait,cils);al=max(al,cils);
 float eclat=re*inB*(1.-cils);co=mix(co,vec3(.93,.90,.84),eclat);
 if(al<.004)discard;diffuseColor=vec4(co,al);float dansOeil=inB*(1.-cils);`;
export function oeil(R, o) {
  /* o.cote ±1, o.ecart, o.y */ const s = o.cote,
    cx = o.ecart,
    cy = o.y || 0,
    f0 = YEUX[o.forme] || YEUX.amande,
    k0 = o.t || 1,
    f = { ...f0, w: f0.w * k0, hu: f0.hu * k0, hl: f0.hl * k0 },
    W = 0.04,
    H = 0.031;
  const g = nappe(
    26,
    20,
    (a, b) => {
      const u = (a * 2 - 1) * W,
        v = (b * 2 - 1) * H,
        x = s * (cx + u),
        y = cy + v,
        k = Math.max(0, 1 - (u / f.w) ** 2 - (v / (f.hu + 0.001)) ** 2);
      const n = R.n(x, y);
      const e = 0.0012 + 0.003 * Math.pow(k, 0.8);
      return [x + n.x * e, y + n.y * e, R.z(x, y) + n.z * e, u, v];
    },
    { inv: s < 0 },
  );
  const u = {
    uF: { value: new T.Vector4(f.w, f.hu, f.hl, 0) },
    uG: { value: new T.Vector4(f.inc, f.pu, f.pl, f.cil * (o.cils ?? 1)) },
    uIris: { value: new T.Color(o.iris || '#6a4130') },
    uTrait: { value: new T.Color(o.trait || '#1a100d') },
    uPli: { value: new T.Color(o.pli || '#8a4326') },
    uReg: { value: new T.Vector2(0, 0) },
    uOuv: { value: 1 },
    uCote: { value: s },
    uRi: { value: (o.ri || 0.016) * (1 + (k0 - 1) * 0.85) },
    uAile: { value: o.aile || 0 },
    uBlanc: { value: new T.Color(o.blanc || '#f4e9e1') },
  };
  const m = new T.Mesh(
    g,
    mat({
      c: '#ffffff',
      cl: 'neutre',
      g: 0.8,
      trans: 1,
      cle: 'oeil',
      u,
      vtx0: 'varying vec2 vPl;varying vec3 vTu,vTv;uniform float uCote;',
      vtx: 'vPl=uv;vTu=normalize(normalMatrix*vec3(uCote,0.,0.));vTv=normalize(normalMatrix*vec3(0.,1.,0.));',
      frag0: oeilFrag0,
      frag: oeilFrag,
      norm: 'N=normalize(N+dansOeil*(vTu*clamp(x,-1.,1.)*.42+vTv*clamp(p.y/uF.y,-1.,1.)*.36));',
    }),
  );
  m.userData.u = u;
  m.renderOrder = 2;
  return m;
}
/* ---------- la bouche : un sillon, ou un sourire ouvert, par formule elle aussi */
export const BOUCHES = {
  sourire: { w: 0.0415, c: 0.013, o: 0, e: 0.00085, a: 0.0008 },
  franc: { w: 0.0415, c: 0.015, o: 0.0215, e: 0.0009, a: 0 },
  neutre: { w: 0.033, c: 0.0026, o: 0, e: 0.00085, a: 0 },
  malin: { w: 0.0375, c: 0.009, o: 0, e: 0.00085, a: 0.005 },
  serieux: { w: 0.0345, c: -0.005, o: 0, e: 0.00085, a: 0 },
};
const bouFrag0 = `varying vec2 vPl;uniform vec4 uB;uniform vec2 uB2;uniform vec3 uLev,uLip;uniform vec2 uLh;`;
const bouFrag = `
 vec2 p=vPl;float w=uB.x,x=clamp(p.x/w,-1.,1.),aa=max(fwidth(p.x),fwidth(p.y))*.8+1e-6;
 float y0=uB.y*(x*x-.42)+uB2.x*x,dy=(uB.y*2.*x+uB2.x)/w,dx=max(abs(p.x)-w,0.);
 float vb=uB.z*pow(max(1.-x*x,0.),.62);/* de combien elle s'ouvre */
 float sg=p.y-y0,d=length(vec2(sg/sqrt(1.+dy*dy),dx)),ep=uB.w*mix(1.,1.55,smoothstep(.72,1.,abs(x)));
 float trait=smoothstep(aa,-aa,d-ep);
 float dedans=smoothstep(-aa,aa,-sg)*smoothstep(-aa,aa,sg+vb)*step(abs(p.x),w)*step(.0001,uB.z);
 vec3 som=vec3(.085,.012,.010);vec3 int_=mix(som,vec3(.50,.10,.085),smoothstep(.0,.0075,-(sg+vb)+.0105)*smoothstep(1.,.3,abs(x)));
 float dents=smoothstep(-aa,aa,sg+min(vb*.62,.0098)+.0010*cos(p.x*420.)*0.)*dedans;vec3 blanc=vec3(.90,.86,.82)*mix(.62,1.,smoothstep(1.,.45,abs(x)))*mix(.72,1.,smoothstep(0.,.004,-sg));
 float sep=smoothstep(.00045+aa,.0001,abs(fract(p.x/.0092+.5)-.5)*.0092)*.16;blanc*=1.-sep;
 vec3 ligne=mix(uLev*.95,uLev*.34,smoothstep(.35,.98,abs(x)));
 float lb=smoothstep(aa,-aa,abs(sg+vb)-.0016)*step(abs(p.x),w)*step(.0001,uB.z);
 float ombre=smoothstep(.0085,0.,abs(sg+vb+.0105))*smoothstep(1.05,.35,abs(p.x)/w)*.17;
 float coin=smoothstep(.0080,.0,length(vec2(abs(p.x)-w-.0012,p.y-(uB.y*.58+uB2.x*sign(p.x)))))*.22;
 vec3 co=uLev*1.4;float al=max(ombre*(1.-step(.0001,uLh.x)),coin);float xl=clamp(p.x/(w*.97),-1.,1.),kl=1.-xl*xl,hs=uLh.x*pow(kl,.85)*(1.-.24*exp(-xl*xl/.030)),hb=uLh.y*pow(kl,.62);float lv=uLh.x>0.?smoothstep(-.0007-aa,.0007+aa,hs-sg)*smoothstep(-.0009-aa,.0009+aa,sg+vb+hb)*smoothstep(1.02,.94,abs(p.x/w)):0.;float gon=sg>-vb*.5?clamp(sg/max(hs,.0008),0.,1.):-clamp((-sg-vb)/max(hb,.0008),0.,1.);
 vec3 lc=uLip*(gon<0.?mix(1.10,.80,smoothstep(-.35,-1.,gon)):mix(.80,.98,gon));lc=mix(lc,vec3(1.,.90,.86),.20*exp(-pow((gon+.42)/.20,2.))*smoothstep(.62,.0,abs(xl))*step(gon,0.));co=mix(co,lc,lv);al=max(al,lv*.88);co=mix(co,mix(int_,blanc,dents),dedans);al=max(al,dedans);co=mix(co,uLev*.8,lb);al=max(al,lb);co=mix(co,ligne,trait);al=max(al,trait);
 if(al<.004)discard;diffuseColor=vec4(co,al);`;
export function bouche(R, o) {
  const f = BOUCHES[o.forme] || BOUCHES.sourire,
    cy = o.y ?? -0.0812,
    W = 0.052,
    H = 0.034;
  const g = nappe(28, 18, (a, b) => {
    const u = (a * 2 - 1) * W,
      v = (b * 2 - 1) * H - 0.004,
      x = u,
      y = cy + v,
      n = R.n(x, y),
      e = 0.001;
    return [x + n.x * e, y + n.y * e, R.z(x, y) + n.z * e, u, v];
  });
  const u = {
    uB: { value: new T.Vector4(f.w, f.c, f.o, f.e) },
    uB2: { value: new T.Vector2(f.a, 0) },
    uLev: { value: new T.Color(o.levre || '#7c2f1c') },
    uLip: { value: new T.Color(o.lip || '#b5553f') },
    uLh: { value: new T.Vector2(...(o.lh || [0, 0])) },
  };
  const m = new T.Mesh(
    g,
    mat({
      c: '#ffffff',
      cl: 'neutre',
      g: 0.8,
      trans: 1,
      cle: 'bouche',
      u,
      vtx0: 'varying vec2 vPl;',
      vtx: 'vPl=uv;',
      frag0: bouFrag0,
      frag: bouFrag,
    }),
  );
  m.userData.u = u;
  m.renderOrder = 2;
  return m;
}
/* ---------- les sourcils : un vrai volume posé sur le front */
/* sourcils, en millimètres sur le visage : début, fin, milieu [x,y], demi-épaisseur [x,h], volume, arrondis des deux bouts */
export const SOURCILS = {
  epais: {
    x0: 17.7,
    x1: 85.5,
    c: [
      [17.7, 43.7],
      [26.2, 44.95],
      [34.7, 45.85],
      [43.1, 46.8],
      [51.6, 46.85],
      [60.1, 46.3],
      [68.6, 44.6],
      [77.0, 38.8],
      [85.5, 29.7],
    ],
    h: [
      [19.1, 8.5],
      [25.8, 10.1],
      [36.0, 10.2],
      [46.2, 9.9],
      [56.3, 9.9],
      [66.5, 9.5],
      [76.0, 7.5],
      [84.1, 4.6],
    ],
    d: 4.6,
    a: 7.1,
    b: 4.9,
  } /* calé sur les deux sourcils du dessin */,
  fins: {
    x0: 19.5,
    x1: 90,
    c: [
      [19.5, 37.8],
      [24, 38.2],
      [30, 39.1],
      [40, 41.0],
      [48, 42.4],
      [56, 43.3],
      [62, 43.6],
      [68, 43.2],
      [73, 41.9],
      [78, 39.3],
      [82, 36.4],
      [86, 33.0],
      [90, 29.4],
    ],
    h: [
      [19.5, 6.5],
      [28, 7.2],
      [40, 7.2],
      [56, 7.1],
      [66, 6.6],
      [73, 5.6],
      [80, 4.1],
      [86, 2.3],
      [90, 0.8],
    ],
    d: 3.4,
    a: 4.6,
    b: 2.0,
  },
  droits: {
    x0: 17,
    x1: 86,
    c: [
      [17, 43.4],
      [30, 44.2],
      [50, 44.6],
      [66, 43.8],
      [78, 41.9],
      [86, 39.9],
    ],
    h: [
      [17, 8.4],
      [30, 8.7],
      [55, 8.3],
      [72, 7.2],
      [86, 5.8],
    ],
    d: 4.4,
    a: 5.2,
    b: 5.6,
  },
  arques: {
    x0: 18.5,
    x1: 88,
    c: [
      [18.5, 37.6],
      [26, 40.4],
      [36, 44.6],
      [46, 48.2],
      [55, 50.1],
      [62, 49.9],
      [69, 47.6],
      [75, 43.8],
      [81, 38.6],
      [88, 31.4],
    ],
    h: [
      [18.5, 7.0],
      [30, 7.9],
      [45, 7.9],
      [58, 7.4],
      [68, 6.5],
      [77, 5.0],
      [88, 2.0],
    ],
    d: 4.0,
    a: 5.0,
    b: 3.4,
  },
  fournis: {
    x0: 13.5,
    x1: 88.5,
    c: [
      [13.5, 43.0],
      [22, 44.4],
      [34, 46.0],
      [46, 46.9],
      [56, 46.9],
      [65, 45.6],
      [73, 43.0],
      [80, 39.0],
      [85, 35.0],
      [88.5, 31.8],
    ],
    h: [
      [13.5, 11.0],
      [26, 12.2],
      [46, 12.3],
      [62, 11.6],
      [73, 10.4],
      [82, 8.8],
      [88.5, 7.4],
    ],
    d: 6.4,
    a: 6.5,
    b: 7.5,
  },
};
export function sourcil(R, o) {
  const f = SOURCILS[o.forme] || SOURCILS.epais,
    s = o.cote,
    cx = o.ecart + 0.0045,
    cy = (o.y || 0) + 0.041 + (o.lever || 0),
    cap = (q, L, p) => (q >= L ? 1 : Math.pow(Math.max(0, 1 - Math.pow(1 - q / L, p)), 1 / p));
  return nappe(
    20,
    44,
    (a, t0) => {
      const t = 0.5 - 0.5 * Math.cos(t0 * Math.PI),
        u = (t * 2 - 1) * f.l;
      /* 0 dedans, 1 dehors */ const k = Math.max(0, (t - 0.42) / 0.58),
        yc =
          cy +
          f.arc * (1 - Math.pow(Math.abs(t - 0.45) / 0.55, 2)) +
          f.arc * 0.0 -
          f.chute * k * k +
          u * (f.inc + (o.fronce || 0));
      const bout = cap(t, ((0.115 * f.h) / 0.0088) * 0.9, 2.6) * cap(1 - t, 0.075, 2.1),
        am = 1 - (1 - f.fin) * Math.pow(k, 1.45),
        h = f.h * am * bout,
        d = f.d * Math.pow(bout, 0.7) * (0.55 + 0.45 * am);
      const an = a * Math.PI * 2,
        c = Math.cos(an),
        n_ = Math.sin(an),
        pw = 0.66,
        X = Math.sign(c) * Math.pow(Math.abs(c), pw) * h,
        Zz = Math.sign(n_) * Math.pow(Math.abs(n_), pw) * d;
      const pente = (-2 * f.chute * k) / 0.58 / (2 * f.l),
        co = 1 / Math.hypot(1, pente),
        x = s * (cx + u - X * pente * co),
        y = yc + X * co,
        n = R.n(x, y, 0.004),
        b = 0.0002;
      return [x + n.x * (Zz + b), y + n.y * (Zz + b), R.z(x, y) + n.z * (Zz + b), a, t0];
    },
    { ferme: 1, inv: s < 0 },
  );
}
/* ---------- les lunettes : fil rond, écaille carrée, aviateur, sport */
export const LUNETTES = {
  rondes: { r: 0.0375, n: 2, w: 1, h: 1, t: 0.0026 },
  carrees: { r: 0.0375, n: 4.2, w: 1.04, h: 0.84, t: 0.004 },
  aviateur: { r: 0.0385, n: 2.5, w: 1.06, h: 0.98, t: 0.0018, goutte: 0.22 },
  ecaille: { r: 0.0375, n: 3, w: 1.05, h: 0.9, t: 0.005 },
  sport: { r: 0.039, n: 3.2, w: 1.16, h: 0.62, t: 0.0032 },
  soleil: { r: 0.038, n: 2.9, w: 1.06, h: 0.88, t: 0.0046 },
};
/* par où passe une branche, de la charnière à l'oreille */
export const CHEMIN = [
  [0.104, 0.017, 0.08],
  [0.108, 0.017, 0.062],
  [0.113, 0.0168, 0.044],
  [0.1155, 0.0185, 0.026],
  [0.1175, 0.02, 0.008],
  [0.1185, 0.019, -0.012],
  [0.1175, 0.015, -0.03],
  [0.114, -0.004, -0.05],
];
export function lunettes(R, o) {
  const f = LUNETTES[o.forme];
  if (!f) return null;
  const G = [],
    co = o.cote || 0,
    W = o.F || ((x, y, z) => [x, y, z]),
    c0 = W(o.ecart + 0.0012, (o.y || 0) - 0.003, 0.125),
    ec = c0[0],
    cy = c0[1];
  let zf = 0;
  for (let i = 0; i < 40; i++) {
    const a = (i / 40) * Math.PI * 2,
      x = Math.max(0.012, ec + Math.cos(a) * f.r * f.w),
      y = cy + Math.sin(a) * f.r * f.h;
    zf = Math.max(
      zf,
      W(x, y, R.z(x, y))[2] + Math.pow(Math.max(0, Math.cos(a) * f.r * f.w - 0.018) / 0.075, 2) * 0.0135,
    );
  }
  zf += 0.006 + f.t + 0.0025;
  const lent = (s, a) => {
    const c = Math.cos(a),
      n = Math.sin(a),
      e = 2 / f.n;
    let x = Math.sign(c) * Math.pow(Math.abs(c), e) * f.r * f.w,
      y = Math.sign(n) * Math.pow(Math.abs(n), e) * f.r * f.h;
    if (f.goutte && y < 0) x *= 1 + f.goutte * 0.45 * (y / f.r) * (x < 0 ? 1.1 : 0.25);
    const X = ec + x;
    return [s * X, cy + y, zf - 0.006 - Math.pow(Math.max(0, X - 0.018) / 0.075, 2) * 0.0135];
  };
  /* la branche longe la tempe et les pattes de cheveux, toujours juste devant ; sous des cheveux longs, elle passe dessous */ const e0 =
      lent(1, 0.28),
    /* les deux premiers points rejoignent la charnière */
    chemin = CHEMIN.map(([x, y, z], i) => [x, i < 2 ? e0[1] + (y - e0[1]) * [0.35, 0.62][i] : y, z]);
  const eps = (s) => {
    const q = chemin.map(([b, y, z]) => {
      let m = b;
      if (o.dehors) m = Math.max(m, o.dehors(s, y, z) + f.t + 0.0006);
      return m - b;
    });
    q[7] = Math.min(q[7], 0.004);
    const mx = Math.max(...q);
    if (mx > 0.026) return q.map(() => 0);
    const r = q.map((v, i) => (i < 7 ? Math.max(v, ((q[i - 1] ?? 0) + v + (q[i + 1] ?? v)) / 3) : v));
    return r;
  };
  for (const s of [1, -1]) {
    const L = [],
      br = (x, y, z) => {
        const q = W(x, y, z);
        return [s * q[0], q[1], q[2]];
      };
    for (let i = 0; i < 40; i++) L.push(lent(s, (i / 40) * Math.PI * 2));
    G.push(tube(L, f.t, { boucle: 1, n: 72, m: 10 }));
    const e = lent(s, 0.28),
      X = Math.abs(e[0]),
      E_ = eps(s),
      tige = chemin.map(([b, y, z], i) =>
        br(b + E_[i], y, z),
      ); /* branche : charnière, tige, crochet derrière l'oreille */
    G.push(
      tube(
        [[s * (X - 0.001), e[1], e[2]], [s * (X + 0.0075), e[1] + 0.0006, e[2] - 0.005], ...tige],
        (t) => f.t * (t < 0.085 ? 1.35 : 0.9),
        { n: 44, m: 8, bout: 0.02 },
      ),
    );
  }
  const i = lent(1, Math.PI - 0.35),
    j = lent(-1, Math.PI - 0.35);
  G.push(
    tube([i, [i[0] * 0.45, i[1] + 0.0052, i[2] + 0.003], [-i[0] * 0.45, i[1] + 0.0052, i[2] + 0.003], j], f.t * 0.95, {
      n: 20,
      m: 8,
      bout: 0,
    }),
  );
  if (f.goutte) {
    const k = lent(1, Math.PI - 1.1),
      l = lent(-1, Math.PI - 1.1);
    G.push(tube([k, [0, k[1] + 0.001, k[2] + 0.003], l], f.t * 0.9, { n: 16, m: 8, bout: 0 }));
  }
  const verre = [];
  if (o.verre)
    for (const s of [1, -1])
      verre.push(
        nappe(
          24,
          8,
          (a, b) => {
            const q = lent(s, a * Math.PI * 2),
              c = [s * ec, cy, zf - 0.006];
            const k = b;
            return [
              c[0] + (q[0] - c[0]) * k,
              c[1] + (q[1] - c[1]) * k,
              c[2] + 0.0035 * (1 - k * k) + (q[2] - c[2]) * k * k,
            ];
          },
          { inv: s < 0 },
        ),
      );
  return { monture: G, verre };
}
