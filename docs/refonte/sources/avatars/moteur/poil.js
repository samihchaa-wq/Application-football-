/* le poil : des brins qui suivent la coiffure. vFil = (u mm en travers, v mm le long, e mm jusqu'au bord, h mm au-dessus de la peau) */
export const bruit = `float hq(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
 float vq(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hq(i),hq(i+vec2(1,0)),f.x),mix(hq(i+vec2(0,1)),hq(i+vec2(1,1)),f.x),f.y);}`;
export const poilV0 =
  'attribute vec4 aFil;varying vec4 vFil;uniform vec4 uFond;uniform float uFondA;varying float vCo;';
/* les côtés dégradés : le cheveu se couche contre la peau à mesure qu'on descend */
export const poilV =
  'vFil=aFil;{float hh=vRest.y+uFondA*max(0.,-vRest.z-.03);vCo=uFond.x<=0.?1.:smoothstep(mix(uFond.y,uFond.z,.58),uFond.z+.020,hh);transformed-=normalize(vRest-vec3(0.,.045,-.022))*max(aFil.w-.4,0.)*.001*(1.-vCo);}';
/* les sourcils : même poil, sans dégradé */
export const sourV0 = 'attribute vec4 aFil;varying vec4 vFil;varying float vCo;',
  sourV = 'vFil=aFil;vCo=1.;';
export const poil0 =
  bruit + `varying vec4 vFil;varying float vCo;uniform vec4 uPoilR,uPoilT;uniform vec2 uPoilL;float pA=0.,pD=0.,pT=0.;`;
/* uPoilR = (finesse, relief, longueur des franges au bord, contraste) */
export const poilF = `{float U=vFil.x*uPoilR.x,V=vFil.y*uPoilR.x,fw=length(vec2(dFdx(U),dFdy(U)))+1e-5,som=0.;
  float x0=vFil.x/uPoilT.x+(vq(vec2(vFil.y*.022,5.))-.5)*1.6*uPoilT.w,iu=floor(x0),xx=fract(x0)*2.-1.,hu=hq(vec2(iu,3.1)),t0=vFil.y/uPoilT.y*(.6+.85*hu)+hu*7.+xx*xx*.55*uPoilT.w,it=floor(t0),tt=t0-it,ht=hq(vec2(iu*1.7,it)),px=uPoilT.x/max(length(vec2(dFdx(vFil.x),dFdy(vFil.x))),1e-4),kt=uPoilT.z*smoothstep(3.,8.,px);
  float fr=uPoilR.z*(.05+.35*vq(vec2(U*3.1,V*.02+3.))+.35*vq(vec2(U*1.15,V*uPoilL.y))+.45*xx*xx*kt+.35*hu*kt);{float g=vFil.z-fr,ge=max(fwidth(vFil.z)*.9,.02);diffuseColor.a=clamp(g/ge+.5,0.,1.);if(diffuseColor.a<.02)discard;}if(vCo<.98)diffuseColor.a*=clamp((vCo-.03-.80*vq(vec2(vFil.x*3.2,vFil.y*.55+7.)))*2.6+.5,0.,1.);if(diffuseColor.a<.02)discard;
  float O[6];O[0]=.20;O[1]=.62;O[2]=1.55;O[3]=3.4;O[4]=7.3;O[5]=15.;float W[6];W[0]=.34;W[1]=.34;W[2]=.30;W[3]=.24;W[4]=.22;W[5]=.18;
  for(int i=0;i<6;i++){float f=O[i],w=W[i]*(1.-smoothstep(.34,.80,fw*f));if(w<.001)continue;float y=V*f*uPoilL.x+float(i)*17.3,x=U*f+vq(vec2(V*.035,float(i)*9.1))*1.4;float a=vq(vec2(x,y)),b=vq(vec2(x+.45,y)),c=vq(vec2(x-.45,y));pA+=w*(a-.5);pD+=w*(b-c);som+=w;}
  pT=hq(vec2(floor(vFil.x/400.+.5),3.7))-.5;pD-=xx*abs(xx)*.42*kt;float om=mix(1.,mix(.50,1.,smoothstep(0.,.30,tt))*mix(1.,1.16,smoothstep(.45,1.,tt))*(1.-.38*pow(abs(xx),7.))*(.90+.2*ht),kt);diffuseColor.rgb*=om;{float cl=smoothstep(.10,.45,dot(diffuseColor.rgb,vec3(.3,.6,.1))),q=clamp(1.+uPoilR.w*(pA*2.3+pT*.62),.30,2.1);/* l'ombre d'un cheveu clair tire vers le brun */vec3 e=mix(vec3(1.),vec3(.72,1.06,1.35),cl);diffuseColor.rgb*=q<1.?pow(vec3(q),e):vec3(q);diffuseColor.rgb*=mix(vec3(1.),vec3(1.05,.955,.88),cl);}if(!gl_FrontFacing)diffuseColor.rgb*=.42;}`;
export const poilN = `vec3 pG=vec3(0.),pH=N;{vec3 px=dFdx(vVue),py=dFdy(vVue),s1=cross(py,N),s2=cross(N,px);float dt=dot(px,s1);vec3 g=sign(dt)*(dFdx(vFil.x)*s1+dFdy(vFil.x)*s2);float l=length(g);if(l>1e-9){pG=g/l;N=normalize(N+pG*pD*uPoilR.y);}}`;
/* les pattes de la barbe se fondent dans un dégradé */
export const poilB = `{/* contour net aux lèvres, fondu sur les joues et le cou : les poils se font plus rares */float k=smoothstep(-.4,uFlou,vFil.z+(vq(vFil.xy*.12)-.5)*2.);if(k<.98)diffuseColor.a*=clamp((k*1.12-.02-.92*vq(vec2(vFil.x*3.4,vFil.y*.75+7.)))*2.4+.5,0.,1.);if(diffuseColor.a<.02)discard;}if(uDegr>0.){float k=1.-smoothstep(-.045,-.012,vRest.y);diffuseColor.a*=clamp((k-.03-.80*vq(vec2(vFil.x*3.2,vFil.y*.55+7.)))*2.6+.5,0.,1.);if(diffuseColor.a<.02)discard;}`;
/* l'anneau de lumière qui court en travers des mèches */
export const poilS = `{vec3 t=cross(pH,pG),H=normalize(vec3(.10,.62,.62)+E);float d=pA*.62+pT*.22,k=dot(t,H)+d,k2=dot(t,H)+d*1.3-.24,g=smoothstep(-.1,.5,dot(pH,H)),s=pow(max(1.-k*k,0.),46.)*g,z=pow(max(1.-k2*k2,0.),16.)*g;refl+=(vec3(.040,.036,.034)*s*(.6+2.6*max(pA,-.2))+(.02+.55*diffuseColor.rgb)*vec3(1.,.82,.62)*z*.16*(1.+1.8*pA))*uCh.y*k3;}`;
