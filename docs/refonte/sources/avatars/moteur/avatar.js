import * as T from 'three';
import * as Po from './pousseur.js';
import { poilB, sourV0, sourV, bruit, poilV0, poilV, poil0, poilF, poilN, poilS } from './poil.js';
import { mat, ocle, couvre, carteOreille } from './matiere.js';
import * as X from './traits.js';
import * as Br from './brins.js';
import * as Pe from './peinture.js';
import * as Se from './semis.js';
import * as Ba from './bandeau.js';
import { Visage, DECOUPE, formeOeil, MUSCLES, REGL } from './visage.js';
import { monteOs, carrure } from './ossature.js';
import { tenue0, maillotFrag0, maillotFrag, shortFrag, chaussetteFrag } from './tissus.js';
import { mesures, FONDUS, PAS, LEVRES, LARGEURS } from './mesures.js';
import * as Co from './couleurs.js';
/* les touffes de chaque coupe : largeur, longueur (mm), force, irrégularité */
export const TOUFFES = {
  court: [8, 46, 0.45, 1.2, 1, 0.6, 4.5],
  raie: [10, 120, 0.45, 1, 1, 0.55, 4.5],
  arriere: [13, 150, 0.65, 0.8, 1, 0.55, 5],
  rase: [5, 8, 0, 1, 1.7, 0.9, 1.2, 1.3, 0.5, 0.5],
  tresCourt: [6, 11, 0.75, 1, 1.3, 0.7, 2, 1.1, 0.2, 0.1],
  brosse: [7, 12, 0.9, 1, 1.2, 0.7, 2, 1.1, 0.12, 0.1],
  crop: [9, 55, 0.7, 1.2, 1, 0.6, 4],
  ondule: [25, 120, 0.75, 0.9, 1, 0.55, 2.4],
  quiff: [15, 95, 0.8, 1, 1, 0.55, 5],
  undercut: [13, 140, 0.7, 0.8, 1, 0.55, 2],
  waves: [6, 9, 0, 1, 1.7, 0.7, 1.2, 1.1, 0.4, 0.4],
  afroCourt: [5, 5, 0, 1, 1.4, 1.7, 2.5, 1.5, 0.9, 0.9],
  afro: [5, 5, 0, 1, 1.1, 1.8, 3, 1.5, 0.9, 0.9],
  bouclesCourt: [5, 5, 0, 1, 1, 0.8, 1.2, 1.2],
  boucles: [5, 5, 0, 1, 1, 0.8, 1.2, 1.2],
  twists: [5, 5, 0, 1, 1.4, 0.8, 1.4, 1.2],
  tresses: [5, 5, 0, 1, 1.3, 0.8, 0.6, 1.2],
  crete: [11, 40, 0.9, 1, 1, 0.6, 2.5],
  miLong: [20, 130, 0.75, 1, 1, 0.55, 6],
  carre: [17, 190, 0.6, 0.7, 1, 0.55, 2.5],
  long: [19, 190, 0.7, 0.9, 1, 0.55, 7],
  mulet: [12, 75, 0.75, 1.1, 1, 0.55, 5],
  queue: [13, 150, 0.6, 0.8, 1, 0.55, 4],
  chignon: [13, 150, 0.6, 0.8, 1, 0.55, 4],
  locks: [5, 5, 0, 1, 1.3, 0.9, 1.4, 1.2],
};
/* ---------- la peau du visage : rougeurs, crâne rasé, barbe naissante, taches */
const racine = `float racine(vec3 P){float ph=degrees(atan(abs(P.x),P.z+.020));
 float A[13]=float[13](0.,24.,40.,52.,62.,70.,78.,86.,96.,112.,128.,150.,180.);float B[13]=float[13](.112,.110,.098,.072,.040,-.012,-.030,.020,.040,.020,-.040,-.088,-.088);
 float h=B[12];for(int i=0;i<12;i++)if(ph>=A[i]&&ph<A[i+1]){h=mix(B[i],B[i+1],smoothstep(0.,1.,(ph-A[i])/(A[i+1]-A[i])));break;}return P.y-h;}
 float zoneBarbe(vec3 P){float ph=degrees(atan(abs(P.x),P.z+.020));
 float A[9]=float[9](0.,14.,24.,38.,54.,66.,74.,80.,96.);float B[9]=float[9](-.0640,-.0645,-.0740,-.0800,-.0700,-.0500,-.0200,.0100,-.0600);
 float h=B[8];for(int i=0;i<8;i++)if(ph>=A[i]&&ph<A[i+1]){h=mix(B[i],B[i+1],smoothstep(0.,1.,(ph-A[i])/(A[i+1]-A[i])));break;}
 float bs=-.160+.013*smoothstep(12.,34.,ph)+.055*smoothstep(34.,74.,ph);float d=min(h-P.y,(P.y-bs)*.6);d=min(d,(86.-ph)*.0014);vec3 o=(vec3(abs(P.x),P.y,P.z)-vec3(.123,-.0295,-.019))/vec3(.0262,.0505,.0485);d=min(d,(length(o)-1.04)*.028);vec2 m=vec2(P.x/.050,(P.y+.0835)/.0135);float t=(length(m)-1.)*.0135;if(P.z>.05)d=min(d,t);return d;}
 float ha(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.x+p.y)*p.z);}`;
const peauFrag0 =
  racine +
  `float pBar=0.;uniform vec3 uPoilC,uPoilB;uniform vec4 uCrane;uniform vec2 uChaume;uniform vec3 uMarque;uniform float uRose,uDegr;
 float gl(vec3 q){return exp(-dot(q,q));}`;
/* la barbe naissante : la peau elle-même, plus sombre et un peu plus froide */
/* le poil ras dessiné un par un : de petits traits dans le sens de la pousse, jamais plus fins qu'un pixel et demi */
const RAS = `
float trait1(vec2 p,float haut,float w,float dens,float g){float S=w*9.;vec2 c=floor(p/S+g*.37),m=(c+.5-g*.37)*S,d=haut>.5?normalize(m-vec2(-14.,-80.)+1e-3):normalize(vec2(sign(m.x)*.32,-1.)),r=p-m,q=vec2(r.x*d.y-r.y*d.x,dot(r,d))/w;
  float col=floor(q.x),y=q.y/4.2+hq(vec2(col,g)+c*17.)*3.;vec2 k=vec2(col,floor(y))+c*31.+g*7.;float h1=hq(k),h2=hq(k+9.7),fy=fract(y),fx=fract(q.x)-.5-(h1-.5)*.45-(fy-.5)*(h2-.5)*.7;
  return(1.-smoothstep(.14,.38,abs(fx)))*smoothstep(0.,.2,fy)*(1.-smoothstep(.55,1.,fy))*step(h1*.98,dens)*(.5+.5*h2);}
float trait2(vec2 p,float haut,float w,float dens){return max(trait1(p,haut,w,dens,0.),trait1(p,haut,w,dens,1.));}
float traitsRas(vec2 a,vec2 b,float hs,float mm,float dens){float l=log2(clamp(mm*1.5,.36,1.3)/.36),f=fract(l),w=.36*exp2(floor(l)),s=0.;if(hs<.99)s+=(1.-hs)*mix(trait2(a,0.,w,dens),trait2(a,0.,w*2.,dens),f);if(hs>.01)s+=hs*mix(trait2(b,1.,w,dens),trait2(b,1.,w*2.,dens),f);return s;}
`;
const chaume = (v) =>
  `if(uChaume.x>0.){float d=(${v}-.5)*.040,dg=1.-uDegr*smoothstep(-.070,-.020,vRest.y),l=dot(uPoilB,vec3(.3,.6,.1));vec2 qb=vec2(vRest.x+vRest.z*1.1,vRest.y)*1000.;float fb=min(uChaume.x,1.),b=fb*smoothstep(-uChaume.y*.45,uChaume.y,d+(uChaume.x>1.?(vq(qb*.8)-.5)*.0016:0.))*dg;vec3 k=mix(vec3(.33,.275,.33),vec3(.84,.70,.56),smoothstep(.015,.42,l));k=mix(k,uPoilB/max(max(uPoilB.r,uPoilB.g),max(uPoilB.b,1e-3))*max(max(k.r,k.g),k.b),.30);vec3 cl0=diffuseColor.rgb;diffuseColor.rgb*=mix(vec3(1.),k,b);/* sous une vraie barbe, on ne voit plus la peau : seulement l'ombre des poils */if(uChaume.x>1.){pBar=b*b*(uChaume.x-1.);diffuseColor.rgb=mix(diffuseColor.rgb,uPoilB*.42,pBar);}}`;
const peauFrag = `{vec3 P=vRest,M=vec3(abs(P.x),P.yz);float px=max(length(dFdx(P)),length(dFdy(P)))*.7+1e-5;
 if(uMarque.x>0.){float de=step(1.5,uMarque.x);vec2 q=P.xy*mix(165.,205.,de);vec2 c=floor(q);float f=0.;for(int i=-1;i<=1;i++)for(int k=-1;k<=1;k++){vec2 e=c+vec2(i,k);float h=ha(vec3(e,3.));vec2 oo=e+.5+.38*vec2(ha(vec3(e,5.))-.5,ha(vec3(e,9.))-.5)*2.;f=max(f,step(mix(.42,.10,de),h)*(1.-smoothstep(.16,.36,length(q-oo)/(.6+h*.6))));}
  float z=max(gl((M-vec3(.062,-.034,.10))/vec3(.030,.020,.05)),gl((P-vec3(0.,-.030,.15))/vec3(.022,.018,.03)));z=max(z,de*gl((M-vec3(.058,-.036,.10))/vec3(.044,.032,.06)));diffuseColor.rgb*=mix(vec3(1.),vec3(.72,.54,.46),f*smoothstep(.18,.6,z));}
 if(abs(uMarque.y)>.5){float g=1.-smoothstep(.0022,.0022+px*1.5,length(P.xy-vec2(.052*uMarque.y,-.066)));diffuseColor.rgb=mix(diffuseColor.rgb,diffuseColor.rgb*vec3(.22,.13,.10),g*step(0.,P.z));}
 if(uCrane.x>0.){float s=racine(P);float k=smoothstep(-.0015,uCrane.w,s)*smoothstep(uCrane.y,uCrane.z,P.y-.10*max(0.,-P.z-.05));diffuseColor.rgb=mix(diffuseColor.rgb,uPoilC,k*uCrane.x);}}`;
/* ========================================================================= */
const RP = { vtx0: 'attribute vec3 aRepos;', vtx: 'vRest=aRepos;' };
const POILU = (q) => !!q && !['aucune', 'jours', 'collier'].includes(q);
export class Avatar {
  constructor(D, o = {}) {
    this.D = D;
    this.geos = new Map();
    this.fin = o.fin || 1;
    this.g = new T.Group();
    this.os = {};
    this.repos = {};
    this.choix = {};
    this.porte = {};
    this.cuits = new Map();
    this.frac = o.frac || 1;
    this.po = o.pousseur || null;
    monteOs(this, D);
    const N = this.noms;
    this.bat = { cou: 0, clav: 0, bras: 0 };
    this.lie = () => {};
    this.g.updateMatrixWorld(true);
    this.sq = new T.Skeleton(N.map((n) => this.os[n]));
    this.T0 = new T.Vector3(...D.os.tete);
    /* ce qui est porté par la tête, dans le repère de la tête */ this.gt = new T.Group();
    this.os.tete.add(this.gt);
    this.gt.position.copy(this.T0).sub(this.repos.tete);
    this.M = {};
    this.pieces = [];
    this._materiaux();
    for (const p of D.corps) {
      const g = this._geo(p);
      g.setAttribute('aRepos', new T.BufferAttribute(g.attributes.position.array.slice(), 3));
      const m = new T.SkinnedMesh(g, this.M[p.mat === 'peau' ? 'corps' : p.mat]);
      m.userData.zone = p.zone;
      this._pose(m);
    }
    {
      const p = D.tete[0],
        g = this._geo(p),
        v = g.attributes.position,
        n = v.count,
        si = new Uint8Array(n * 4),
        sw = new Float32Array(n * 4),
        iT = N.indexOf('tete'),
        iC = N.indexOf('cou'),
        iB = N.indexOf('buste'),
        ss = T.MathUtils.smoothstep;
      /* la tête, dans le repère du corps, liée au cou */ for (let i = 0; i < n; i++) {
        const y = v.getY(i),
          z = v.getZ(i),
          a = ss(y + Math.max(0, z + 0.01) * 0.5, -0.196, -0.13),
          b = ss(y, -0.245, -0.195);
        si.set([iT, iC, iB, 0], i * 4);
        sw.set([a, (1 - a) * b, (1 - a) * (1 - b), 0], i * 4);
      }
      g.setAttribute('skinIndex', new T.BufferAttribute(si, 4));
      g.setAttribute('skinWeight', new T.BufferAttribute(sw, 4));
      this.R = X.relief(p.face);
      this.octete = g.attributes.oc.array.slice();
      g.setAttribute('aRen', new T.BufferAttribute(new Uint8Array(n), 1, true));
      {
        const o = D.ore,
          A = new Float32Array(n * 3),
          ok = p.ore;
        if (o && ok) {
          carteOreille(o);
          for (let i = 0; i < n; i++) {
            const x = Math.abs(v.getX(i)),
              y = v.getY(i),
              z = v.getZ(i);
            if (x < 0.07) continue;
            const u = ((z + X.reculOreille(y, z)) * 1000 - o.z0) / (o.w * o.px),
              w = (y * 1000 - o.y0) / (o.h * o.px);
            A[i * 3] = u;
            A[i * 3 + 1] = w;
            A[i * 3 + 2] = ok[i] / 255;
          }
        }
        g.setAttribute('aOre', new T.BufferAttribute(A, 3));
      }
      g.setAttribute('aLis', new T.BufferAttribute(p.lis || new Uint8Array(n), 1, true));
      g.setAttribute('aZo', new T.BufferAttribute(p.zo || new Uint8Array(n * 2), 2, true));
      this.tete = new T.SkinnedMesh(g, this.M.peau);
      this._pose(this.tete);
    }
    this.tete.onBeforeRender = (R) => {
      this.pB.peint(R);
      this.pS.peint(R);
    };
    this.vi = new Visage(this);
    this.port = {};
    this.g.updateMatrixWorld(true);
  }
  _geo(p) {
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.BufferAttribute(p.pos.slice(), 3));
    g.setAttribute('normal', new T.BufferAttribute(p.nor.slice(), 3));
    g.setIndex(new T.BufferAttribute(p.idx, 1));
    if (p.oc) g.setAttribute('oc', new T.BufferAttribute(p.oc.slice(), 3, true));
    else ocle(g);
    {
      const n = g.attributes.position.count;
      g.setAttribute('aFil', new T.BufferAttribute(p.fil ? p.fil.slice() : new Float32Array(n * 4).fill(9), 4));
    }
    if (p.si) {
      g.setAttribute('skinIndex', new T.BufferAttribute(p.si, 4));
      g.setAttribute('skinWeight', new T.BufferAttribute(p.sw, 4));
    }
    return g;
  }
  _pose(m) {
    m.frustumCulled = false;
    this.g.add(m);
    m.bind(this.sq, new T.Matrix4());
    this.pieces.push(m);
  }
  _materiaux() {
    const M = this.M,
      u = (v) => ({ value: v });
    const C = () => new T.Color();
    this.U = {
      vague: u(new T.Vector3()),
      grain: u(new T.Vector3(0.72, 0.62, 0.32)),
      clair: u(0),
      raieA: u(new T.Vector4()),
      raieB: u(new T.Vector4()),
      racine: u(new T.Vector3(9, 10, 1)),
      sous: u(1),
      sousB: u(1),
      flou: u(3),
      barbR: u(new T.Vector4(1.15, 0.7, 2.2, 1.15)),
      barbT: u(new T.Vector4(6, 14, 0.6, 1.2)),
      poilR: u(new T.Vector4(1, 0.55, 2.2, 1)),
      poilT: u(new T.Vector4(10, 60, 1, 1)),
      poilL: u(new T.Vector2(0.045, 0.02)),
      peau: u(C()),
      fond: u(new T.Vector4()),
      fondA: u(0),
      poilP: u(C()),
      rase: u(0),
      degr: u(0),
      poil: u(C()),
      poilB: u(C()),
      poilS: u(C()),
      crane: u(new T.Vector4()),
      chaume: u(new T.Vector2()),
      marque: u(new T.Vector3()),
      gant: u(0),
      gantC: u(new T.Color('#f4f4f0')),
      gantB: u(new T.Color('#20262e')),
      rose: u(1),
      ton: u(0),
      trou: u(new T.Vector4()),
      nar: u(new T.Vector4()),
      narZ: u(0),
      lev: u(C()),
      levA: u(0),
      traitC: u(C()),
      traitM: u(C()),
      coin: u(new T.Vector2()),
      bou: u(new T.Vector4()),
      traitF: u(1),
      traitE: u(2.6),
      m1: u(C()),
      m2: u(C()),
      m3: u(C()),
      motif: u(0),
      s1: u(C()),
      s2: u(C()),
      /* le retard du tissu et des cheveux (souple.js) */ tisM: u(new T.Vector4(0, 0, 0, 0)),
      tisG: u(new T.Vector4(0, 0, 0, 0)),
      tisD: u(new T.Vector4(0, 0, 0, 0)),
      tisC: u(new T.Vector4(0, 0, 0, 0)),
      tisR: u(0),
      sm: u(0),
      c1: u(C()),
      c2: u(C()),
    };
    const U = this.U,
      D2 = T.DoubleSide;
    /* la peau du visage est écrite dans le repère de la tête : on y ramène vRest */
    this.pB = new Pe.Peinture('barbe');
    this.pS = new Pe.Peinture('sourcils');
    const uP = {
        uPoT: this.pB.u.t,
        uPoR: this.pB.u.r,
        uPoH: this.pB.u.h,
        uPsT: this.pS.u.t,
        uPsR: this.pS.u.r,
        uPoilS: U.poilS,
        uTon: U.ton,
        uPoilC: U.poil,
        uPoilB: U.poilB,
        uCrane: U.crane,
        uChaume: U.chaume,
        uMarque: U.marque,
        uRose: U.rose,
        uDegr: U.degr,
        uTrou: U.trou,
        uLev: U.lev,
        uLevA: U.levA,
        uTraitC: U.traitC,
        uTraitM: U.traitM,
        uCoin: U.coin,
        uBou: U.bou,
        uTraitF: U.traitF,
        uTraitE: U.traitE,
      },
      lev = { vtx0: 'attribute vec3 aRepos;attribute vec2 aLev;varying vec2 vLev;', vtx: 'vRest=aRepos;vLev=aLev;' };
    M.peau = mat({
      cl: 'peau',
      visage: 1,
      deux: 'cheveux',
      cle: 'peau',
      vtx0: 'attribute vec3 aRepos;attribute float aRen,aLis;attribute vec2 aZo;varying float vLis;' + Pe.lireV0,
      vtx: 'vRest=aRepos;vLis=aLis;vZo=aZo;transformed-=normal*aRen*.02;' + Pe.lireV(),
      norm: Pe.lireN,
      ocP: Pe.lireO,
      frag0:
        bruit +
        RAS +
        peauFrag0 +
        Pe.lireF0 +
        DECOUPE +
        'varying float vLis;uniform vec4 uFond;uniform float uFondA;uniform vec3 uPoilP,uRacine,uGrain,uVague;uniform float uClair;uniform vec4 uRaieA,uRaieB;',
      frag:
        'if(troue(vRest))discard;' +
        peauFrag +
        'if(uFond.x>0.){float d=(vLis-.5)*.040,e=fwidth(d)*.8+.0002,h=vRest.y+uFondA*max(0.,-vRest.z-.03);vec3 dc=vRest-vec3(0.,.045,-.022);float hs=smoothstep(.55,.75,dc.y/max(length(dc),1e-4)),rc=smoothstep(uRacine.x,uRacine.y,h),tz=1000.*max(fwidth(vRest.x),max(fwidth(vRest.y),fwidth(vRest.z)));vec2 q=vec2(atan(dc.x,dc.z)*105.,vRest.y*1000.),q2=vRest.xz*1000.;part2=mix(uFond.x*mix(uFond.w,1.,smoothstep(uFond.y,uFond.z,h)),1.,rc)*smoothstep(-.0012,.0085,d+(mix(vq(q*.55),vq(q2*.55),hs)-.5)*mix(.0045,.0020,rc));if(part2>0.){/* au bord, meme sous les cheveux longs, des traits de poil et non un aplat */rc*=smoothstep(.45,.97,part2);float gf=1.-rc*clamp((.85-uRacine.z)*2.5,0.,1.),st=mix(.62,gf>.01?traitsRas(q,q2,hs,tz,.25+part2):.62,gf);part2=clamp(part2*mix(uGrain.x+uGrain.y*st,1.,rc),0.,1.);coul2=uPoilP*(1.-uGrain.z*st)*mix(vec3(1.),pow(vec3(uRacine.z),vec3(.88,1.04,1.20)),rc);/* les vagues : le poil se couche et se releve par bandes, en rond */if(uVague.x>0.){float va=length(vRest-vec3(-.014,.168,-.080))*1000.+3.2*sin(vRest.x*62.)+2.2*sin(vRest.z*70.+1.);float w=sin(va/uVague.x*6.2832);coul2*=1.+uVague.y*w*smoothstep(8.,22.,va);}mt2=mix(.35,.12,rc)*(1.-.75*uClair);}/* la raie : un trait de peau entre les cheveux */if(uRaieB.w>0.){vec3 q=vRest-uRaieA.xyz;float t=dot(q,uRaieB.xyz)/dot(uRaieB.xyz,uRaieB.xyz),l=length(q-uRaieB.xyz*t)+(vq(vec2(vRest.z*900.,3.))-.5)*.0008;part2*=mix(smoothstep(uRaieA.w*.45,uRaieA.w*1.25,l),1.,smoothstep(uRaieB.w-.12,uRaieB.w,t));}}' +
        Pe.lireF(),
      u: {
        ...uP,
        uFond: U.fond,
        uFondA: U.fondA,
        uPoilP: U.poilP,
        uRacine: U.racine,
        uGrain: U.grain,
        uClair: U.clair,
        uVague: U.vague,
        uRaieA: U.raieA,
        uRaieB: U.raieB,
      },
    });
    /* les paupières et le tour de la bouche : la même peau, sur une surface qui bouge */
    M.peauP = mat({
      cl: 'peau',
      visage: 1,
      piece: 1,
      deux: 'cheveux',
      norm: Pe.lireN,
      ocP: Pe.lireO,
      cle: 'peauP',
      vtx0: lev.vtx0 + Pe.lireV0,
      vtx: lev.vtx + Pe.lireV('0.'),
      frag0: peauFrag0 + Pe.lireF0 + 'varying vec2 vLev;',
      frag:
        peauFrag +
        Pe.lireF('smoothstep(1.6,2.2,vLev.x)') +
        'diffuseColor.rgb*=mix(vec3(.90,.76,.72),vec3(1.),smoothstep(.55,1.10,vLev.x));',
      u: uP,
    });
    M.peauB = mat({
      cl: 'peau',
      visage: 1,
      piece: 1,
      deux: 'cheveux',
      norm: Pe.lireN,
      ocP: Pe.lireO,
      cle: 'peauB',
      vtx0: lev.vtx0 + Pe.lireV0 + 'attribute float aTr,aCo,aBar;varying float vTr,vCo,vBar;',
      vtx: lev.vtx + 'vTr=aTr;vCo=aCo;vBar=aBar;' + Pe.lireV('step(-.05,aLev.x)'),
      frag0:
        bruit +
        peauFrag0 +
        Pe.lireF0 +
        'varying vec2 vLev;varying float vTr,vCo,vBar;uniform vec3 uTraitC,uTraitM;uniform vec2 uCoin;uniform vec4 uBou;uniform float uTraitF,uTraitE;uniform vec3 uLev;uniform float uLevA;float dedansB=0.,trait=0.,coinB=0.;const vec3 uLevT=vec3(.42,.26,.24);',
      frag:
        peauFrag +
        Pe.lireF('step(.5,vLev.x)') +
        `{float q=vLev.x,lp=1.-smoothstep(.84,1.05,q);diffuseColor.rgb=mix(diffuseColor.rgb,uLev,lp*uLevA);float ta=fwidth(vTr)*.75+.12;diffuseColor.rgb=mix(diffuseColor.rgb*mix(uLevT,vec3(1.),uTraitF),diffuseColor.rgb,smoothstep(.02,.20,q));{/* le trait, au pixel près : un arc d'ellipse, une petite goutte sombre à chaque coin */
      vec2 P=vec2(abs(vRest.x),vRest.y);float xc=uBou.x*.966,u=min(P.x/uBou.x,1.)/1.15,rc=sqrt(1.-u*u),yl=uBou.y+uBou.z*(1.-rc)/.50618,uc=min(u,.84),pe=uBou.w*uc/(1.15*.50618*sqrt(1.-uc*uc)*uBou.x*1.15),hy=sqrt(1.+pe*pe);
      float dl=P.y-yl,bo=max(uBou.x-P.x,0.)*1000.;float omb0=smoothstep(.22,-.40,normalize(vN).x);coinB=pow(smoothstep(mix(6.,11.,omb0),1.6,bo),1.5);/* le bout reste bien rond une fois la bouche en place */vec2 g=vec2((P.x-xc)*1185.,0.);g.y=dl*1000.+g.x*pe;float d=g.x+g.y*pe>0.?length(g):abs(dl)*1000./hy;
      float e=uTraitE*mix(.46,1.,uTraitF)*mix(.84,mix(1.22,1.58,omb0),pow(smoothstep(mix(6.,13.,omb0),2.0,bo),1.4)),t2=fwidth(dl)*600.+.12;trait=smoothstep(e+t2+.34,e-t2-.10,d);
      /* la peau s'assombrit un peu contre le trait ; un creux doux juste après le coin */
      diffuseColor.rgb*=mix(vec3(1.),vec3(.86,.70,.60),exp(-d*d/4.5)*.55*uTraitF);
      vec2 qc=(P-uCoin.xy-vec2(.0012,-.0002))*vec2(1.,1.15);diffuseColor.rgb*=mix(vec3(1.),vec3(.86,.60,.45),exp(-dot(qc,qc)/(.0046*.0046))*.72*uTraitF);
      /* la lèvre du bas accroche un peu de lumière */diffuseColor.rgb*=1.+.045*uTraitF*exp(-pow((dl+.0068)/.0032,2.))*smoothstep(.75,.25,P.x/uBou.x);}dedansB=smoothstep(.012,-.020,q)*(1.-uTraitF);}`,
      fin: "{/* le trait est plus appuyé du côté de l'ombre, plus léger du côté de la lumière */float k=mix(.30,2.1,smoothstep(.20,-.38,normalize(vN).x));k=mix(k,4.6,coinB);outgoingLight*=mix(vec3(1.),exp(-k*vec3(.42,1.,1.2)),trait);}outgoingLight=mix(outgoingLight,vec3(.0505,.0060,.0052),dedansB);",
      u: uP,
    });
    M.peauN = mat({
      cl: 'peau',
      visage: 1,
      piece: 1,
      deux: 'cheveux',
      norm: Pe.lireN,
      ocP: Pe.lireO,
      cle: 'peauN',
      vtx0: Pe.lireV0 + 'attribute vec3 aRepos;attribute float aH,aBar;varying float vH,vBar,vNx;',
      vtx:
        'vRest=aRepos;vH=aH;vBar=aBar;vNx=smoothstep(.55,.90,abs(normalize(normalMatrix*vec3(1.,0.,0.)).z))*smoothstep(.22,.55,abs(normal.x));' +
        Pe.lireV(),
      frag0: bruit + peauFrag0 + Pe.lireF0 + 'uniform vec4 uNar;uniform float uNarZ;varying float vH,vBar,vNx;',
      frag:
        peauFrag +
        Pe.lireF() +
        `pNez=clamp(vH,0.,1.);{/* narines : deux virgules fines, dessinées au pixel */vec2 q=vec2(abs(vRest.x)-uNar.x,vRest.y-uNar.y);q=vec2(q.x*.955+q.y*.296,q.y*.955-q.x*.296);q.y+=30.*q.x*q.x;float a=fwidth(q.y)/uNar.w*.8+.16,d=length(vec3(q/uNar.zw,max(0.,abs(vRest.z-uNarZ)-.0010)/.0052));diffuseColor.rgb*=mix(vec3(1.),vec3(.46,.20,.13),(1.-smoothstep(1.-a,1.+a*1.6,d))*(1.-vNx));}`,
      u: { ...uP, uNar: U.nar, uNarZ: U.narZ },
    });
    /* le trait des cils : foncé au ras de l'œil, plus doux vers la paupière */ M.cil = mat({
      c: '#33170d',
      cl: 'neutre',
      g: 0.8,
      side: D2,
      cle: 'cil',
      vtx0: 'attribute vec2 aLev;varying vec2 vLev;',
      vtx: 'vLev=aLev;',
      frag0: 'varying vec2 vLev;uniform vec3 uPeauC;',
      frag: '{float h=vLev.x;diffuseColor.rgb=mix(diffuseColor.rgb*mix(.55,1.35,smoothstep(.15,.75,h)),uPeauC*vec3(.46,.33,.27),smoothstep(.62,1.,h)*.62);}',
      u: { uPeauC: U.peau },
    });
    M.dent = mat({ c: '#f7f1ea', cl: 'neutre', g: 0.7, side: D2 });
    M.langue = mat({ c: '#c4544c', cl: 'neutre', g: 0.8, side: D2 });
    M.fond = mat({ c: new T.Color(0.0505, 0.006, 0.0052), cl: 'neutre', plat: 1, side: D2 });
    /* les gants du gardien : la main, un peu plus épaisse, avec sa manchette */
    const mainG = this.repos.mainG,
      GA = {
        uGantO: U.gant,
        uGantC: U.gantC,
        uGantB: U.gantB,
        uGantA: { value: mainG.clone() },
        uGantD: { value: mainG.clone().sub(this.repos.avbrasG).normalize() },
      };
    M.corps = mat({
      cl: 'peau',
      cle: 'corps',
      vtx0: RP.vtx0 + 'uniform float uGantO;uniform vec3 uGantA,uGantD;',
      vtx:
        RP.vtx +
        'if(uGantO>.5&&abs(vRest.x)>.2)transformed+=objectNormal*.0048*smoothstep(-.044,-.036,dot(vec3(abs(vRest.x),vRest.yz)-uGantA,uGantD));',
      frag0: 'uniform float uRose,uGantO;uniform vec3 uGantA,uGantD,uGantC,uGantB;',
      frag: `{vec3 P=vRest;vec3 q=(vec3(abs(P.x),P.yz)-vec3(.142,.512,.150))/vec3(.050,.045,.050);float k=exp(-dot(q,q))*.40+smoothstep(.80,.74,P.y)*step(.26,abs(P.x))*.30;diffuseColor.rgb*=mix(vec3(1.),vec3(1.,.82,.78),k*uRose);
 if(uGantO>.5&&abs(P.x)>.2){float g=dot(vec3(abs(P.x),P.yz)-uGantA,uGantD),px=max(length(dFdx(P)),length(dFdy(P)))*.7+1e-5;vec3 c=mix(uGantB,uGantC,smoothstep(-px,px,g+.004));diffuseColor.rgb=mix(diffuseColor.rgb,c,smoothstep(-px,px,g+.040));}}`,
      u: { uRose: U.rose, uTon: U.ton, ...GA },
    });
    const iG = this.noms.indexOf('brasG'),
      iD = this.noms.indexOf('brasD');
    M.maillot = mat({
      cl: 'tissu',
      cle: 'maillot',
      vtx0: 'attribute vec3 aRepos;varying float vBras;uniform vec4 uTis;uniform float uTisR;',
      vtx: `vRest=aRepos;{float h=1.-smoothstep(.885,1.17,vRest.y);h*=h;vec2 r=vRest.xz-vec2(0.,.095);transformed+=uTis.xyz*h;transformed.xz+=(r/max(length(r),.03)*uTis.w-vec2(-r.y,r.x)*uTisR)*h;}{vec4 e=vec4(greaterThan(abs(skinIndex-${iG}.),vec4(.5)))*vec4(greaterThan(abs(skinIndex-${iD}.),vec4(.5)));vBras=dot(skinWeight,1.-e);}`,
      frag0: 'varying float vBras;' + tenue0 + maillotFrag0,
      frag: maillotFrag,
      u: { uTis: U.tisM, uTisR: U.tisR, uC1: U.m1, uC2: U.m2, uC3: U.m3, uMotif: U.motif },
      side: D2,
      lis: 0.06,
      /* le bas du maillot passe toujours par-dessus le short, même cuisse levée */ fv: '{vec4 q=projectionMatrix*(mvPosition+vec4(0.,0.,.050*(1.-smoothstep(.965,1.06,vRest.y)),0.));gl_Position.z=q.z/q.w*gl_Position.w;}',
    });
    M.col = mat({ cl: 'tissu', side: D2 });
    M.short = mat({
      cl: 'tissu',
      cle: 'short',
      vtx0: RP.vtx0 + 'uniform vec4 uTisG,uTisD;',
      vtx:
        RP.vtx +
        '{float h=1.-smoothstep(.605,.80,vRest.y),s=vRest.x>0.?1.:-1.;h*=h;vec4 d=s>0.?uTisG:uTisD;vec2 r=vec2(vRest.x-s*.113,vRest.z-.098);transformed+=d.xyz*h;transformed.xz+=r/max(length(r),.03)*d.w*h;}',
      frag0: tenue0,
      frag: shortFrag,
      u: { uTisG: U.tisG, uTisD: U.tisD, uC1: U.s1, uC2: U.s2, uC3: U.m3, uMotif: U.sm },
      side: D2,
      lis: 0.05,
    });
    M.chaussette = mat({
      cl: 'tissu',
      cle: 'chauss',
      ...RP,
      frag0: tenue0,
      frag: chaussetteFrag,
      u: { uC1: U.c1, uC2: U.c2, uC3: U.m3, uMotif: U.sm },
      side: D2,
    });
    M.chaussure = mat({ cl: 'cuir', br: 0.16, brn: 22, side: D2 });
    M.lacet = mat({ cl: 'tissu' });
    M.semelle = mat({ cl: 'cuir', br: 0.1, brn: 26 });
    const PO = { vtx0: poilV0, vtx: poilV, frag0: poil0, frag: poilF, norm: poilN, eclat: poilS };
    M.cheveux = mat({
      cl: 'cheveux',
      cle: 'poil',
      side: D2,
      ...PO,
      vtx0: poilV0 + 'uniform float uSous;',
      /* sous les brins, la nappe se tasse contre le crâne et devient l'ombre du fond */ vtx:
        poilV +
        'transformed-=normalize(vRest-vec3(0.,.045,-.022))*max(aFil.w-.6,0.)*.001*(1.-uSous)*.80;if(uSous<1.)vCo=vCo*smoothstep(3.,8.,aFil.w);',
      frag0: poil0 + 'uniform float uSous;float fS=1.;',
      frag: poilF + 'fS=uSous<1.?mix(.50,uSous*uSous*.9+.1,smoothstep(.15,.7,vCo)):1.;diffuseColor.rgb*=fS;',
      eclat: poilS + 'refl*=fS*fS;',
      u: { uSous: U.sous, uFond: U.fond, uFondA: U.fondA, uPoilR: U.poilR, uPoilT: U.poilT, uPoilL: U.poilL },
    });
    couvre(M.cheveux);
    M.sourcil = mat({
      cl: 'cheveux',
      cle: 'poilS',
      side: D2,
      vtx0: sourV0,
      vtx: sourV,
      frag0: poil0,
      frag: poilF,
      norm: poilN,
      eclat: poilS,
      u: {
        uPoilR: { value: new T.Vector4(1.5, 0.8, 2.6, 1.35) },
        uPoilT: { value: new T.Vector4(2.2, 13, 0.35, 1.3) },
        uPoilL: { value: new T.Vector2(0.05, 0.05) },
      },
    });
    couvre(M.sourcil);
    M.barbe = mat({
      cl: 'cheveux',
      cle: 'poilB',
      side: D2,
      vtx0: sourV0 + 'uniform float uSousB;',
      vtx: sourV + 'transformed-=normal*max(aFil.w-.5,0.)*.001*(1.-uSousB)*.85;',
      frag0: poil0 + 'uniform float uDegr,uFlou,uSousB;',
      frag: poilF + poilB + 'diffuseColor.rgb*=uSousB*.8+.2;',
      norm: poilN,
      eclat: poilS + 'refl*=uSousB*uSousB;',
      u: { uSousB: U.sousB, uPoilR: U.barbR, uPoilT: U.barbT, uPoilL: U.poilL, uDegr: U.degr, uFlou: U.flou },
    });
    couvre(M.barbe);
    M.tondu = mat({
      cl: 'peau',
      br: 0.02,
      brn: 7,
      cle: 'tondu',
      vtx0: 'attribute vec3 aRepos;',
      frag0: 'uniform vec3 uPeauC;uniform float uRase;',
      frag: `{vec3 P=vRest;float av=smoothstep(.02,.07,P.z),h=P.y+.28*max(0.,-P.z-.03);float k=mix(smoothstep(-.035,.095,h),1.,av*smoothstep(.055,.100,P.y));k=mix(.42+.58*k,.40,uRase);diffuseColor.rgb=mix(uPeauC,diffuseColor.rgb,k);}`,
      u: { uPeauC: U.peau, uRase: U.rase, uTon: U.ton },
    });
    M.brins = Br.matBrins({ balance: this.U.tisC });
    M.brinsB = Br.matBrins({ suit: 1, reflet: [60, 10, 0.045, 0.42], relief: [0.4, 0.42, 0.3, 0], pointe: 0.18 });
    /* un sourcil = une matière : chacun bouge à sa façon */ M.brinsS = Br.matBrins({
      suit: 1,
      cle: 'so',
      reflet: [60, 10, 0.03, 0.3],
      relief: [0.42, 0.3, 0.35, 0],
      pointe: 0.12,
    });
    M.brinsS2 = Br.matBrins({
      suit: 1,
      cle: 'so',
      reflet: [60, 10, 0.03, 0.3],
      relief: [0.42, 0.3, 0.35, 0],
      pointe: 0.12,
    });
    M.brinsRas = Br.matBrins({ reflet: [60, 10, 0.03, 0.18], relief: [0.35, 0.1, 0.35, 0], pointe: 0.4 });
    M.lunettes = mat({ cl: 'cuir', br: 0.45, brn: 60 });
    M.verre = new T.MeshBasicMaterial({ color: '#0c1018', transparent: true, opacity: 0.8, side: D2 });
    M.verre.toneMapped = false;
    M.lien = mat({ cl: 'tissu' });
  }
  _poil(m, k, cl) {
    m.color.copy(k);
    m.userData.U.uCh.value.set(...Co.reflets(cl));
  }
  _bouche(c) {
    return { w: LARGEURS[c.bouche] || 0.0357, y: POILU(c.barbe) ? -0.089 : -0.0838 };
  }
  /* ce qui reste de cheveux sous un bandeau */
  _sousBandeau(c) {
    const K = this.D.coupes[c.coupe] || {};
    return (K.brins && K.brins.g && K.brins.g.length) || (K.pieces || []).length
      ? 0.0042
      : c.coupe === 'aucune'
        ? 0.0004
        : 0.0016;
  }
  _tour() {
    return this.tour || (this.tour = Ba.tour(this.vi.P0));
  }
  _serre(P, epais) {
    return Ba.serre([{ P, n: P.length / 3, nt: 1 }], this._tour(), epais)[0].P;
  }
  /* les longs calculs que demande un choix : les cheveux, la barbe, la peau. cle dit à quoi chacun sert */
  _calculs(c) {
    const L = [],
      m = mesures(c),
      K = !this.leger && this.D.tapis && (this.D.coupes[c.coupe] || {}).brins,
      B = this._bouche(c),
      aj = (q) => {
        q.cle = JSON.stringify([q.genre, q.nom, q.cotes, q.f, q.B, q.frac, q.bandeau]);
        L.push(q);
      };
    if (K)
      aj({
        genre: 'cheveux',
        nom: c.coupe,
        cotes: !c.cotes || c.cotes === 'naturels' ? '' : c.cotes,
        f: m.c,
        frac: this.frac,
        bandeau: c.bandeau ? this._sousBandeau(c) : 0,
      });
    for (const genre of ['barbe', 'sourcils'])
      if (Se[genre === 'barbe' ? 'BARBES' : 'SOURCILS'][c[genre]]) aj({ genre, nom: c[genre] });
    if ((Se.BARBES[c.barbe] || {}).brins) aj({ genre: 'duvet', nom: c.barbe, f: m.c, B });
    aj({ genre: 'peau', nom: 'tete', f: m.t, B });
    return L;
  }
  /* à appeler avant regle(n) pour que rien ne bloque : fait les longs calculs à part. Sans cela, regle les fait sur place */
  async prepare(n) {
    if (!this.po) return;
    await Promise.all(
      this._calculs({ ...this.choix, ...n })
        .filter((q) => !this.cuits.has(q.cle) && this.porte[q.genre] !== q.cle)
        .map((q) =>
          this.po.demande(q, this.vi).then((r) => {
            if (r) this.cuits.set(q.cle, r);
          }),
        ),
    );
  }
  _cuit(q) {
    const r = this.cuits.get(q.cle);
    if (r) {
      this.cuits.delete(q.cle);
      return r;
    }
    return Po.surPlace(this.D, this.vi, q);
  }
  /* ---------- change ce qui est demandé, et rien d'autre */
  regle(n) {
    X.finesse(this.fin);
    const a = this.choix,
      c = { ...a, ...n };
    this.choix = c;
    const M = this.M,
      U = this.U,
      D = this.D,
      ch = (...k) => k.some((q) => JSON.stringify(a[q]) !== JSON.stringify(c[q])),
      CA = Object.fromEntries(this._calculs(c).map((q) => [q.genre, q])),
      me = mesures(c),
      ff = me.ff,
      F = this.porte.t !== JSON.stringify(me.t) || !this.tete.userData.ok;
    this.porte.t = JSON.stringify(me.t);
    /* VIS : le visage lui-même change ; sinon sa peau reste comme elle est */ const VIS =
      F ||
      ch('nez', 'yeux', 'ecart', 'oeilT', 'cils', 'aile', 'bouche', 'levres') ||
      JSON.stringify(this._bouche(a)) !== JSON.stringify(this._bouche(c)) ||
      !(a.barbe && a.barbe !== 'aucune') !== !(c.barbe && c.barbe !== 'aucune');
    if (VIS) this.vi.repos();
    if (ch('peau')) {
      const t = Co.tonsPeau(Co.PEAUX[c.peau] || c.peau);
      this.tp = t;
      U.peau.value.set(t.c);
      U.rose.value = 0.35 + 0.65 * t.rose;
      U.ton.value = t.ton;
      for (const m of [M.peau, M.peauP, M.peauB, M.peauN, M.corps]) m.color.set(t.c);
    }
    if (ch('cheveuxC', 'peau')) {
      const h = Co.CHEVEUX[c.cheveuxC] || c.cheveuxC,
        k = new T.Color(h),
        cl = Co.clarte(h),
        q = Co.sourcil(k, cl, this.tp.c);
      M.tondu.color.copy(k);
      U.poilP.value.copy(Co.poilPeint(k, cl));
      this._poil(M.cheveux, k, cl);
      this._poil(M.brins, k, cl);
      this._poil(M.brinsRas, k, cl);
      M.brinsRas.color.multiplyScalar(0.78);
      M.peau.userData.U.uCh.value.copy(M.cheveux.userData.U.uCh.value);
      this._poil(M.sourcil, q, Co.clarte(q));
      this._poil(M.brinsS, q, Co.clarte(q));
      this._poil(M.brinsS2, q, Co.clarte(q));
      U.poilS.value.copy(q);
      if (!this.leger) M.sourcil.color.multiplyScalar(0.62);
      U.poil.value.copy(Co.melange(k, this.tp.c, 0.22));
    }
    if (ch('barbeC', 'cheveuxC', 'peau')) {
      const h = Co.CHEVEUX[c.barbeC ?? c.cheveuxC] || c.barbeC || c.cheveuxC,
        k = c.barbeC == null ? Co.barbeDe(new T.Color(h)) : new T.Color(h);
      this._poil(M.barbe, k, Co.clarte(k));
      this._poil(M.brinsB, k, Co.clarte(k));
      M.barbe.userData.U.uCh.value.y *= 1.3;
      U.poilB.value.copy(k);
    }
    if (ch('tenue')) {
      const t = c.tenue,
        col = t.col || '#f3ece6';
      U.m1.value.set(t.m1);
      U.m2.value.set(t.m2 || t.m1);
      U.m3.value.set(col);
      U.motif.value = t.motif || 0;
      U.s1.value.set(t.s1);
      U.s2.value.set(t.s2 || t.s1);
      U.sm.value = t.s2 ? 1 : 0;
      U.c1.value.set(t.c1);
      U.c2.value.set(t.c2 || t.c1);
      M.col.color.set(col);
      M.chaussure.color.set(t.b1);
      M.lacet.color.set(t.b2 || Co.melange(t.b1, '#ffffff', 0.22));
      M.semelle.color.set(t.b3 || Co.melange(t.b1, '#000000', 0.1));
      U.gant.value = +!!t.gants;
      if (t.gants) {
        U.gantC.value.set(t.gants);
        U.gantB.value.set(t.m1);
      }
    }
    /* la barbe et la coupe peuvent aussi se dessiner sur la peau */
    if (ch('barbe', 'coupe', 'cotes')) {
      const K = D.coupes[c.coupe] || {};
      {
        const nat = !c.cotes || c.cotes === 'naturels',
          br = !this.leger && D.tapis && K.brins,
          q = (nat && br && br.fond) || FONDUS[nat ? c.coupe : c.cotes] || [0, 0, 1, 0, 0],
          w = (br && br.racine) || [0, 0, 1];
        U.fond.value.set(q[0], q[1], q[2], q[3]);
        U.fondA.value = q[4];
        U.racine.value.set(br ? w[0] : 9, br ? w[1] : 10, w[2]);
        U.vague.value.set(...((br && br.vague) || [0, 0, 0]));
        U.sous.value = br && br.garde ? br.garde : 1;
        const ra = br && br.raie;
        U.raieB.value.set(
          ...(ra ? [ra[1][0] - ra[0][0], ra[1][1] - ra[0][1], ra[1][2] - ra[0][2], ra[3]] : [1, 0, 0, 0]),
        );
        if (ra) U.raieA.value.set(...ra[0], ra[2]);
      }
      {
        const q = TOUFFES[c.coupe] || [10, 60, 1, 1];
        U.poilT.value.set(q[0], q[1], q[2], q[3]);
        U.poilR.value.set(q[4] || 1, q[5] || 0.55, q[6] || 2.4, q[7] || 1);
        U.poilL.value.set(q[8] || 0.045, q[9] || 0.02);
      }
      U.rase.value = 0;
      U.degr.value = +!!FONDUS[c.cotes && c.cotes !== 'naturels' ? c.cotes : c.coupe];
      U.crane.value.set(...(K.crane || [0, -0.3, -0.29, 0.01]));
    }
    /* sous des cheveux clairs, les racines sont moins sombres */ {
      const K = (D.coupes[c.coupe] || {}).brins,
        w = (K && K.racine) || [0, 0, 1],
        l = T.MathUtils.smoothstep(Co.clarte(Co.CHEVEUX[c.cheveuxC] || c.cheveuxC), 0.06, 0.36);
      U.racine.value.z = w[2] + (Math.max(w[2], 0.74) - w[2]) * l;
      U.clair.value = l;
    }
    if (ch('marques'))
      U.marque.value.set(
        { rousseur: 1, rousseurDense: 2 }[c.marques] || 0,
        /* gauche et droite comme on le voit à l'écran */ { grainDroite: 1, grainGauche: -1 }[c.marques] || 0,
        0,
      );
    if (F) this.forme = X.deforme(me.t);
    const f = this.forme;
    const FC = this.porte.c !== JSON.stringify(me.c);
    if (FC) {
      this.formeC = X.deforme(me.c);
      this.porte.c = JSON.stringify(me.c);
    }
    const fc = this.formeC;
    const pose = (k, L) => {
      (this.port[k] || []).forEach((m) => {
        this.gt.remove(m);
        if (m.userData.neuf) m.geometry.dispose();
      });
      this.port[k] = L;
      for (const m of L) {
        m.frustumCulled = false;
        this.gt.add(m);
      }
    };
    let peau = null;
    if (this.porte.peau !== CA.peau.cle) {
      peau = this._cuit(CA.peau);
      this.porte.peau = CA.peau.cle;
    }
    if (F) {
      const g = this.tete.geometry,
        u = g.userData;
      if (!u.p0) {
        u.p0 = g.attributes.position.array.slice();
        u.n0 = g.attributes.normal.array.slice();
      }
      if (peau) {
        g.attributes.position.array.set(peau.p);
        g.attributes.normal.array.set(peau.n);
        g.attributes.normal.needsUpdate = true;
      } else X.appliqueForme(g, f);
      this._decale(g);
      this.tete.userData.ok = 1;
    }
    const neuf = (g, m) => {
      const o = m.isMesh ? m : new T.Mesh(g, m);
      ocle(o.geometry);
      o.userData.neuf = 1;
      if (f) X.appliqueForme(o.geometry, f);
      return o;
    };
    const neufs = (g) => {
        const k = CA[g] ? CA[g].cle : '',
          v = this.porte[g] !== k;
        this.porte[g] = k;
        return v;
      },
      nC = [neufs('cheveux'), FC, ch('coupe', 'cotes'), !a.bandeau !== !c.bandeau].some(Boolean);
    if (nC) {
      const L = [],
        CP = D.coupes[c.coupe] || {},
        BR = !this.leger && D.tapis && CP.brins,
        K = CP.pieces || [],
        nat = !c.cotes || c.cotes === 'naturels';
      for (const p of K) {
        if (BR && !BR.garde) continue;
        /* sous un bandeau, la masse des cheveux s'aplatit comme les brins */
        const G = c.bandeau
          ? this._geo({ ...p, pos: this._serre(p.pos, this._sousBandeau(c) - 0.0012) })
          : this.geos.get(p) || this._geo(p);
        if (!c.bandeau) this.geos.set(p, G);
        X.appliqueForme(G, fc);
        L.push(new T.Mesh(G, M[p.mat] || M.cheveux));
      }
      this._brins(L, CA.cheveux);
      pose('coupe', L);
      /* chaque coupe porte ses ombres sur la tête */ const o = this.omt ? { omt: this.omt } : K.find((p) => p.omt),
        q = this.tete.geometry.attributes.oc;
      {
        const z = o ? o.omt : this.octete;
        /* pour la peau : x = creux, y = distance aux cheveux, z = ombre portée ; chacune a sa couleur */ const B =
            this.octete,
          A_ = (this.oc0 = new Uint8Array(B.length)),
          ok = o && z.length === B.length,
          om = ok && o.omt;
        for (let i = 0; i < B.length; i += 3) {
          A_[i] = om ? (B[i] * z[i]) / 255 : ok ? z[i] : B[i];
          A_[i + 2] = om ? (B[i + 2] * z[i + 2]) / 255 : ok ? z[i + 2] : B[i + 2];
          A_[i + 1] = om ? z[i + 1] : 255;
        }
        /* là où la coupe s'efface en dégradé, ses ombres aussi */ const fo =
            (nat && BR && BR.fond) || FONDUS[nat ? c.coupe : c.cotes],
          RP = this.tete.geometry.attributes.aRepos.array;
        this.eff = fo
          ? (i) => {
              const h = RP[i * 3 + 1] + fo[4] * Math.max(0, -RP[i * 3 + 2] - 0.03),
                a = fo[1] + (fo[2] - fo[1]) * 0.58,
                t = Math.max(0, Math.min(1, (h - a) / (fo[2] + 0.02 - a)));
              return t * t * (3 - 2 * t);
            }
          : null;
        if (fo)
          for (let i = 0; i < B.length; i += 3) {
            const k = 1 - this.eff(i / 3);
            A_[i] += (B[i] - A_[i]) * k;
            A_[i + 1] += (255 - A_[i + 1]) * k;
            A_[i + 2] += (B[i + 2] - A_[i + 2]) * k;
          }
      }
      q.array.set(this.oc0);
      q.needsUpdate = true;
      /* sous les cheveux, le crâne s'efface un peu */ const R = this.tete.geometry.attributes.aRen,
        re = K.find((p) => p.ren);
      const z = re ? re.ren : null;
      if (z && !BR && z.length === R.array.length) {
        R.array.set(z);
        if (this.eff) for (let i = 0; i < z.length; i++) R.array[i] *= this.eff(i);
      } else R.array.fill(0);
      R.needsUpdate = true;
    }
    if (FC || ch('bandeau', 'coupe')) {
      const L = [];
      if (c.bandeau) {
        const { P, I } = Ba.bande(this._tour(), this._sousBandeau(c)),
          g = new T.BufferGeometry();
        g.setAttribute('position', new T.BufferAttribute(P, 3));
        g.setIndex(new T.BufferAttribute(I, 1));
        g.computeVertexNormals();
        L.push(neuf(g, M.lien));
        M.lien.color.set(c.bandeau);
      }
      pose('bandeau', L);
    }
    this._poils('barbe', CA.barbe);
    this._poils('sourcils', CA.sourcils);
    const nB = neufs('duvet');
    if (nB) {
      const L = [];
      this._duvet(L, CA.duvet);
      pose('barbe', L);
    }
    const e = 0.0487 + (c.ecart || 0) * 0.0026;
    /* le visage qui bouge : yeux, paupières, bouche, sourcils */
    const V = this.vi,
      lv = LEVRES[c.levres] || LEVRES.aucune;
    if (ch('peau', 'levresC', 'levres') || F) {
      U.lev.value.copy(
        c.levresC ? new T.Color(c.levresC) : Co.melange(this.tp.c, '#c23a44', 0.46 + 0.1 * this.tp.rose),
      );
      U.levA.value = lv.c;
      U.traitE.value = lv.e || 0.75;
      const k = this.tp.ton,
        p = new T.Color(this.tp.c),
        q = (c, a, b) =>
          c.value.setRGB(
            p.r * (a[0] + (b[0] - a[0]) * k),
            p.g * (a[1] + (b[1] - a[1]) * k),
            p.b * (a[2] + (b[2] - a[2]) * k),
          );
      q(U.traitC, [0.13, 0.02, 0.02], [0.03, 0.004, 0.003]);
      q(U.traitM, [0.58, 0.235, 0.135], [0.19, 0.055, 0.035]);
    }
    if (VIS) {
      V.regle(c, f, {
        sF: this.porte.t,
        cuit: peau && peau.b,
        R: this.R,
        ec: e,
        B: this._bouche(c),
        forme: formeOeil(X.YEUX[c.yeux] || X.YEUX.amande, 1 + (c.oeilT || 0) * 0.05),
        lip: lv,
      });
      if (V.nT || nB) V.barbe(this.rB ? [this.rB] : []);
      V.globes(c, Co.IRIS[c.iris] || c.iris);
      V.dents();
      V.applique();
    } else {
      /* le visage n'a pas bougé : seules ses ombres changent */ if (nB) V.barbe(this.rB ? [this.rB] : []);
      if (nC) V.ombres();
      if (nB) V.applique();
    }
    if (!VIS) {
      if (ch('iris')) V.globes(c, Co.IRIS[c.iris] || c.iris);
    }
    while (this.cuits.size > 6) this.cuits.delete(this.cuits.keys().next().value);
    if (F || ch('lunettes', 'ecart', 'coupe')) {
      const brut = (g, m) => {
          const o = new T.Mesh(g, m);
          ocle(g);
          o.userData.neuf = 1;
          return o;
        },
        l = this._lunettes(c, f, e);
      pose(
        'lunettes',
        l ? [...l.monture.map((g) => brut(g, M.lunettes)), ...l.verre.map((g) => brut(g, M.verre))] : [],
      );
    }
    if (ch('lunettesC', 'lunettes')) M.lunettes.color.set(c.lunettesC || '#1c1d22');
    if (ch('corpulence', 'epaules') || F)
      carrure(this, c.corpulence || 0, c.epaules || 0, (this.cou = (ff.cou || 0) * PAS.cou));
    if (ch('taille')) this.g.scale.setScalar(1 + (c.taille || 0) * 0.035);
  }
  /* la tête est modelée autour des yeux ; on la remonte à sa place dans le corps, sans perdre ses coordonnées propres */
  _decale(g) {
    const p = g.attributes.position;
    for (let i = 0; i < p.count; i++) p.setXYZ(i, p.getX(i) + this.T0.x, p.getY(i) + this.T0.y, p.getZ(i) + this.T0.z);
    p.needsUpdate = true;
    if (!g.attributes.aRepos) g.setAttribute('aRepos', new T.BufferAttribute(g.userData.p0.slice(), 3));
    g.computeBoundingSphere();
  }
  /* la barbe et les sourcils : on recalcule le tracé quand le choix change ; l'image se refait au prochain affichage */
  _poils(genre, q) {
    const p = genre === 'barbe' ? this.pB : this.pS,
      k = q ? q.cle : '';
    if (this.porte[genre] === k) return;
    this.porte[genre] = k;
    p.donne(q ? this._cuit(q) : null);
  }
  /* par-dessus, quelques vrais brins : ils suivent la peau et cassent la silhouette */
  _duvet(L, q) {
    this.rB?.fini();
    this.rB = null;
    const r = q && this._cuit(q);
    if (!r || !r.formes.length) return;
    const C = r.rac,
      R = (this.rB = new Br.Racines(C)),
      g = R.geometry;
    g.userData.p0 = g.attributes.position.array.slice();
    g.userData.n0 = g.attributes.normal.array.slice();
    g.attributes.position.array.set(r.p);
    g.attributes.normal.array.set(r.n);
    g.userData.cuit = r.b;
    R.repos();
    r.formes.forEach((b, i) => {
      const m = new T.Mesh(Br.forme(b), this.M.brinsB),
        c = C[i],
        u = this.M.brinsB.userData.B;
      m.onBeforeRender = (r, s, cam) => {
        Br.avantFin.call(m, r, s, cam);
        R.suit();
        u.uDep.value = R.tex;
        u.uSer.value.set(c.nt * 2, c.deb, R.h);
        u.uDg.value = this.U.degr.value;
      };
      m.userData.neuf = 1;
      m.userData.brins = 1;
      L.push(m);
    });
  }
  /* les cheveux un par un */
  _brins(L, q) {
    this.omt = null;
    if (!q) return;
    const r = this._cuit(q);
    this.omt = r.omt;
    for (const b of r.formes) {
      const m = new T.Mesh(Br.forme(b), b.ras ? this.M.brinsRas : this.M.brins);
      m.onBeforeRender = Br.avant;
      m.userData.neuf = 1;
      m.userData.brins = 1;
      L.push(m);
    }
  }
  _lunettes(c, f, e) {
    return X.lunettes(
      this.R,
      (this.lu = {
        F: f,
        forme: c.lunettes,
        ecart: e,
        dehors: this._dehors(),
        verre: c.lunettes === 'sport' || c.lunettes === 'soleil',
      }),
    );
  }
  /* jusqu'où dépassent la tempe et les cheveux, au passage des branches de lunettes */
  _dehors() {
    const L = [this.tete, ...(this.port.coupe || [])]
      .map((m) => (m.userData.brins ? m.geometry.attributes.position.array : m.geometry.userData.p0))
      .filter(Boolean);
    return (s, y, z) => {
      let m = 0;
      for (const P of L)
        for (let i = 0; i < P.length; i += 3) {
          const X = P[i] * s;
          if (X < 0.08 || Math.abs(P[i + 1] - y) > 0.006 || Math.abs(P[i + 2] - z) > 0.01) continue;
          if (P === L[0] && y < 0.012 && z < 0.03) continue;
          if (X > m) m = X;
        }
      return m;
    };
  }
  /* où doivent aller les yeux pour regarder un point du monde */
  vise(P, o = [0, 0]) {
    const q = this.gt.worldToLocal(this._v || (this._v = new T.Vector3()).copy(P)),
      y = Math.atan2(q.x, q.z),
      p = Math.atan2(q.y, Math.hypot(q.x, q.z));
    this._v = null;
    o[0] = T.MathUtils.clamp(0.03 * Math.sin(y), -0.0088, 0.0088) * Math.cos(Math.min(Math.abs(y), 1.5));
    o[1] = T.MathUtils.clamp(0.029 * Math.sin(p), -0.0062, 0.0058);
    return o;
  }
  /* l'expression du moment : d = {sou:[g,d], jaw, h:[g,d]…} ; un seul nombre vaut pour les deux côtés */
  humeur(d) {
    const V = this.vi,
      w = V.w,
      E = V.et,
      q = (v, i) => (Array.isArray(v) ? v[i] : (v ?? 0));
    let neuf = false;
    for (const m of MUSCLES) {
      const s = m.slice(-1),
        k = (s === 'G' || s === 'D') && m.length === 4 ? q(d[m.slice(0, 3)], s === 'G' ? 0 : 1) : q(d[m], 0);
      if (w[m] !== k) {
        w[m] = k;
        neuf = true;
      }
    }
    E.hG = q(d.h ?? 0.9, 0);
    E.hD = q(d.h ?? 0.9, 1);
    E.bG = q(d.b, 0);
    E.bD = q(d.b, 1);
    E.gx = d.gx || 0;
    E.gy = d.gy || 0;
    E.dil = d.dil ?? 1;
    /* bouche ouverte : plus de trait, on voit les lèvres */ this.U.traitF.value =
      1 - T.MathUtils.smoothstep(w.jaw + w.lev * 0.35, 0.02, 0.14);
    this.U.bou.value.w = REGL.b + REGL.s[2] * 0.5 * (w.souG + w.souD);
    V.applique(neuf);
  }
}
