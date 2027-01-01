import * as T from 'three';
import { mat, ocle } from './matiere.js';
/* Un vrai ballon : 12 pentagones, 20 hexagones, calculés dans la matière. Coutures creuses, panneaux légèrement bombés, grain du cuir. */
const f = (1 + Math.sqrt(5)) / 2,
  P = [],
  H = [];
{
  const s = [
    [0, 1, f],
    [0, 1, -f],
    [1, f, 0],
    [1, -f, 0],
    [f, 0, 1],
    [-f, 0, 1],
  ];
  for (const v of s) P.push(new T.Vector3(...v).normalize());
  const V = [];
  for (const v of P) V.push(v, v.clone().negate());
  const vu = [];
  const m = Math.max(...V.flatMap((a, i) => V.map((b, j) => (i === j ? -1 : a.dot(b)))));
  for (let i = 0; i < 12; i++)
    for (let j = i + 1; j < 12; j++)
      for (let k = j + 1; k < 12; k++)
        if (V[i].dot(V[j]) > m - 0.01 && V[j].dot(V[k]) > m - 0.01 && V[i].dot(V[k]) > m - 0.01) {
          const c = V[i].clone().add(V[j]).add(V[k]).normalize();
          if (!vu.some((o) => Math.abs(o.dot(c)) > 0.999)) vu.push(c);
        }
  H.push(...vu);
}
const dP = 2.32744,
  dH = 2.26728,
  G = [...P.map((v) => v.clone().divideScalar(dP)), ...H.map((v) => v.clone().divideScalar(dH))];
const g3 = (v) =>
  `vec3(${v
    .toArray()
    .map((x) => x.toFixed(6))
    .join(',')})`;
const F0 = `const vec3 PAN[16]=vec3[16](${G.map(g3).join(',')});uniform vec3 uBl,uNo;varying vec3 vTx;
 float hb(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
 float nb(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(mix(hb(i),hb(i+vec3(1,0,0)),f.x),mix(hb(i+vec3(0,1,0)),hb(i+vec3(1,1,0)),f.x),f.y),mix(mix(hb(i+vec3(0,0,1)),hb(i+vec3(1,0,1)),f.x),mix(hb(i+vec3(0,1,1)),hb(i+vec3(1,1,1)),f.x),f.y),f.z);}`;
const F1 = `vec3 bn=normalize(vRest);int bi=0;float bv=-1.;vec3 bg=vec3(0.);for(int i=0;i<16;i++){float d=dot(bn,PAN[i]);vec3 g=PAN[i]*sign(d);d=abs(d);if(d>bv){bv=d;bi=i;bg=g;}}
 float be=9.;vec3 bdir=vec3(0.);for(int i=0;i<16;i++){float d=dot(bn,PAN[i]);vec3 g=PAN[i]*sign(d);if(i==bi)continue;vec3 e=bg-g;float q=(bv-abs(d))/length(e);if(q<be){be=q;bdir=normalize(e);}}
 /* be : distance à la couture, en rayons de ballon */
 float bpx=max(length(dFdx(bn)),length(dFdy(bn)));float bw=max(.010,bpx*1.1);float creuxB=smoothstep(0.,bw,be);float ourlet=1.-smoothstep(.0,.085,be);
 float noir=bi<6?1.:0.;float ton=.985+.03*hb(PAN[bi]*41.);
 vec3 cb=mix(uBl*ton,uNo,noir);cb*=mix(1.,.965,ourlet*(1.-noir));cb=mix(cb*mix(.38,.62,clamp(bpx*40.,0.,1.)),cb,creuxB);
 float sale=nb(bn*3.1)*.6+nb(bn*9.)*.4;cb*=mix(1.,.955,smoothstep(.45,.85,sale)*(1.-noir));diffuseColor.rgb=cb;`;
const FN = `{float fin=1.-smoothstep(.0035,.012,bpx);vec3 T=bdir-bn*dot(bdir,bn);float pente=(1.-smoothstep(0.,bw*1.6,be))*1.15*(1.-smoothstep(.01,.05,bpx))+(1.-smoothstep(0.,.11,be))*.13;
 vec3 q=bn*150.;float e=.35;float n0=nb(q),nx=nb(q+vec3(e,0.,0.)),ny=nb(q+vec3(0.,e,0.)),nz=nb(q+vec3(0.,0.,e));vec3 gr=vec3(nx-n0,ny-n0,nz-n0)/e;gr-=bn*dot(gr,bn);
 vec3 loc=normalize(bn-T*pente-gr*.10*fin);N=normalize(mat3(vNx,vNy,vNz)*loc);}`;
export function ballon(r = 0.11, o = {}) {
  const g = new T.SphereGeometry(r, o.n || 56, o.m || 36);
  g.setAttribute('ao', new T.BufferAttribute(new Float32Array(g.attributes.position.count).fill(1), 1));
  const u = { uBl: { value: new T.Color(o.blanc || '#efece6') }, uNo: { value: new T.Color(o.noir || '#15161a') } };
  const m = mat({
    c: '#fff',
    cl: 'cuir',
    br: 0.1,
    brn: 18,
    lis: 0.05,
    cle: 'ballon',
    u,
    vtx0: 'varying vec3 vNx,vNy,vNz;',
    vtx: 'vNx=normalMatrix*vec3(1.,0.,0.);vNy=normalMatrix*vec3(0.,1.,0.);vNz=normalMatrix*vec3(0.,0.,1.);',
    frag0: F0.replace('varying vec3 vTx;', '') + 'varying vec3 vNx,vNy,vNz;vec3 bn,bdir;float bpx,bw,be;',
    frag: F1.replace('vec3 bn=', 'bn=')
      .replace('float be=9.;vec3 bdir=', 'be=9.;bdir=')
      .replace('float bpx=', 'bpx=')
      .replace('float bw=', 'bw='),
    norm: FN,
  });
  const b = new T.Mesh(g, m);
  ocle(g);
  return b;
}
