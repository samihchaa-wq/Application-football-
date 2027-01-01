/* les poils du visage : du tracé à l'image, puis de l'image à la peau.
   L'appareil dessine une seule fois tous les poils à plat, en très fin, et garde l'image avec ses réductions : de près chaque poil est net, de loin rien ne grouille, et l'afficher ne coûte qu'une lecture. */
import * as T from 'three';
import { PLAT, RECT, NT, GR } from './semis.js';
const RANGS = 5;
let gabarit = null,
  mat = null;
const cam = new T.Camera(),
  sc = new T.Scene();
sc.matrixWorldAutoUpdate = false;
/* un poil = un ruban de cinq rangées, courbé et effilé */
function outils() {
  if (mat) return;
  const P = [],
    I = [];
  for (let j = 0; j < RANGS; j++) for (const s of [-1, 1]) P.push(s, j / (RANGS - 1), 0);
  for (let j = 0; j < RANGS - 1; j++) {
    const a = j * 2;
    I.push(a, a + 1, a + 2, a + 1, a + 3, a + 2);
  }
  gabarit = { p: new T.BufferAttribute(new Float32Array(P), 3), i: I };
  mat = new T.RawShaderMaterial({
    glslVersion: T.GLSL3,
    depthTest: false,
    depthWrite: false,
    transparent: true,
    side: T.DoubleSide,
    blending: T.CustomBlending,
    blendSrc: T.SrcAlphaFactor,
    blendDst: T.OneMinusSrcAlphaFactor,
    blendSrcAlpha: T.OneFactor,
    blendDstAlpha: T.OneMinusSrcAlphaFactor,
    uniforms: { r: { value: new T.Vector4() }, px: { value: new T.Vector2() } },
    vertexShader: `precision highp float;in vec3 position;in vec4 a,b,c;uniform vec4 r;uniform vec2 px;out vec4 vT;out float vA;
    void main(){float t=position.y,u=1.-t;vec2 P0=a.xy,P1=a.zw,P2=b.xy,S=vec2(b.w,1.);vec2 p=u*u*P0+2.*u*t*P1+t*t*P2,d=(u*(P1-P0)+t*(P2-P1))/S;d/=max(length(d),1e-9);
     float w=b.z*.0005*mix(.62,1.,smoothstep(0.,.22,t))*mix(1.,.16,smoothstep(.45,1.,t));/* jamais plus fin qu'un demi-point de l'image : au-delà, il s'efface */vec2 n=vec2(-d.y,d.x)*S;vec2 q=vec2(n.x*r.x,n.y*r.z)/px;float l=length(q),lw=l*w,l2=max(lw,.62);vA=lw/l2;p+=n*position.x*(l2/max(l,1e-9));
     gl_Position=vec4(p.x*r.x*2.,((p.y-r.y)*r.z)*2.-1.,0.,1.);
     /* racine dans l'ombre des autres, pointe à la lumière */float to=c.x*mix(.66,1.13,smoothstep(0.,.75,t));vT=vec4(c.y,clamp(to*.5,0.,1.),t,c.w);}`,
    fragmentShader: `precision highp float;in vec4 vT;in float vA;out vec4 o;void main(){o=vec4(vT.xyz,vA);}`,
  });
}
/* recopie de l'image très fine dans l'image gardée (la grande est rendue aussitôt : elle pèse lourd) */
let copie = null;
const quad = () =>
  copie ||
  ((copie = new T.Mesh(
    new T.PlaneGeometry(2, 2),
    new T.RawShaderMaterial({
      glslVersion: T.GLSL3,
      depthTest: false,
      depthWrite: false,
      uniforms: { t: { value: null } },
      vertexShader: 'precision highp float;in vec3 position;void main(){gl_Position=vec4(position.xy,0.,1.);}',
      fragmentShader:
        'precision highp float;uniform sampler2D t;out vec4 o;void main(){o=texelFetch(t,ivec2(gl_FragCoord.xy),0);}',
    }),
  )),
  (copie.frustumCulled = false),
  copie);
/* l'image des poils : rouge = teinte, vert = ton (moitié), bleu = de la racine à la pointe, transparence = présence ; les trois premiers sont déjà multipliés par la présence */
export class Peinture {
  constructor(nom, k = 1) {
    const r = (this.r = RECT[nom]);
    this.u = { t: { value: null }, r: { value: new T.Vector4(1 / (2 * r.U), r.v0, 1 / (r.v1 - r.v0), 0) } };
    this.k = k;
    this.rt = null;
    this.attend = null;
    this.Z = null;
    /* l'épaisseur : une petite carte lisse */ const vide = () => {
      const t = new T.DataTexture(new Uint16Array(GR.w * GR.h * 2), GR.w, GR.h, T.RGFormat, T.HalfFloatType);
      t.minFilter = t.magFilter = T.LinearFilter;
      return t;
    };
    this.u.h = { value: nom === 'barbe' ? vide() : null };
  }
  /* S : le semis {L,n}, ou null */
  donne(S) {
    this.attend = S && S.n ? S : 'rien';
    const Z = (this.Z = (S && S.n && S.Z) || null),
      h = this.u.h.value;
    if (h) {
      const a = h.image.data;
      if (Z) for (let i = 0; i < a.length; i++) a[i] = T.DataUtils.toHalfFloat(Z[i]);
      else a.fill(0);
      h.needsUpdate = true;
    }
  }
  peint(R) {
    const S = this.attend;
    if (!S) return;
    this.attend = null;
    if (S === 'rien') {
      this.u.r.value.w = 0;
      return;
    }
    outils();
    const W = Math.round(this.r.w * this.k),
      H = Math.round(this.r.h * this.k),
      op = { type: T.UnsignedByteType, format: T.RGBAFormat, depthBuffer: false };
    if (!this.rt) {
      this.rt = new T.WebGLRenderTarget(W, H, {
        ...op,
        generateMipmaps: true,
        minFilter: T.LinearMipmapLinearFilter,
        magFilter: T.LinearFilter,
        anisotropy: Math.min(8, R.capabilities.getMaxAnisotropy()),
      });
      this.u.t.value = this.rt.texture;
    }
    const g = new T.InstancedBufferGeometry();
    g.setAttribute('position', gabarit.p);
    g.setIndex(gabarit.i);
    const ib = new T.InstancedInterleavedBuffer(S.L, NT, 1);
    g.setAttribute('a', new T.InterleavedBufferAttribute(ib, 4, 0));
    g.setAttribute('b', new T.InterleavedBufferAttribute(ib, 4, 4));
    g.setAttribute('c', new T.InterleavedBufferAttribute(ib, 4, 8));
    g.instanceCount = S.n;
    const m = new T.Mesh(g, mat),
      fin = new T.WebGLRenderTarget(W, H, {
        ...op,
        samples: 4,
        generateMipmaps: false,
        minFilter: T.NearestFilter,
        magFilter: T.NearestFilter,
      });
    m.frustumCulled = false;
    mat.uniforms.r.value.copy(this.u.r.value);
    mat.uniforms.px.value.set(1 / W, 1 / H);
    sc.children.length = 0;
    sc.children.push(m);
    const c0 = R.getRenderTarget(),
      cc = R.getClearColor(new T.Color()),
      ca = R.getClearAlpha(),
      ac = R.autoClear,
      x = R.xr.enabled;
    R.xr.enabled = false;
    R.autoClear = false;
    R.setClearColor(0, 0);
    R.setRenderTarget(fin);
    R.clear(true, false, false);
    R.render(sc, cam);
    const q = quad();
    q.material.uniforms.t.value = fin.texture;
    sc.children[0] = q;
    R.setRenderTarget(this.rt);
    R.render(sc, cam);
    R.setRenderTarget(c0);
    R.setClearColor(cc, ca);
    R.autoClear = ac;
    R.xr.enabled = x;
    sc.children.length = 0;
    g.dispose();
    fin.dispose();
    this.u.r.value.w = this.Z ? 2 : 1;
  }
  fini() {
    if (this.rt) this.rt.dispose();
    this.rt = null;
    this.u.t.value = null;
  }
}
/* ---------- la lecture, dans la matière de la peau. uPo = barbe, uPs = sourcils : l'image, sa place, la couleur */
const base = `uniform sampler2D uPoT,uPsT,uPoH;uniform vec4 uPoR,uPsR;varying vec3 vBas;vec2 aPlat(vec3 P){float z=P.z+${PLAT.z.toFixed(4)};return vec2(atan(P.x,z)*${PLAT.r.toFixed(4)},P.y+${PLAT.k.toFixed(4)}*(length(vec2(P.x,z))-${PLAT.d.toFixed(4)}));}vec2 aImg(vec2 q,vec4 r){return vec2(q.x*r.x+.5,(q.y-r.y)*r.z);}float aDans(vec2 u){vec2 a=abs(u-.5);return step(max(a.x,a.y),.4985);}`;
export const lireV0 = base;
/* une barbe qui a du volume soulève la peau, et pend sous le menton */
export const lireV = (dedans = '1.') => `
#ifdef USE_SKINNING
vBas=normalMatrix*(mat3(skinMatrix)*vec3(0.,1.,0.));
#else
vBas=normalMatrix*vec3(0.,1.,0.);
#endif
if(uPoR.w>1.5){vec2 u=aImg(aPlat(vRest),uPoR);vec2 e=textureLod(uPoH,u,0.).rg*aDans(u)*(${dedans});transformed+=normal*e.x;transformed.y-=e.y;}`;
export const lireF0 =
  base +
  `uniform vec3 uPoilS;vec2 gP=vec2(0.),gB=vec2(0.);float pOc=0.;
 /* un poil par-dessus ce qui est déjà peint (la tonte de la coupe) */
 void poseP(vec4 t,vec3 c){if(t.a<.004)return;float to=t.g/t.a*2.,te=t.r/t.a-.5,ma=max(c.r,max(c.g,c.b)),cl=smoothstep(.03,.35,ma),hc=cl*smoothstep(.25,.60,1.-min(c.r,min(c.g,c.b))/max(ma,1e-3));vec3 k=c*pow(vec3(to),mix(vec3(1.),vec3(.70,1.06,1.45),hc))*mix(vec3(1.),mix(vec3(1.09,1.,.89),vec3(1.16,.98,.80),hc),cl)*(1.+te*vec3(.18,0.,-.16));float a=1.-(1.-part2)*(1.-t.a),m=t.a/a;coul2=mix(coul2,k,m);pOc=mix(pOc,.55,m);mt2=mix(mt2,mix(.04,.42,smoothstep(.70,1.16,to)),m);part2=a;}
 void lisP(inout vec4 base,sampler2D T,vec4 r,vec2 q,vec3 c,vec2 pas,float ni,float dedans,float fondu){vec2 u=aImg(q,r);float ok=aDans(u)*dedans;vec4 t=texture2D(T,u)*ok;/* la patte se fond dans une coupe dégradée : de moins en moins de poils */float re=1.;if(r.w!=0.&&fondu>0.){float f=fondu*smoothstep(-.098,-.030,vRest.y);re=1.-f*.62;vec2 z=t.rb/max(t.a,1e-3);/* de plus en plus courts, puis plus rares */t*=smoothstep(re+.12,re-.12,z.x)*smoothstep(1.35-f*.75,1.15-f*.75,z.y);}
  /* l'ombre douce des poils sur la peau, un peu plus bas qu'eux */float o=texture2D(T,u+vec2(0.,pas.y*1.6),ni).a*ok*re;/* poils foncés : une ombre grise ; poils clairs : une ombre dorée */vec3 om=mix(vec3(.56,.50,.49),vec3(.80,.64,.46),smoothstep(.02,.22,dot(c,vec3(.3,.59,.11))));base.rgb*=mix(vec3(1.),om,smoothstep(0.,.72,o)*.66);{/* au cœur d'une barbe dense, entre deux poils on voit d'autres racines, pas la peau *//* la densité se lit de plus loin que l'ombre : dans un dégradé, pas d'îlots pleins */float pl=smoothstep(.50,.86,min(o,texture2D(T,u,ni+1.8).a*ok*re*1.28))*(1.-t.a);t+=vec4(.5,.27,0.,1.)*pl*.92;}poseP(t,c);
  if(r.w>1.5){/* le volume, pour la lumière */vec2 e=vec2(${(1 / 192).toFixed(7)},${(1 / 120).toFixed(7)});vec4 X=vec4(textureLod(uPoH,u+vec2(e.x,0.),0.).rg-textureLod(uPoH,u-vec2(e.x,0.),0.).rg,textureLod(uPoH,u+vec2(0.,e.y),0.).rg-textureLod(uPoH,u-vec2(0.,e.y),0.).rg)*ok*.5;vec2 dx=dFdx(u)/e,dy=dFdy(u)/e;gP=vec2(dot(X.xz,dx),dot(X.xz,dy));gB=vec2(dot(X.yw,dx),dot(X.yw,dy));}}`;
export const lireF = (dedans = '1.') =>
  `{vec2 q=aPlat(vRest);if(uPoR.w>0.)lisP(diffuseColor,uPoT,uPoR,q,uPoilB,vec2(${(1 / RECT.barbe.w).toFixed(7)},${(1 / RECT.barbe.h).toFixed(7)}),2.5,${dedans},uDegr);if(uPsR.w>0.)lisP(diffuseColor,uPsT,uPsR,q,uPoilS,vec2(${(1 / RECT.sourcils.w).toFixed(7)},${(1 / RECT.sourcils.h).toFixed(7)}),3.,${dedans},0.);}`;
/* les poils sont devant la peau : les creux du visage les assombrissent moins */ export const lireO =
  'mix(clamp(vOc,0.,1.),vec3(1.),pOc)';
export const lireN = `/* sous la mâchoire, les poils accrochent encore un peu de lumière : pas de trait sombre au bord */if(pOc>0.)N=normalize(N+vec3(0.,pOc*1.6*max(0.,-N.y-.25),0.));if(uPoR.w>1.5){vec2 g=gP-gB*dot(normalize(vBas),N);if(g.x!=0.||g.y!=0.){vec3 sx=dFdx(-vVue),sy=dFdy(-vVue),r1=cross(sy,N),r2=cross(N,sx);float d=dot(sx,r1);N=normalize(abs(d)*N-sign(d)*(g.x*r1+g.y*r2));}}`;
