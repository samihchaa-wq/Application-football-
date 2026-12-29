import * as T from 'three';
/* Le dessin de la pelouse et des joueurs. Il ne décide de rien : il montre ce que terrain.js calcule (positions en mètres).
   Le sol est vu exactement de dessus : le cercle reste rond et la date se lit bien droite. Tout ce qui a une hauteur est
   couché vers le haut de l'écran, comme sur un plan illustré : on voit ainsi les visages, les maillots et les numéros. */
const {lerp,clamp,smooth,Spring}=PF,PI=Math.PI,TAU=PI*2,hyp=Math.hypot,RAYON=9.15;
const COUCHE=60*PI/180,SI=Math.sin(COUCHE),CO=Math.cos(COUCHE),LEV=1.4; /* LEV : les joueurs passent toujours devant ce qui est peint au sol */
const col=h=>new T.Color(h),rnd=(a,b)=>a+Math.random()*(b-a);
let R=null; /* un seul rendu pour toute la page */
/*JOUEUR*/
/*GESTES*/

/* la pelouse qu'on tond, quand aucun match n'est en vue : le même chemin que TONTE dans terrain.js, vu de chaque point du sol */
const PRE=(S=>{const n=x=>x.toFixed(4),r=S.L/2;return`
/* la hauteur de l'herbe : rase derrière la lame, elle repousse le temps que le jardinier fasse le tour. Autour du terrain, elle reste haute */
float herbe(vec2 P){float b=floor((P.y+${n(S.Y)})/${n(S.L)});if(b<0.||b>${n(S.N-1)}||abs(P.x)>${n(S.X)})return 1.;
  return .92*smoothstep(.10,.84,fract((uTond.x-b*${n(2*S.X+PI*r)}-${n(S.X)}-(mod(b,2.)<.5?P.x:-P.x))/${n(S.l)}));}
/* des brins longs et souples, un par case. Une couche penche tout entière d'un côté (g : 1 ou -1) : regarder quatre cases suffit.
   C'est la racine qui donne la hauteur : la pointe dépasse sur la bande déjà tondue. Renvoie (couverture, ton) */
vec2 haute(vec2 P,vec2 pas,float g,float aa,float ve){
  vec2 q=vec2(P.x*g,P.y),i0=floor(q/pas),m=vec2(0.,.5);
  for(int y=0;y<2;y++)for(int x=-1;x<1;x++){
    vec2 i=i0+vec2(float(x),float(y)),r=h2(i+17.*g),R=(i+vec2(.2+.7*r.x,r.y))*pas,d=q-R;
    float z=fract(r.x*7.+r.y*13.),H=herbe(vec2(R.x*g,R.y)),L=H*pas.y*(.62+.38*z),u=clamp(-d.y/max(L,.01),0.,1.),w=(1.-u*u)*(.04+.14*H),k=(.02+.18*fract(z*5.)+.10*(1.+ve*g))*L;
    float a=step(.12,L)*step(0.,-d.y)*step(-d.y,L)*(1.-smoothstep(w-aa,w+aa,abs(d.x-k*u*u)));
    if(a>m.x)m=vec2(a,fract(z*11.));}
  return m;}
/* des pâquerettes, là où l'herbe est assez haute ; la tondeuse les emporte. Renvoie (pétales, coeur) */
vec2 fleurs(vec2 P,float aa,float ve){
  vec2 i=floor(P/5.),r=h2(i+7.),c=(i+.2+.6*r)*5.;float H=herbe(c),k=h1(i+31.),g=.50*h1(floor(P/20.)+3.); /* par endroits, il y en a plus */
  float R=.48*step(uTond.z+2.,c.y)*(H>.95?step(k,g):step(k,g*.7)*smoothstep(.55,.80,H));if(R<.05)return vec2(0.);
  vec2 d=P-c-vec2(ve*.16,0.);float l=length(d*vec2(1.,1.12));if(l>R+aa)return vec2(0.);float p=R*(.74+.26*cos(atan(d.y,d.x)*6.+r.x*6.));
  return vec2(1.-smoothstep(p-aa,p+aa,l),1.-smoothstep(R*.36-aa,R*.36+aa,l));}`})(PF.tonte);

/* ---------- le sol : tonte, brins dessinés un par un, lignes à la craie, texte peint ---------------- */
const SOL=`varying vec2 vSol;uniform sampler2D uTexte;uniform vec4 uTxt,uTrait;uniform vec3 uVertA,uVertB;uniform vec2 uOnde,uFait;uniform float uLw,uTrou,uArc,uTemps,uTxtP,uPx;uniform vec2 uCap;uniform vec3 uTond;
float h1(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
vec2 h2(vec2 p){vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.xx+q.yz)*q.zy);}
float ligne(float d,float aa){return 1.-smoothstep(uLw-aa,uLw+aa,abs(d));}
/* le vent : de longues vagues qui traversent le terrain et couchent les brins */
float vent(vec2 p){return sin(p.x*.16+p.y*.07-uTemps*.55+sin(p.y*.11+uTemps*.17)*.9);}
/* des brins effilés, un par case, la pointe vers le haut de l'écran. Renvoie (couverture, ton) */
vec2 brins(vec2 p,vec2 pas,float g,float aa,float large,float ve){
  vec2 q=p/pas,i0=floor(q),m=vec2(0.,.5);
  for(int y=0;y<2;y++)for(int x=-1;x<2;x++){
    vec2 i=i0+vec2(float(x),float(y)),r=h2(i+g);vec2 d=p-(i+vec2(r.x,.35+r.y*.6))*pas;
    float L=pas.y*(.70+.65*r.y),t=clamp(-d.y/L,0.,1.),pen=((r.x-.5)*.55+ve*.22)*L,w=(1.-t)*large;
    float a=step(0.,-d.y)*step(-d.y,L)*(1.-smoothstep(w-aa,w+aa,abs(d.x-pen*t*t)));
    if(a>m.x)m=vec2(a,h1(i*1.7+g));}
  return m;}
/* ce qui est déjà tracé, de 0 à 1 : ligne du milieu, rond central, tour du terrain, surfaces */
float craie(vec2 p,float aa){
  float c=0.;vec2 q=abs(p);float mil=uTrait.x,rond=uTrait.y,tour=uTrait.z,surf=uTrait.w,use=mix(1.,.30,uFait.y);
  if(mil>0.)c=max(c,use*ligne(p.y,aa)*step(mix(34.,uTrou,mil),q.x)*step(q.x,34.+uLw));
  float r=length(p),an=fract(atan(p.x,-p.y)/6.2831853+1.),fait=uFait.x>.0005?1.-smoothstep(uFait.x-.002,uFait.x+.0005,an):0.;
  if(rond>0.)c=max(c,mix(use,1.,fait)*ligne(r-9.15,aa)*step(an,uArc*rond));
  if(tour>0.){vec2 d=q-vec2(34.,52.5);float dd=length(max(d,0.))+min(max(d.x,d.y),0.);
    float pos=(q.x*q.y>0.)?(abs(d.x)<abs(d.y)?(.4+.6*(1.-q.y/52.5)):(.4*q.x/34.)):0.;c=max(c,ligne(dd,aa)*step(pos,tour*1.001));}
  if(surf>0.){vec2 g=vec2(q.x,52.5-q.y);float s=surf*1.25,fin=smoothstep(.75,1.,surf);
    vec2 d=vec2(g.x-20.16,g.y-16.5);float a=max(d.x,d.y);c=max(c,ligne(a,aa)*step(0.,g.y)*step((d.x>d.y?g.y:36.66-g.x)/36.66,s));
    d=vec2(g.x-9.16,g.y-5.5);a=max(d.x,d.y);c=max(c,ligne(a,aa)*step(0.,g.y)*step((d.x>d.y?g.y:14.66-g.x)/14.66,s));
    float k=length(g-vec2(0.,11.));c=max(c,ligne(k-9.15,aa)*step(16.5,g.y)*fin);c=max(c,(1.-smoothstep(uLw*1.9-aa,uLw*1.9+aa,k))*fin);
    k=length(vec2(34.-q.x,g.y));c=max(c,ligne(k-1.3,aa)*step(q.x,34.)*step(0.,g.y)*fin);}
  return c;}
${PRE}
float texteSol(vec2 p){vec2 u=vec2(p.x,p.y-uTxt.z)/uTxt.x*.5+.5;
  float t=texture2D(uTexte,vec2(u.x,1.-u.y)).r;vec2 d=step(vec2(0.),u)*step(u,vec2(1.));
  float w=1.-smoothstep(uTxtP*1.2-.07,uTxtP*1.2,u.x+h1(floor(p*5.))*.09);
  return t*d.x*d.y*w*uTxt.w;}
void main(){
  vec2 p=vSol;float px=uPx,aa=max(fwidth(p.x)+fwidth(p.y),.004)*.5,pres=1.-smoothstep(.13,.24,px),loin=smoothstep(.17,.26,px);
  float ve=vent(p)+uOnde.y*3.*exp(-pow((length(p)-uOnde.x)/1.4,2.));
  /* la tonte croisée, comme sur les beaux terrains ; de loin, on ne garde que les grandes bandes */
  float ba=smoothstep(-.03,.03,sin(p.y*.55411)),bb=smoothstep(-.03,.03,sin(p.x*.55411+.9));
  vec3 c=mix(uVertA,uVertB,mix(ba,ba*.74+bb*.26,pres));
  vec2 b1=vec2(0.,.5),b2=vec2(0.,.5),P=vec2(-p.y,p.x);float so=uTond.y,brin=0.;
  /* le terrain qu'on tond : des bandes nettes là où il vient de passer, une herbe plus sombre ailleurs */
  if(so>0.){float b=step(mod(floor((P.y+38.)/${PF.tonte.L.toFixed(4)}),2.),.5);c=mix(c,mix(mix(uVertA,uVertB,b),mix(uVertA,uVertB,.34)*vec3(1.,.97,.86),smoothstep(0.,.62,herbe(P))*.9),so);}
  /* tout le terrain à l'écran : les mêmes brins, dessinés plus grands, toujours la pointe vers le haut */
  if(loin>.01){float e=mix(.27,.6,so);vec2 g=vec2(p.x*uCap.x-p.y*uCap.y,p.x*uCap.y+p.y*uCap.x)*e;b1=brins(g,vec2(.52,1.02),3.,aa*e,.062,ve);b2=brins(g+vec2(.21,.37),vec2(.41,.70),41.,aa*e,.045,ve);
    c*=1.+loin*(b2.x*(b2.y-.52)*.20+b1.x*(b1.y-.47)*.26);}
  if(pres>.01){b1=brins(p,vec2(.52,1.02),3.,aa,.062,ve);b2=brins(p+vec2(.21,.37),vec2(.41,.70),41.,aa,.045,ve);
    c*=1.+pres*(b2.x*(b2.y-.52)*.20);c*=1.+pres*(b1.x*(b1.y-.47)*.30);
    /* çà et là, une touffe plus claire */
    vec2 ti=floor(p/2.7),tr=h2(ti+91.);if(tr.x<.34){vec2 d=p-(ti+.25+.5*vec2(tr.y,fract(tr.x*17.)))*2.7;float m=0.;
      for(int i=-2;i<3;i++){float k=float(i),L=.62-.09*abs(k),t=clamp(-d.y/L,0.,1.);m=max(m,step(0.,-d.y)*step(-d.y,L)*(1.-smoothstep((1.-t)*.055-aa,(1.-t)*.055+aa,abs(d.x-(k*.17+ve*.05)*t*t*1.5-k*.030))));}
      c=mix(c,c*1.34,m*pres*.8);}}
  c*=1.+.035*ve*pres;
  if(so>0.){float bas=so*smoothstep(uTond.z,uTond.z+7.,P.y);vec2 a=haute(P,vec2(.95,2.4),1.,aa,ve),b=haute(P,vec2(.86,2.),-1.,aa,ve);
    c=mix(c,mix(uVertA*.80,uVertB*1.22,b.y),b.x*bas*.60);c=mix(c,mix(uVertA*.82,uVertB*1.44,a.y*a.y),a.x*bas*.80);brin=bas*a.x;}
  /* la peinture blanche suit les brins : son bord est taillé dans l'herbe */
  vec2 co=pres*vec2((b1.y-.5)*.10,.07)*b1.x;
  float bl=max(craie(p+co*.30,aa*1.1),texteSol(p+co*.40));
  /* l'herbe haute passe devant les lignes : la tondeuse les dégage */
  if(so>0.){bl=max(bl,so*(1.-smoothstep(uLw*2.-aa,uLw*2.+aa,length(p))))*(1.-.88*brin);}
  c=mix(c,vec3(1.)*(1.-pres*(.045*b1.x+.03*b2.x*b2.y)),bl);
  if(so>0.){vec2 f=fleurs(P,aa*1.2,ve)*so;c=mix(c,vec3(.98),f.x);c=mix(c,vec3(1.,.62,.05),f.y);}
  c*=1.+uOnde.y*.7*exp(-pow((length(p)-uOnde.x)/1.25,2.));
  gl_FragColor=vec4(c,1.);
  #include <colorspace_fragment>
}`;

/* ---------- construction ---------------------------------------------------------------------------- */
function construire(){
  const cv=document.createElement('canvas');cv.setAttribute('aria-hidden','true');
  const gl=new T.WebGLRenderer({canvas:cv,antialias:true,powerPreference:'high-performance'});
  const sc=new T.Scene(),cam=new T.PerspectiveCamera(40,1,.5,900);sc.background=col('#277539');
  const vide=new T.DataTexture(new Uint8Array([0,0,0,255]),1,1);vide.needsUpdate=true;
  const V=x=>({value:x});
  R={cv,gl,sc,cam,u:{uTexte:V(vide),uTxt:V(new T.Vector4(8,1,0,0)),uTrait:V(new T.Vector4(1,1,1,1)),uOnde:V(new T.Vector2()),uFait:V(new T.Vector2()),uLw:V(.13),uTrou:V(0),uArc:V(1),uTemps:V(0),uTxtP:V(0),uPx:V(.09),uCap:V(new T.Vector2(1,0)),uTond:V(new T.Vector3()),uVertA:V(col('#226c37')),uVertB:V(col('#2c7f41'))}};
  const sol=new T.Mesh(new T.PlaneGeometry(900,900).rotateX(-PI/2),new T.ShaderMaterial({depthWrite:false,uniforms:R.u,vertexShader:'varying vec2 vSol;void main(){vSol=position.xz;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}',fragmentShader:SOL}));sol.renderOrder=-1;sc.add(sol);
  // Les 47 places peuvent cumuler coiffure, barbe, marques et monture.
  R.G=pieces(4200,16,3);R.H=pieces(1200,22,7);R.D=pieces(60,14,4);for(const q of[R.G,R.H,R.D])sc.add(q.M,q.B);
  ballon();buts();ombres();anneaux();numeros();confettis();poudres();jets();
  return R}

function ballon(){ /* vingt faces blanches, douze noires, coutures */
  const g=1.618034,F=[];for(let k=0;k<3;k++)for(const s of[1,-1])for(const t of[1,-1]){const a=[0,s,t*g];F.push([a[k%3],a[(k+1)%3],a[(k+2)%3],1/2.327,1])}
  for(const a of[1,-1])for(const b of[1,-1])for(const c of[1,-1])F.push([a,b,c,1/2.267,0]);for(let k=0;k<3;k++)for(const s of[1,-1])for(const t of[1,-1]){const a=[0,s*g,t/g];F.push([a[k%3],a[(k+1)%3],a[(k+2)%3],1/2.267,0])}
  F.forEach(c=>{const l=hyp(c[0],c[1],c[2]);c[0]/=l;c[1]/=l;c[2]/=l});
  const W=512,Hh=256,cv=document.createElement('canvas');cv.width=W;cv.height=Hh;const x=cv.getContext('2d'),I=x.createImageData(W,Hh),d=I.data;
  for(let j=0;j<Hh;j++)for(let i=0;i<W;i++){const v=j/Hh*PI,uu=i/W*TAU,X=-Math.cos(uu)*Math.sin(v),Yy=Math.cos(v),Zz=Math.sin(uu)*Math.sin(v);let b=-9,b2=-9,p=0;for(const c of F){const q=(X*c[0]+Yy*c[1]+Zz*c[2])*c[3];if(q>b){b2=b;b=q;p=c[4]}else if(q>b2)b2=q}
    const co=clamp((.016-(b-b2))/.008),a=lerp(p?24:252,40,co*.9),o=(j*W+i)*4;d[o]=a;d[o+1]=a+(p?4:0);d[o+2]=a+(p?8:0);d[o+3]=255}
  x.putImageData(I,0,0);const t=new T.CanvasTexture(cv);t.colorSpace=T.SRGBColorSpace;t.anisotropy=4;const s=new T.SphereGeometry(1,40,28);
  const m=new T.Mesh(s,new T.ShaderMaterial({uniforms:{uLum:LUM,uJeu:JEU,uC:{value:t}},vertexShader:'varying vec2 vU;varying vec3 vN;void main(){vU=uv;vN=mat3(modelMatrix)*normal;gl_Position=projectionMatrix*viewMatrix*modelMatrix*vec4(position,1.);}',fragmentShader:TONS+'uniform sampler2D uC;varying vec2 vU;varying vec3 vN;void main(){vec3 n=normalize(vN);vec3 cuir=texture2D(uC,vU).rgb;vec3 c=tons(cuir,n);if(uJeu>.5){float bord=1.-smoothstep(.0,.48,abs(n.y));c*=1.-.15*bord;vec3 pente=vec3(dFdx(cuir.r),0.,dFdy(cuir.r));c+=vec3(.09*dot(pente,vec3(-.72,0.,.67))+.13*pow(max(0.,dot(n,normalize(vec3(-.31,.73,-.60)))),24.));}gl_FragColor=vec4(max(c,vec3(0.)),1.);\n#include <colorspace_fragment>\n}'}));
  const b=new T.Mesh(s,new T.MeshBasicMaterial({color:'#17241b',side:T.BackSide}));R.ballon=m;R.ballonB=b;R.sc.add(m,b)}

/* un point du décor, couché comme les joueurs */
/* Le ballon et les joueurs sont projetés différemment sur la pelouse.
   Tester les volumes dans le même repère, après articulation. Seul
   le rendu est corrigé, jamais la vitesse ni la cible de la passe. */
function volumesBallon(c,b,cs,sn){
 const h=b.z+.125*c.Tj*c.gB,rayon=.125*c.Tj*c.gB*b.vu;
 const x=b.x*cs-b.y*sn,y=h*CO+LEV+.02+(b.p||0)*SI,z=b.x*sn+b.y*cs-h*SI;
 // En longeant une surface on conserve le côté déjà pris, puis on
 // rejoint progressivement la parabole une fois l'obstacle dépassé.
 const avant=b.ecartement,dt=avant?c.t-avant.t:1;
 // La correction du contact précédent ne doit pas suivre le ballon
 // sur le geste suivant. Rendre la main au solveur avant la frappe.
 const proche=b.m==='air'?Math.min(b.t,b.T-b.t):.10;
 const mem=dt>=0&&dt<.12?Math.exp(-dt*29)*smooth(.0,.046,proche):0;
 let X=x,Y=y,Z=z;
 if(mem){X+=avant.x*mem;Y+=avant.y*mem;Z+=avant.z*mem}
 const segments=[];
 function ajouter(a,d,r,s,plat=1){
  const R=rayon+Math.max(r,s)*Math.max(1,plat)+.38*c.Tj;
  if(X<Math.min(a[0],d[0])-R||X>Math.max(a[0],d[0])+R||
     Z<Math.min(a[2],d[2])-R||Z>Math.max(a[2],d[2])+R)return;
  const u=d[0]-a[0],v=d[1]-a[1],w=d[2]-a[2],l=u*u+v*v+w*w;
  segments.push({a,u,v,w,l,r,s});
 }
 function placer(B){
  // Projeter le centre de la sphère hors des segments arrondis.
  // Plusieurs passages permettent de traiter la jonction pied/tibia.
  // Aux jonctions bras / maillot et cuisse / tibia le point
  // projeté sur un premier volume peut rentrer dans le second.
  // Sortir dès convergence, prolonger seulement un contact multiple.
  for(let i=0;i<20;i++){
   let bouge=false;
   for(const {a,u,v,w,l,r,s} of segments){
    const t=l?clamp(((X-a[0])*u+(Y-a[1])*v+(Z-a[2])*w)/l):0;
    const dx=X-a[0]-t*u,dy=Y-a[1]-t*v,dz=Z-a[2]-t*w;
    const D=dx*dx+dy*dy+dz*dz;
    const R=rayon+lerp(r,s,t);
    if(D>=R*R-1e-8)continue;
    const d=Math.sqrt(D);
    if(d<1e-6){Y+=R;bouge=true;continue}
    const k=(R-d)/d;
    X+=dx*k;Y+=dy*k;Z+=dz*k;bouge=true;
   }
   if(!bouge)break;
  }
  b.ecartement={t:c.t,x:X-x,y:Y-y,z:Z-z};
  B.position.set(X*cs+Z*sn,Y,Z*cs-X*sn);
 }
 return {ajouter,placer};
}

const pose3=(x,h,z)=>[x,h*CO+LEV,z-h*SI];
/* les quatre poteaux de corner, aux couleurs du club, quand on voit tout le terrain. Ils poussent quand la ligne arrive au coin ;
   e : 0 rien, 1 debout. Ils se dressent vers le haut de l'écran, et le vent fait onduler le drapeau */
function drapeaux(c,e){
  const D=R.D,s=Math.sin(c.V.ya.x),o=Math.cos(c.V.ya.x),b=C('#f7f9f6'),r=C(c.kit.j.m);D.vide();
  if(e>.02)for(const X of[-34,34])for(const Z of[-52.5,52.5]){const P=(a,h)=>[X+(a*o-h*s)*e,LEV+h*.5,Z-(a*s+h*o)*e],n=5,q=i=>P(i*1.02,5.15-i*.10+Math.sin(c.t*5.2-i*1.15+X+Z)*.13*i);
    D.seg(...P(0,0),...P(0,6.3),.30*e,.27*e,b,o,0,-s,1,1);for(let i=0;i<n;i++)D.seg(...q(i),...q(i+1),1.18*e*(1-i/n*.86),1.18*e*(1-(i+1)/n*.86),r,-s,0,-o,.25,.12)}
  D.fin()}

function buts(){ /* poteaux ronds et filet */
  const m=new T.MeshBasicMaterial({color:'#ffffff'}),n=new T.MeshBasicMaterial({color:'#17241b',side:T.BackSide});R.buts=[-1,1].map(dir=>{const g=new T.Group(),W=5.2,H=3.6,P=3,cy=(a,b)=>{const A=new T.Vector3(...a),B=new T.Vector3(...b);for(const[e,mt]of[[.13,m],[.22,n]]){const q=new T.Mesh(new T.CylinderGeometry(e,e,A.distanceTo(B)+e,10),mt);q.position.copy(A).lerp(B,.5);q.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),B.clone().sub(A).normalize());g.add(q)}};
    const nx=22,ny=12,pt=[],pr=(i,j)=>{const u=lerp(-W,W,i/nx),v=j/ny;return v<.28?[u,H-v*.5,dir*(v/.28)*P*.5]:[u,H*.965*(1-(v-.28)/.72),dir*lerp(P*.5,P,(v-.28)/.72)]};
    for(let i=0;i<=nx;i++)for(let j=0;j<ny;j++)pt.push(pr(i,j),pr(i,j+1));for(let j=0;j<=ny;j++)for(let i=0;i<nx;i++)pt.push(pr(i,j),pr(i+1,j));
    for(const s of[-1,1])for(let k=1;k<=7;k++){const h=H*k/7.3,p=lerp(P,P*.5,k/7);pt.push([s*W,h,0],[s*W,h,dir*p]);const z=P*k/7.5;pt.push([s*W,0,dir*z],[s*W,Math.min(H,(P-z)/(P*.5)*H),dir*z])}
    const geo=new T.BufferGeometry();geo.setAttribute('position',new T.BufferAttribute(new Float32Array(pt.flat()),3));const li=new T.LineSegments(geo,new T.LineBasicMaterial({color:'#ffffff',transparent:true,opacity:.62}));li.frustumCulled=false;g.add(li);
    cy([-W,0,0],[-W,H,0]);cy([W,0,0],[W,H,0]);cy([-W,H,0],[W,H,0]);g.position.set(0,LEV,dir*52.5);R.sc.add(g);return g})}

/* le vert de « Présent » */
const VERT='#43e894';
/* Une seule passe instanciée pour les ombres du cercle. Le pied et
   sa projection coïncident au sol. Plus le membre s'élève, plus le
   contour s'adoucit. Les silhouettes restent liées aux articulations. */
function ombres(){
 const N=48*16+1,g=new T.PlaneGeometry(2,2).rotateX(-PI/2);
 const forme=new T.InstancedBufferAttribute(new Float32Array(N*4),4);
 g.setAttribute('aO',forme);
 const m=new T.ShaderMaterial({transparent:true,depthWrite:false,
  vertexShader:`attribute vec4 aO;varying vec4 o;varying vec2 p;
   void main(){o=aO;p=position.xz*vec2(aO.x+aO.y+aO.z,aO.y+aO.z);
   gl_Position=projectionMatrix*viewMatrix*instanceMatrix*vec4(position,1.);}`,
  fragmentShader:`varying vec4 o;varying vec2 p;
   void main(){vec2 v=vec2(max(0.,abs(p.x)-o.x),p.y);
   float d=length(v),a=max(o.z,.65*fwidth(d));
   float k=1.-smoothstep(o.y-a,o.y+a,d);
   gl_FragColor=vec4(.001,.008,.009,k*o.w);
   #include <colorspace_fragment>
   }`});
 const M=new T.InstancedMesh(g,m,N),mat=new T.Matrix4();
 M.frustumCulled=false;M.count=0;M.renderOrder=1;R.sc.add(M);
 const trace=(x,z,u,v,r,flou,op)=>{
  if(M.count>=N||op<.004)return;
  const dx=u-x,dz=v-z,l=hyp(dx,dz),ca=l?dx/l:1,sa=l?dz/l:0;
  const a=l*.5+r+flou,b=r+flou;
  mat.set(ca*a,0,-sa*b,(x+u)*.5,0,1,0,.026,sa*a,0,ca*b,(z+v)*.5,0,0,0,1);
  forme.setXYZW(M.count,l*.5,r,flou,op);
  M.setMatrixAt(M.count++,mat);
 };
 const segment=(o,a,b,r,type)=>{
  const C=Math.cos(o.d),S=Math.sin(o.d),s=o.s;
  const h=a[1]+o.y,k=b[1]+o.y,H=Math.max(0,(h+k)/2);
  const x=o.x+s*(a[2]*C-a[0]*S),z=o.z+s*CO*(a[0]*C+a[2]*S);
  const u=o.x+s*(b[2]*C-b[0]*S),v=o.z+s*CO*(b[0]*C+b[2]*S);
  // Ombre portée et occlusion de proximité au ras de la semelle.
  trace(x+.42*s*h,z+.225*s*h,u+.42*s*k,v+.225*s*k,
    s*r,s*(.045+.085*H),type===2?.22:type===1?.26:.145);
  if(type===1)trace(x,z,u,v,s*.078,s*(.079+H*.23),.53*(1-smooth(.048,.29,H)));
 };
 R.ombres={segment,debut(ya){M.count=0;M.rotation.y=ya},
  fin(c,b,cs,sn){
   if(c.mode==='cercle'&&b.vu>.02){
    const s=c.Tj,h=b.z/s,rb=.125*s*c.gB;
    const x=b.x*cs-b.y*sn,z=b.x*sn+b.y*cs;
    const X=x+.19*b.z,Z=z+.135*b.z;
    trace(X,Z,X,Z,rb*b.vu,s*(.035+.087*h),b.vu*(.56-.30*smooth(0,1.85,h)));
   }
   M.visible=M.count>0;M.instanceMatrix.needsUpdate=forme.needsUpdate=true;
  }};
}

function anneaux(){ /* les places libres, en pointillé sur l'herbe ; et sous ton joueur, un cercle plein bordé de sombre (opacité de 2 à 3) */
  const N=40,g=new T.PlaneGeometry(2,2).rotateX(-PI/2),a=new T.InstancedBufferAttribute(new Float32Array(N*4),4);g.setAttribute('aC',a);
  const m=new T.ShaderMaterial({transparent:true,depthWrite:false,uniforms:{t:R.u.uTemps},vertexShader:'attribute vec4 aC;varying vec4 c;varying vec2 p;void main(){c=aC;p=position.xz;gl_Position=projectionMatrix*viewMatrix*instanceMatrix*vec4(position,1.);}',
   fragmentShader:`varying vec4 c;varying vec2 p;uniform float t;void main(){float r=length(p),w=fwidth(r)*1.1;
     if(c.a>1.5){float b=smoothstep(.62-w,.62+w,r)*(1.-smoothstep(1.-2.*w,1.,r)),v=smoothstep(.72-w,.72+w,r)*(1.-smoothstep(.90-w,.90+w,r));gl_FragColor=vec4(mix(vec3(.004,.03,.012),c.rgb,v),(c.a-2.)*max(b*.62,v));
#include <colorspace_fragment>
     return;}
     float an=smoothstep(.77-w,.77,r)*(1.-smoothstep(.95,.95+w,r)),a=atan(p.y,p.x)/6.2831853*10.+t*.35;
     gl_FragColor=vec4(c.rgb,c.a*an*(1.-smoothstep(.27,.33,abs(fract(a)-.5))));\n#include <colorspace_fragment>\n}`});
  const M=R.ann=new T.InstancedMesh(g,m,N);M.frustumCulled=false;M.renderOrder=2;R.sc.add(M);R.annC=a}

function numeros(){ /* le numéro dans le dos */
  const cv=document.createElement('canvas');cv.width=1024;cv.height=512;const x=cv.getContext('2d');x.fillStyle='#000';x.fillRect(0,0,1024,512);x.font='900 116px "Sofia Sans Condensed"';x.textAlign='center';x.lineJoin='round';x.lineWidth=24;x.strokeStyle='#0f0';x.fillStyle='#ff0';for(let i=0;i<31;i++){const X=(i%8)*128+64,Y=(i>>3)*128+104;x.strokeText(i+1,X,Y);x.fillText(i+1,X,Y)}
  x.font='800 50px "Sofia Sans Condensed"';x.lineWidth=9;x.strokeText('COACH',960,466,122);x.fillText('COACH',960,466,122); /* la dernière case : le dos du coach */
  const t=new T.CanvasTexture(cv);t.anisotropy=8;const N=48,g=new T.PlaneGeometry(1,1,6,1),p=g.attributes.position;for(let i=0;i<p.count;i++)p.setZ(i,-Math.pow(p.getX(i)*1.35,2)*.22);const a=new T.InstancedBufferAttribute(new Float32Array(N*4),4),o=new T.InstancedBufferAttribute(new Float32Array(N*3),3);g.setAttribute('aN',a);g.setAttribute('aO',o);
  const m=new T.ShaderMaterial({transparent:true,depthWrite:false,polygonOffset:true,polygonOffsetFactor:-4,polygonOffsetUnits:-4,uniforms:{uNum:{value:t}},vertexShader:'attribute vec4 aN;attribute vec3 aO;varying vec2 u;varying vec3 c,o;void main(){o=aO;float i=aN.w;u=(vec2(mod(i,8.),3.-floor(i/8.))+uv)/vec2(8.,4.);c=aN.rgb;gl_Position=projectionMatrix*modelViewMatrix*instanceMatrix*vec4(position,1.);}',
    fragmentShader:'varying vec2 u;varying vec3 c,o;uniform sampler2D uNum;void main(){vec2 a=texture2D(uNum,u).rg;if(a.g<.02)discard;gl_FragColor=vec4(mix(o,c,a.r),a.g);\n#include <colorspace_fragment>\n}'});
  const M=R.num=new T.InstancedMesh(g,m,N);M.frustumCulled=false;M.renderOrder=3;R.sc.add(M);R.numC=a;R.numO=o}

function confettis(){const N=260,M=R.conf=new T.InstancedMesh(new T.PlaneGeometry(.62,.38),new T.MeshBasicMaterial({side:T.DoubleSide}),N);M.count=0;M.frustumCulled=false;R.sc.add(M);M.setColorAt(0,col('#fff'));R.cf=[]}

function poudres(){ /* craie soulevée, ou brins coupés : des points doux */
  const N=300,g=new T.BufferGeometry();g.setAttribute('position',new T.BufferAttribute(new Float32Array(N*3),3));g.setAttribute('aP',new T.BufferAttribute(new Float32Array(N*3),3));
  const m=new T.ShaderMaterial({transparent:true,depthWrite:false,uniforms:{e:{value:1}},vertexShader:'attribute vec3 aP;uniform float e;varying float a,v;void main(){vec4 q=modelViewMatrix*vec4(position,1.);a=aP.y;v=aP.z;gl_Position=projectionMatrix*q;gl_PointSize=aP.x*e/-q.z;}',fragmentShader:'varying float a,v;void main(){float r=length(gl_PointCoord-.5)*2.;gl_FragColor=vec4(v>0.?mix(vec3(.24,.62,.30),vec3(.62,.84,.40),v):vec3(1.),a*(1.-smoothstep(.55,1.,r)));}'});
  const M=R.poudre=new T.Points(g,m);M.frustumCulled=false;M.renderOrder=4;M.visible=false;R.sc.add(M);R.pd=[]}

/* l'arrosage : un arroseur de chaque côté, entre le cercle et le bord de l'écran. Un seul jet chacun, diffus, qui fait un tour
   complet au ralenti. L'eau partie plus tôt est déjà plus loin : le jet se courbe. Derrière lui, la brume reste un instant en l'air */
const EAU={x:11.9,r:9.2,tour:12,h:.96};
function jets(){
  const g=new T.InstancedBufferGeometry(),q=new T.PlaneGeometry(2,2),n=x=>x.toFixed(4);g.index=q.index;g.setAttribute('position',q.attributes.position);g.setAttribute('cote',new T.InstancedBufferAttribute(new Float32Array([-1,1]),1));g.instanceCount=2;
  const m=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,uniforms:{t:R.u.uTemps,k:{value:0},mots:{value:[0,1,2,3].map(()=>new T.Vector2(99,99))},demi:{value:new T.Vector2(1,1)}},vertexShader:`attribute float cote;varying vec2 q;varying float s;
   void main(){s=cote;q=position.xy*${n(EAU.r*1.25)};gl_Position=projectionMatrix*viewMatrix*vec4(cote*${n(EAU.x)}+q.x,${n(LEV+.5)},q.y,1.);}`,
   fragmentShader:`varying vec2 q;varying float s;uniform float t,k;uniform vec2 mots[4],demi;const float TOUR=6.2831853;
   float h1(vec2 p){vec3 a=fract(vec3(p.xyx)*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
   vec2 h2(vec2 p){vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));a+=dot(a,a.yzx+33.33);return fract((a.xx+a.yz)*a.zy);}
   float bruit(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);return mix(mix(h1(i),h1(i+vec2(1.,0.)),f.x),mix(h1(i+vec2(0.,1.)),h1(i+vec2(1.,1.)),f.x),f.y);}
   /* de fines gouttes, étirées dans le sens du jet, une par case au plus */
   float gouttes(vec2 p,float g0,float g1,float part){vec2 i=floor(p),r=h2(i+s*7.);vec2 e=fract(p)-.28-.44*r;float d=length(vec2(e.x,e.y*.6)),g=mix(g0,g1,h1(i*1.7+3.)),w=fwidth(p.y);return (1.-smoothstep(g-w,g+w,d))*step(1.-part,h1(i+9.));}
   void main(){
    float por=${n(EAU.r)}*(.25+.75*k);
    /* le jet part du bec, monte un peu et retombe */
    vec2 d=q+vec2(0.,${n(EAU.h*.866)}*k);float u0=length(d)/por;d.y+=max(0.,u0*(1.-u0))*${n(4*.9*.866)}*k;
    float r=length(d),u=r/por;if(u>1.24)discard;
    /* a : l'angle entre ce point et le jet. Positif devant lui, négatif derrière */
    float a=mod(atan(d.y,d.x)-t*TOUR/${n(EAU.tour)}+.58*pow(u,1.2)+TOUR*.5,TOUR)-TOUR*.5,der=max(0.,-a),ou=.040+.105*u;
    float devant=exp(-a*a/(ou*ou));
    /* le jet : un éventail, serré au bec et ouvert au bout, où l'eau file vers l'extérieur */
    float tr=bruit(vec2(a*24.,r*.60-t*1.6))*.6+bruit(vec2(a*52.+9.,r*1.15-t*2.5))*.4;
    float jet=(a>0.?devant:exp(-pow(der/(ou*2.3),1.4)))*(1.-smoothstep(.50,1.06,u+(tr-.5)*.22))*mix(.95,.52,smoothstep(.04,.62,u))*(.60+.60*tr);
    /* la brume : elle flotte derrière le jet, puis retombe */
    float nu=bruit(d*.62+vec2(t*.11,-t*.07)+s*3.)*.62+bruit(d*1.45+vec2(-t*.16,t*.06)+5.)*.38;
    float brume=(a>0.?devant:exp(-der*1.55))*smoothstep(.10,.60,u)*(1.-smoothstep(.62,1.14,u+(nu-.5)*.42))*(.18+.78*nu);
    float gt=gouttes(vec2(a*r*1.9,r*1.9-t*3.9),.060,.125,.55)*smoothstep(.22,.60,jet+brume*.4)*smoothstep(.20,.42,u)*(1.-smoothstep(1.,1.12,u));
    float al=1.-(1.-jet*.92)*(1.-brume*.66)*(1.-gt*.95);
    /* l'herbe mouillée brille un moment après le passage */
    vec2 c=q*1.7,i=floor(c),h=h2(i+s*3.);float ros=(1.-smoothstep(.05,.11,length(fract(c)-.25-.5*h)))*step(.70,h1(i+2.))*(.5+.5*sin(t*1.9+h.x*40.))*exp(-der*.62)*step(.25,der)*smoothstep(.14,.30,u)*(1.-smoothstep(.86,1.,u));
    al=max(al,ros*.55)*smoothstep(.55,.75,r)*smoothstep(0.,.25,k);
    /* elle s'estompe autour des mots des quatre boutons, qui restent lisibles */
    for(int i=0;i<4;i++)al*=smoothstep(0.,1.5,length(max(abs(q+vec2(s*${n(EAU.x)},0.)-mots[i])-demi,0.)));
    gl_FragColor=vec4(mix(vec3(.78,.92,.97),vec3(1.),clamp(jet+gt+ros,0.,1.)),al);
    #include <colorspace_fragment>
   }`});
  const M=R.eau=new T.Mesh(g,m);M.frustumCulled=false;M.visible=false;M.renderOrder=4;R.sc.add(M)}

/* le jardinier : le même, qu'il trace les lignes ou qu'il tonde */
const JARDINIER=()=>({x:0,y:0,d:0,vx:0,vy:0,ph:3.1,s:{x:1},peau:'#f0c6a2',ch:'#8d8d8d',cf:11,sh:'#3b2f28',role:'traceur',gr:1,cote:1,cha:0,ten:{m:'#f1e9d4',f:'#33445a',s:'#33445a',l:'#33445a',c:'#33445a',b:'#33445a',n:'#33445a',p:0}});

/* ---------- la caméra --------------------------------------------------------------- */
/* une vue : point visé (x,z), pixels par mètre, tour (ya), focale, place à l'écran cy. Longue focale : aucun effet de fuite */
Object.assign(PF.terrain,{
 vue(){
  const c=this,W=c.W,k=W/390,f=2400*k,z=c.zone;
  /* la tonte : tout le terrain couché, avec la place du conducteur au-dessus de la ligne du haut */
  if(c.tond&&!c.tond.part){const p=Math.min(W/116,z.h/85);return{x:0,z:0,pxm:p,ya:PI/2,f,cy:z.y+Math.max((z.h-68*p)/2,12*p)+34*p}}
  /* tout le terrain : couché, pour remplir la largeur */
  if(c.vueLarge)return{x:0,z:0,pxm:Math.min(W/119,z.h/78),ya:PI/2,f,cy:z.y+z.h/2};
  /* le cercle, entre les quatre boutons. En haut, la place d'un joueur debout ; en bas, celle de ses pieds.
     Le traceur de lignes est seul : on ne garde que la place qu'il lui faut là où il est, et la vue s'approche quand il descend */
  const debout=c.mode==='cercle'||c.traceur,t=c.taille(),libre=c.mode==='horloge'?.75:.5,y=c.traceur&&!c.traceur.part?Math.cos(c.arc*TAU-.80*c.Tj/RAYON)*RAYON:0,
   ha=c.mode==='cercle'?(c.moi?.role==='rond'&&c.moi.toi?2.24:1.60)*t*SI:c.traceur?Math.max(libre,y+1.60*t*SI-RAYON):libre,ba=c.mode==='cercle'?.24*t:c.traceur?Math.max(libre,.24*t-y-RAYON):libre,l=RAYON+(debout?.40*t:.3);
  const p=Math.min(z.h/(2*RAYON+ha+ba),W*(debout?.335:.325)/l),v={x:0,z:0,pxm:p,ya:0,f,cy:z.y+z.h/2+(ha-ba)/2*p};
  if(c.mode==='horloge'&&c.coupB&&c.coupB.p>1&&c.coupB.nous)v.pxm*=1.045;
  return v},
 /* à l'ouverture, on arrive du ciel, sur tout le terrain, et on plonge sur le rond central */
 monteCam(){const c=this,v=c.vue(),s=(a,b,k=13,r=7.1)=>{const q=new Spring(a,k,r);q.t=b;return q};
  c.V={x:s(v.x,v.x),z:s(v.z,v.z),pxm:s(v.pxm*.30,v.pxm,8,5.5),ya:s(v.ya-.42,v.ya,8,5.5),f:s(v.f,v.f),cy:s(v.cy,v.cy)}},
 camera(dt){
  const c=this,v=c.vue(),V=c.V;if(c.tond&&!c.tond.part)c.vueT=v.pxm;for(const k in V){V[k].t=v[k];if(k!=='ya'&&k!=='f'){V[k].k=13;V[k].c=7.1}V[k].step(dt)}
  const ya=V.ya.x,D=V.f.x/V.pxm.x,q=R.cam,W=c.W,H=c.H,sy=Math.sin(ya),cy=Math.cos(ya),se=c.secou>.01&&!PF.still?c.secou*.34:0;
  q.position.set(V.x.x+Math.sin(c.t*61)*se,D,V.z.x+Math.sin(c.t*73+1)*se);q.up.set(-sy,0,-cy);q.lookAt(q.position.x,0,q.position.z);
  q.near=Math.max(1,D-34);q.far=D+30;const n=q.near,F=V.f.x,t=V.cy.x/F*n,b=-(H-V.cy.x)/F*n,l=W/2/F*n;q.projectionMatrix.makePerspective(-l,l,t,b,q.near,q.far);q.projectionMatrixInverse.copy(q.projectionMatrix).invert();q.updateMatrixWorld(true)},
 /* mètres → écran (h : hauteur au-dessus du sol), et retour */
 S(x,y,h=0){const c=this,V=c.V,k=V.pxm.x,s=Math.sin(V.ya.x),o=Math.cos(V.ya.x),dx=x-V.x.x,dz=y-V.z.x;return[c.W/2+(dx*o-dz*s)*k,V.cy.x+(dx*s+dz*o-h*SI)*k]},
 M(px,py){const c=this,V=c.V,k=V.pxm.x,s=Math.sin(V.ya.x),o=Math.cos(V.ya.x),a=(px-c.W/2)/k,b=(py-V.cy.x)/k;return[V.x.x+a*o+b*s,V.z.x-a*s+b*o]},

 /* la date : la hauteur où elle ne touche ni la ligne ni un joueur, même si toutes les places sont prises.
    L : demi-largeur, haut et bas de chaque ligne, pour une lettre d'un pixel */
 cadre(L,dz){
  const c=this,cer=c.mode==='cercle',s=c.grandeur(2.9)*1.04,k=2*GT/1024,e=.30,P=cer?c.places.map(p=>[Math.abs(Math.cos(p.ta)*RAYON),Math.sin(p.ta)*RAYON]):[];
  const libre=(w,a,b)=>hyp(w,a)<7.95&&hyp(w,b)<7.95&&P.every(([x,y])=>{const t=y-1.10*s; /* la tête, puis le corps */
   return hyp(Math.max(0,x-w),Math.max(0,a-t,t-b))>.28*s+e&&(x-.36*s-e>w||y+.06*s+e<a||y-.90*s-e>b)});
  for(let g=TAILLE;g>90;g-=2)for(let y=cer?0:dz;y>=(cer?-4:dz);y-=.1)if(L.every(([w,a,b])=>libre(w*g*k,y+a*g*k,y+b*g*k)))return[g,y];
  return[90,dz]},

 /* --- texte peint : jour, date et heure, ou score --- */
 peindre(){
  const c=this,T1=c.txt,lha=T1.ha,lhb=T1.hb==='chrono'?c.chronoTxt:T1.hb,cle=[T1.a,lha,lhb,T1.lim].join('|');if(cle===c.cleTxt)return;c.cleTxt=cle;c.dz=0;
  const S=1024,cv=c.cvT||(c.cvT=document.createElement('canvas'));cv.width=cv.height=S;const x=cv.getContext('2d');x.fillStyle='#000';x.fillRect(0,0,S,S);x.fillStyle='#fff';x.textAlign='center';
  const po=(p,s)=>x.font=`${p} ${s}px "Sofia Sans Condensed"`;let g=0;const lignes=(lha||'').split('<br>');
  const capH=()=>x.measureText('0').actualBoundingBoxAscent,fini=()=>{if(!c.tex){c.tex=new T.CanvasTexture(cv);c.tex.anisotropy=8;c.tex.generateMipmaps=true;c.tex.minFilter=T.LinearMipmapLinearFilter}c.tex.needsUpdate=true;R.u.uTexte.value=c.tex};
  if(T1.a&&lignes.length>1){ /* un match à venir : le jour, la date, l'heure, tous à la même taille, d'un bout à l'autre de l'année */
   po(GRAS,100);const hc=capH()/100,l=[-1,0,1].map(i=>[x.measureText(LONG[i+1]).width/200,(i*PAS-.5)*hc,(i*PAS+.5)*hc]);[g,c.dz]=c.cadre(l,c.dz);
   c.gT=g;const h=g*hc;po(GRAS,g);[...lignes,T1.a].forEach((t,i)=>x.fillText(t,S/2,S/2+h/2+(i-1)*PAS*h));return fini()}
  if(T1.a){const ref=T1.a.length<5?'10h00':T1.a;po(GRAS,300);g=300*Math.min(1.35,S*.8/x.measureText(ref).width);po(GRAS,g)}
  const cap=T1.a?capH():0,ec=34,tient=(L,w)=>{po(FIN,100);return Math.min(MOT,...L.filter(Boolean).map(q=>100*w/x.measureText(q).width))};if(T1.a)x.fillText(T1.a,S/2,S/2+cap/2);
  const l=T1.a?tient([lhb],690):tient(lignes,840),ld=T1.a?tient([lignes[0]],690):l; /* plus petits seulement si le rond n'est pas assez large */
  po(FIN,ld);if(lha){const hx=capH(),y0=T1.a?S/2-cap/2-46:S/2+hx/2+(lignes.length-1)*l*.5;lignes.forEach((q,i)=>expo(x,q,S/2,y0-(lignes.length-1-i)*l*1.02,ld))}
  if(lhb){po(FIN,l);expo(x,lhb,S/2,S/2+cap/2+ec+capH(),l)}
  fini()},

 /* --- chaque image ------------------------------------------------------------------- */
 anime3(dt){ /* ce qui bouge en plus du calcul de terrain.js : foulées, regards, ambiance, caméra */
  const c=this,b=c.b,t=c.t;c.camera(dt);
  c.eauS=lerp(c.eauS||0,c.eau?1:0,Math.min(1,dt*(c.eau?1.6:2.4)));
  const vers1=(k,x,v)=>c[k]=lerp(c[k]===undefined?x:c[k],x,1-Math.exp(-v*dt)),horl=c.mode==='horloge';
  vers1('gB',horl?1.5:1.12,4.3);vers1('usS',horl?1:0,2.4);vers1('surfS',c.vueLarge?1:0,5);
  if(c.traceur){ /* il pousse sa machine au bout du trait */
   const q=c.traceur.j||(c.traceur.j=JARDINIER()),tr=c.traceur;
   if(tr.part){ /* le cercle est fermé : il quitte le terrain par le côté */
    const v=3.4,cx=(Math.cos(q.d)>=0?1:-1)*(c.demi()+5),e=Math.atan2((-3-q.y)*.8,cx-q.x);q.d+=(((e-q.d+PI*3)%TAU)-PI)*Math.min(1,dt*2.6);
    q.vx=Math.cos(q.d)*v;q.vy=Math.sin(q.d)*v;q.x+=q.vx*dt;q.y+=q.vy*dt;if(Math.abs(q.x)>c.demi()+3)c.traceur=null}
   else{const a=c.arc*TAU-.80*c.Tj/RAYON,x=Math.sin(a)*RAYON,y=-Math.cos(a)*RAYON;
    if(tr.vu){q.vx=(x-q.x)/dt;q.vy=(y-q.y)/dt}tr.vu=1;q.x=x;q.y=y;q.d=a}}
  if(c.tond){ /* il conduit. À l'écran, sa taille ne change pas quand la vue s'approche du rond */
   const q=c.tond,j=q.j||(q.j=JARDINIER());j.x=q.x;j.y=q.y;j.d=q.cap;j.assis=Math.min(PF.tonte.u,PF.tonte.u*c.vueT/c.V.pxm.x)}
  c.fig=[...c.j];if(c.traceur)c.fig.push(c.traceur.j);if(c.co)c.fig.push(c.co);if(c.tond)c.fig.push(c.tond.j);
  for(const j of c.fig){const v=hyp(j.vx||0,j.vy||0)/c.Tj,run=smooth(.25,1.5,v),A=clamp(.12+v*.105,0,.52);j.run=lerp(j.run||0,run,Math.min(1,dt*10));j.A=lerp(j.A||0,A,Math.min(1,dt*8));j.fo=(j.fo===undefined?j.ph:j.fo)+Math.min(17,v*PI/(2*Math.max(.16,A)))*dt;
   /* Le pivot anime les pas. Seule posture() pilote les membres pendant une touche. */
   {const L=j.ge||(j.ge=[]);
    j.piv=lerp(j.piv||0,smooth(.9,3.2,Math.abs(j.vd||0))*(1-j.run),Math.min(1,dt*12));j.fo+=j.piv*11*dt;if(L.length)j.ge=L.filter(e=>t<e.tf+1.35)}
   // Préparer la réception sans attendre l'impact. L'anticipation
   // du regard diminue à proximité du contact et pendant une retenue.
   if(c.mode==='cercle'&&j.role==='rond'){
    // Seul le destinataire pressenti fait signe. Les autres s'ouvrent
    // et se mettent sur les appuis quand le ballon passe à proximité.
    const libre=b.vers!==j&&b.chez!==j&&j.arr;
    const appelle=libre&&b.cible===j&&c.j.length>2;
    const avance=appelle?Math.sin(j.d)*(b.x-j.x)-Math.cos(j.d)*(b.y-j.y):0;
    j.signal=lerp(j.signal||0,appelle?(avance>0?1:-1):0,1-Math.exp(-dt*(appelle?6.2:10)));
    const ecart=hyp(b.x-j.x,b.y-j.y)/c.Tj;
    const pret=libre&&b.m==='air'?1-smooth(.8,2.83,ecart):0;
    j.intention=lerp(j.intention||0,appelle?1:pret,1-Math.exp(-dt*6.7));
   }
   const cible=b.m==='air'&&b.vers===j;
   j.ouverture=lerp(j.ouverture||0,cible?1:0,1-Math.exp(-dt*(cible?8:5)));
   const avance=b.m==='air'?.078*smooth(.06,.32,(b.e?.tc??t)-t):0;
   const a=Math.atan2(b.y-j.y+(avance?(b.y1-b.y0)*avance/b.T:0),b.x-j.x+(avance?(b.x1-b.x0)*avance/b.T:0))-j.d;let q=((a%TAU)+TAU+PI)%TAU-PI;q=clamp(q,-1.2,1.2)*(1-smooth(1.7,PI,Math.abs(q)))*(b.m==='tenu'&&b.chez===j?0:smooth(.5,1.6,hyp(b.x-j.x,b.y-j.y)));if(j===c.co)q=clamp(q*.6,-.55,.55);
   // Coup d'œil au partenaire pendant la montée. En fin de course
   // le ballon redevient prioritaire, y compris sur une passe directe.
   let regardPartenaire=0;
   if(c.mode==='cercle'&&cible&&b.cible&&b.T>.645&&b.e?.n!=='aveugle'){
    const a=Math.atan2((b.cible.y-j.y)/CO,b.cible.x-j.x)-j.d;
    const angle=Math.atan2(Math.sin(a),Math.cos(a));
    regardPartenaire=.92*smooth(.018,.19,b.t)*(1-smooth(b.T-.49,b.T-.295,b.t))*
     (1-smooth(1.48,2.4,Math.abs(angle)));
    q=lerp(q,clamp(angle,-1.02,1.02),regardPartenaire);
   }
   /* la tête, les bras et le regard vers le haut prennent leur élan eux aussi */
   j.vh=(j.vh||0)+((q-(j.hd||0))*81-18*(j.vh||0))*dt;j.hd=(j.hd||0)+j.vh*dt;
   j.eqs=lerp(j.eqs||0,b.vers===j&&b.m==='air'||b.chez===j&&b.m==='tenu'?1:0,Math.min(1,dt*7));const distance=hyp(b.x-j.x,b.y-j.y)/c.Tj;
   const regard=clamp(Math.atan2((b.z+(avance?avance*(b.vz-b.g*(b.t+avance*.5)):0))/c.Tj-1.08,.64+distance),-.48,.6);
   j.lev=lerp(j.lev||0,c.mode==='cercle'?regard*(1-regardPartenaire):.6*smooth(1.35,2.1,b.z/c.Tj),1-Math.exp(-9*dt));
   j.oc=lerp(j.oc===undefined?(j.cha?1:0):j.oc,j.cha?1:0,Math.min(1,dt*6));
   /* son attitude : 0 prêt, 1 mains sur les hanches, 2 il sautille, 3 bras croisés, 4 mains dans les poches. Il passe de l'une à l'autre sans à-coup */
   if(j.attT===undefined||t>j.attT){j.attT=t+3+Math.random()*5;const q=Math.random();j.attitude=j===c.co?(j.attT+=4,j.attitude===4?3:4):j.role==='file'?(q<.4?1:q<.7?3:2):q<.45?0:q<.7?2:q<.9?1:3}
   const at=c.traceur&&j===c.traceur.j?1:j.role==='rond'&&(b.vers===j||b.chez===j)?0:j.attitude;j.aw=j.aw||[0,1,2,3,4].map(i=>i===at?1:0);for(let i=0;i<5;i++)j.aw[i]+=((i===at?1:0)-j.aw[i])*Math.min(1,dt*7)}
  /* confettis */
  for(const q of R.cf){q.t+=dt;const f=Math.exp(-1.5*dt);q.vx*=f;q.vz*=f;q.vy=Math.max(-2.6*q.e,q.vy-13*q.e*dt);q.x+=(q.vx+Math.sin(q.t*4+q.r)*1.1*q.e)*dt;q.y+=q.vy*dt;q.z+=q.vz*dt;if(q.y<.06){q.y=.06;q.pose=1}}R.cf=R.cf.filter(q=>q.t<q.d);
  /* poussière de craie */
  for(const q of R.pd){q.t+=dt;const f=Math.exp(-2.1*dt);q.vx*=f;q.vz*=f;q.vy-=q.leger?0:11*dt;q.vy*=Math.exp(-.9*dt);q.x+=q.vx*dt;q.y=Math.max(.12,q.y+q.vy*dt);q.z+=q.vz*dt}R.pd=R.pd.filter(q=>q.t<q.d);
  // Intégrer la vitesse angulaire au lieu de réinterpréter l'angle
  // accumulé sur un autre axe quand le ballon repart de côté.
  if(c.mode==='cercle'){
   const rotation=c.rotation||(c.rotation=new T.Quaternion());
   const axe=c.axeB||(c.axeB=new T.Vector3()),delta=c.deltaB||(c.deltaB=new T.Quaternion());
   const vitesse=b.m==='air'?b.da:b.m==='tenu'?.55*Math.sin(t*5):b.m==='perdu'?b.da:0;
   if(vitesse){
    if(b.m==='air'&&b.axeVol!==undefined){
     // Axe de rétro ou de lift dans le même repère incliné que le joueur.
     const x=Math.sin(b.axeVol)*b.sens,z=-Math.cos(b.axeVol)*b.sens;
     axe.set(x,z*SI+b.rotation*CO,z*CO-b.rotation*SI).normalize();
    }else axe.set(Math.sin(b.dir),0,-Math.cos(b.dir)).normalize();
    const amorti=b.m==='air'?Math.exp(-.164*b.t):1;
    rotation.premultiply(delta.setFromAxisAngle(axe,vitesse*amorti*dt)).normalize()
   }
  }
  /* le ballon du cercle roule vraiment */
  if(b.m==='horl'){const p=c.bv||(c.bv={x:b.x,y:b.y}),dx=b.x-p.x,dz=b.y-p.y,l=hyp(dx,dz);c.qB=c.qB||new T.Quaternion();if(l>1e-6&&l<4){const w=c.wB||(c.wB=new T.Vector3());w.set(dz/l,0,-dx/l);c.qB.premultiply((c.qD||(c.qD=new T.Quaternion())).setFromAxisAngle(w,Math.min(1.1,l/(.125*c.Tj*c.gB)*(b.z>1?.35:1))))}p.x=b.x;p.y=b.y;
   /* avant de tirer, il tourne sur place */
   if(b.toupie){const l=hyp(b.x,b.y)||1;c.wB=c.wB||new T.Vector3();c.wB.set(-b.y/l,0,b.x/l);c.qB.premultiply((c.qD||(c.qD=new T.Quaternion())).setFromAxisAngle(c.wB,b.toupie*dt))}}},
 confettis(n){const c=this;for(let i=0;i<n*1.3&&R.cf.length<258;i++){const a=Math.random()*TAU,x=Math.cos(a)*11,z=Math.sin(a)*9;R.cf.push({x,z,y:.5,vx:-Math.cos(a)*rnd(4,13),vz:-Math.sin(a)*rnd(4,13),vy:rnd(9,17),r:Math.random()*6,a:Math.random()*6,t:0,e:1,d:rnd(3.4,5.2),k:[c.kit.j.m,c.kit.j.f,c.kit.j.m,'#ffd84a'][i&3]})}},
 /* --- poussière de craie : une bouffée, ou tout le score qui éclate --- */
 poudre(n,f){for(let i=0;i<n&&R.pd.length<300;i++)R.pd.push(Object.assign({t:0},f(i)))},
 gerbe(n,k){
  const c=this,S=48,p=c.cvP||(c.cvP=document.createElement('canvas'));p.width=p.height=S;const x=p.getContext('2d',{willReadFrequently:true}),L=[];x.drawImage(c.cvT,0,0,S,S);const d=x.getImageData(0,0,S,S).data;for(let i=0;i<S*S;i++)if(d[i*4]>90)L.push(i);if(!L.length)return;
  c.poudre(n,()=>{const i=L[Math.random()*L.length|0],X=((i%S+Math.random())/S-.5)*2*GT,Z=(((i/S|0)+Math.random())/S-.5)*2*GT+(c.dz||0),l=hyp(X,Z)+.4,f=rnd(2.5,8)*k;return{x:X,y:.2,z:Z,vx:X/l*f+rnd(-1,1),vz:Z/l*f+rnd(-1,1),vy:rnd(3.5,11)*k,s:rnd(.25,.75),d:rnd(.8,1.7),a:rnd(.5,.95)}})},

 draw(){
  if(R.plat){this.aplat();return}
  const c=this,t=c.t,u=R.u,gl=R.gl,k=c.V.pxm.x;JEU.value=c.mode==='cercle'?1:0;TRAIT.value=(c.trait||1.15)*(1-.5*(c.tondS||0))/k; /* le tracteur est petit : son contour est plus fin */
  /* pelouse : sur l'accueil, le tour du terrain et les surfaces passeraient derrière les textes */
  {const x=c.traitS.x,f=(a,b)=>clamp((x-a)/(b-a));
   {const e=smooth(.098,.17,x);drapeaux(c,(c.vueLarge?e*(1+.28*Math.sin(e*PI)):1)*(c.surfS>.03?c.surfS:0))}
   /* club tout neuf : le tour, puis la ligne du milieu et les surfaces. Le rond central attend le premier match */
   if(c.vueLarge)u.uTrait.value.set(f(.25,.5),0,f(0,.245),f(.5,.99));else{const e=Math.max(c.surfS,c.tondS||0);u.uTrait.value.set(f(0,.35),x>.2?Math.min(1,x*1.3):0,f(.25,.7)*e,f(.6,1)*e)}
   const s=c.vueLarge?Math.max(.001,f(.62,.85)):1;R.buts.forEach(b=>{b.visible=s>.02&&c.surfS>.3;b.scale.setScalar(s);b.rotation.x=c.vueLarge?0:-COUCHE})}
  if(c.tond)u.uTond.value.x=c.tond.d%PF.tonte.l;u.uTond.value.y=c.tondS||0;u.uTond.value.z=(c.zone.y-c.V.cy.x)/k;
  u.uTemps.value=t;u.uArc.value=c.arc;u.uFait.value.set(c.fait||0,c.usS||0);u.uOnde.value.set(c.onde?c.onde.r:0,c.onde?c.onde.f:0);u.uLw.value=(c.vueLarge?.9:lerp(1.6,.95,c.tondS||0))/k;u.uTrou.value=c.trou*RAYON*.985;u.uPx.value=1/k;u.uCap.value.set(Math.cos(c.V.ya.x),Math.sin(c.V.ya.x));
  c.peindre();u.uTxt.value.set(GT,1,c.dz||0,c.vueLarge?0:1);u.uTxtP.value=c.txt.a||c.txt.ha?c.txt.p:0;

  /* joueurs */
  const G=R.G;G.vide();R.H.vide();let nn=0;const m4=c.m4||(c.m4=new T.Matrix4()),q4=c.q4||(c.q4=new T.Quaternion()),v3=c.v3||(c.v3=new T.Vector3()),e3=c.e3||(c.e3=new T.Vector3());
  const b=c.b,fin=c.Tj*k>15;
  /* les personnages se tiennent droits à l'écran, même quand le terrain est couché : on les pose dans le repère de l'écran */
  const ya=c.V.ya.x,cs=Math.cos(ya),sn=Math.sin(ya),ici=(x,z)=>[x*cs-z*sn,x*sn+z*cs],P3=(x,h,z)=>{const[X,Z]=ici(x,z);return pose3(X,h,Z)};for(const m of[G.M,G.B,R.H.M,R.H.B,R.num])m.rotation.y=ya;
  R.ombres.debut(ya);
  const volumes=c.mode==='cercle'&&b.vu>.02?volumesBallon(c,b,cs,sn):null;
  c.fig.forEach(j=>{if(j.w&&t<j.w)return;const assis=!!j.assis,s=assis?j.assis*smooth(0,.6,c.tondS):c.Tj*Math.max(.04,j.s.x)*(j.gr||1),trace=!!c.traceur&&j===c.traceur.j,seul=trace||assis,coach=j===c.co,d=j.d+ya;let[jx,jz]=ici(j.x,j.y);
   const tr=assis&&!PF.still?Math.sin(t*41)*.018:0;if(assis){tondeuse(G,jx,jz,d,s,c.tond.d/s,tr);jx-=Math.cos(d)*.36*s;jz-=Math.sin(d)*.36*s}
   const o={aw:assis?null:j.aw,coach,assis,x:jx,z:jz,y:assis?tr:0,d,s,t,id:j.ph,run:j.run||0,ph:j.fo||0,A:j.A||0,eq:j.eqs||0,piv:j.piv||0,hd:assis?.42*Math.sin(t*.8)*smooth(-.2,.6,Math.sin(t*.37)):trace?0:j.hd,leve:seul?0:j.lev||0,peau:j.peau,ch:j.ch,cf:j.cf,ba:j.ba,traits:j.traits,corpulence:j.corpulence,epaules:j.epaules,sh:j.sh,ten:j.ten,cha:j.oc||0,gant:j.ten.g,cap:j.cap,fin:fin||assis,pousse:trace};
   if(volumes&&Math.abs(j.x-b.x)<2.4*s&&Math.abs(j.y-b.y)<3*s)o.volume=volumes.ajouter;
   if(c.mode==='cercle'&&j.role==='rond')o.ombre=R.ombres.segment;
   posture(c,j,o);corps(o);
   if(!seul&&nn<47){{const[r,h,f]=o.axe,q=(coach?.33:.225)*s,l=(coach?.33:.235)*s;m4.set(r[0]*q,h[0]*l,f[0]*q,o.dos[0],r[1]*q,h[1]*l,f[1]*q,o.dos[1],r[2]*q,h[2]*l,f[2]*q,o.dos[2],0,0,0,1);R.num.setMatrixAt(nn,m4)}const T1=j.ten,q=j.oc>.5,k=C(q?'#14211a':T1.n),b=C(q?T1.z:T1.m);R.numC.setXYZW(nn,k.r,k.g,k.b,coach?31:(j.num-1)%31);R.numO.setXYZ(nn,b.r,b.g,b.b);nn++}
   if(trace)machine(G,{x:jx,y:jz,d},s)});
  if(c.eauS>.02)for(const s of[-1,1]){const h=EAU.h*c.eauS-.10,x=s*EAU.x,a=t*TAU/EAU.tour,bx=Math.cos(a),bz=Math.sin(a); /* le pied, la tête, puis le bec qui tourne */
   G.seg(...P3(x,0,0),...P3(x,.10,0),.46,.40,C('#232b30'),1,0,0,1,.3);G.seg(...P3(x,.1,0),...P3(x,h,0),.19,.17,C('#4a565c'),1,0,0,1,.4);
   G.seg(...P3(x-bx*.10,h+.08,-bz*.10),...P3(x+bx*.62,h+.20,bz*.62),.17,.10,C('#ffc21f'),1,0,0,1,.6);G.seg(...P3(x,h+.02,0),...P3(x,h+.12,0),.24,.22,C('#2f393f'),1,0,0,1,.5)}
  G.fin();R.H.fin();R.num.count=nn;R.num.instanceMatrix.needsUpdate=true;R.numC.needsUpdate=R.numO.needsUpdate=true;
  /* anneaux : les places libres */
  let na=0;const pose=(x,z,r,h,a)=>{if(na>=40)return;m4.makeScale(r,1,r);m4.setPosition(x,.05,z);R.ann.setMatrixAt(na,m4);const q=C(h);R.annC.setXYZW(na,q.r,q.g,q.b,a);na++};
  for(const j of c.j)if(j.toi&&!(j.w&&t<j.w)&&!j.sort){const e=.17*c.Tj;pose(j.x-e*sn,j.y-e*cs,.53*c.Tj*(j.gr||1)*Math.max(.04,j.s.x),VERT,2+clamp(j.s.x))}
  if(c.mode==='cercle'){const ap=clamp(c.t*4.5-.9);c.places.forEach((p,i)=>{if(!p.q){const[x,z]=c.xy(p);pose(x,z,Math.min(TAU*RAYON/c.places.length*.40,1.08)*(1+.05*Math.sin(t*3+i)),'#ffffff',ap*.98)}})}
  R.ann.count=na;R.ann.instanceMatrix.needsUpdate=true;R.annC.needsUpdate=true;
  /* ballon */
  const B=R.ballon,rb=.125*c.Tj*c.gB;B.visible=b.vu>.02;const h=rb+b.z;
  B.position.set(b.x,h*CO+LEV+.02+(b.p||0)*SI,b.y-(h-(b.m==='horl'?rb:0))*SI);B.scale.setScalar(rb*b.vu);
  if(volumes)volumes.placer(B);
  // Même centre corrigé pour la balle et son ombre sur les joueurs.
  OCC.value.set(B.position.x,B.position.y,B.position.z,volumes?rb*b.vu:0);
  R.ombres.fin(c,b,cs,sn);
  if(b.m==='horl'&&c.qB)B.quaternion.copy(c.qB);else if(c.mode==='cercle'&&c.rotation)B.quaternion.copy(c.rotation);else{q4.setFromAxisAngle(v3.set(-Math.sin(b.dir),0,Math.cos(b.dir)).negate(),b.a);B.quaternion.copy(q4)}
  R.ballonB.visible=B.visible;R.ballonB.position.copy(B.position);R.ballonB.scale.setScalar(rb*b.vu+TRAIT.value*b.vu);
  /* confettis */
  R.cf.forEach((q,i)=>{e3.setScalar(q.e*clamp((q.d-q.t)*2.5));q4.setFromEuler(new T.Euler(q.pose?-PI/2:q.t*6+q.r,q.a+q.t*(q.pose?0:3),q.pose?q.a:q.t*4));R.conf.setMatrixAt(i,m4.compose(v3.set(q.x,q.y*CO+LEV+2,q.z-q.y*SI),q4,e3));R.conf.setColorAt(i,C(q.k))});R.conf.count=R.cf.length;R.conf.instanceMatrix.needsUpdate=true;R.conf.instanceColor.needsUpdate=true;
  /* craie en l'air, et arrosage */
  {const p=R.poudre.geometry.attributes.position,a=R.poudre.geometry.attributes.aP;R.pd.forEach((q,i)=>{const f=q.t/q.d;p.setXYZ(i,q.x-q.y*SI*sn,q.y*CO+LEV+2,q.z-q.y*SI*cs);a.setXYZ(i,q.s*(q.leger?1+1.1*f:1-.35*f),q.a*(1-f*f)*Math.min(1,q.t*14),q.v||0)});R.poudre.geometry.setDrawRange(0,R.pd.length);R.poudre.visible=R.pd.length>0;p.needsUpdate=a.needsUpdate=true;R.poudre.material.uniforms.e.value=c.V.f.x*gl.getPixelRatio()}
  R.eau.visible=c.eauS>.02;if(R.eau.visible){const e=R.eau.material.uniforms,z=c.zone,B=PF.rac;e.k.value=c.eauS;e.demi.value.set(30/k,12/k);e.mots.value.forEach((v,i)=>v.set(...c.M(i%2?c.W-B.x:B.x,(i<2?z.y+B.y:z.y+z.h-B.y)+B.mot)))}
  gl.render(R.sc,R.cam)},
});
const GT=9.3; /* demi-côté du carré de texte, en mètres */
const GRAS=600,FIN=500; /* l'épaisseur des lettres : la date et le score, puis les petits mots autour */
/* la plus longue date de l'année fixe la taille pour toutes les autres : c'est la plus grande où elle tient, de 5 à 30 places.
   PAS : l'écart entre deux lignes, en hauteurs de chiffre */
const LONG=['Aujourd’hui','30 septembre','04h40'],TAILLE=166,PAS=1.52;
/* pendant un match, les mots autour du score : à l'écran, la même taille que la date avant le match */
const MOT=127;
/* « 1ʳᵉ », « 2ᵉ » : les petites lettres sont dessinées en haut, la police ne les a pas */
function expo(x,q,X,Y,l){const m=q.match(/^(.*?\d)([ʳᵉ]+)(.*)$/);if(!m){x.fillText(q,X,Y);return}const g=x.font,p=g.replace(/\d+(\.\d+)?px/,l*.62+'px'),e=m[2].replace('ʳ','r').replace('ᵉ','e'),a=x.measureText(m[1]).width,b=x.measureText(m[3]).width;x.font=p;const w=x.measureText(e).width;const x0=X-(a+w+b)/2;x.textAlign='left';x.fillText(e,x0+a,Y-l*.27);x.font=g;x.fillText(m[1],x0,Y);x.fillText(m[3],x0+a+w,Y);x.textAlign='center'}

function machine(G,j,s){ /* la machine à tracer : cuve rouge, bouchon, poignées, quatre roues */
  const F=[Math.cos(j.d),Math.sin(j.d)],r=[-F[1],F[0]],p=(a,h,f)=>{const dz=(r[1]*a+F[1]*f)*s;return[j.x+(r[0]*a+F[0]*f)*s,h*s*CO+dz*SI+LEV,j.y+dz*CO-h*s*SI]},q=(a,b,ra,rb,k,pl=1,bo=1)=>G.seg(...a,...b,ra*s,rb*s,C(k),r[0],r[1]*SI,r[1]*CO,pl,bo);
  q(p(0,.24,.52),p(0,.24,.86),.155,.165,'#e02a3f',1,.5);q(p(0,.40,.70),p(0,.45,.70),.075,.070,'#ffffff',1,.4);q(p(-.11,.27,.60),p(-.11,.27,.80),.075,.075,'#ff5a6b',1,.3);
  for(const g of[-1,1]){q(p(g*.15,.72,.36),p(g*.13,.26,.56),.024,.024,'#dfe6e2');for(const f of[.50,.90])q(p(g*.17,.10,f),p(g*.215,.10,f),.095,.095,'#1c2622',1,.2)}
  q(p(-.15,.72,.36),p(.15,.72,.36),.028,.028,'#1c2622');q(p(0,.12,.98),p(0,.05,1.03),.055,.070,'#ffffff',1,.4)}

/* le tracteur-tondeuse. a : vers sa droite, h : la hauteur, f : devant lui ; le point (0,0,0) est au sol, sous le milieu de la lame.
   Les roues tournent vraiment : w est le chemin parcouru ; tr : le moteur le fait trembler un peu */
function tondeuse(G,X,Z,d,s,w,tr){
  const F=[Math.cos(d),Math.sin(d)],r=[-F[1],F[0]];
  const p=(a,h,f)=>{const dz=(r[1]*a+F[1]*f)*s,hh=(h+tr)*s;return[X+(r[0]*a+F[0]*f)*s,hh*CO+dz*SI+LEV,Z+dz*CO-hh*SI]};
  /* long : une pièce qui va d'avant en arrière ; large : une pièce qui va d'un côté à l'autre */
  const long=(a,b,ra,rb,k,pl=1,bo=1,tt=1)=>G.seg(...a,...b,ra*s,rb*s,C(k),r[0],r[1]*SI,r[1]*CO,pl,bo,tt),large=(a,b,ra,rb,k,pl=1,bo=1,tt=1)=>G.seg(...a,...b,ra*s,rb*s,C(k),F[0],F[1]*SI,F[1]*CO,pl,bo,tt);
  const ROUGE='#d71932',SOMBRE='#a80f24',NOIR='#1c2622',GRIS='#46545b',CREME='#f3efe2';
  /* la lame, sous son capot, et le châssis */
  large(p(-.40,.09,.08),p(.40,.09,.08),.215,.215,NOIR,.40);large(p(-.40,.13,.08),p(.40,.13,.08),.200,.200,SOMBRE,.30,1,0);long(p(0,.27,-.44),p(0,.27,.58),.13,.13,GRIS,1,.4);
  for(const g of[-1,1])for(const[f,R0,e,a]of[[-.42,.25,.17,.26],[.50,.155,.12,.25]]){ /* les roues : le pneu, la jante, cinq boulons, le moyeu */
    large(p(g*a,R0,f),p(g*(a+e),R0,f),R0,R0,NOIR,1,.22);large(p(g*(a+e),R0,f),p(g*(a+e+.030),R0,f),R0*.56,R0*.52,CREME,1,.2);
    for(let i=0;i<5;i++){const b=i*TAU/5-w/R0,y=R0+Math.sin(b)*R0*.33,x=f+Math.cos(b)*R0*.33;large(p(g*(a+e+.035),y,x),p(g*(a+e+.045),y,x),R0*.11,R0*.11,GRIS,1,.3,0)}
    large(p(g*(a+e+.03),R0,f),p(g*(a+e+.06),R0,f),R0*.16,R0*.14,ROUGE,1,.3,0)}
  /* le moteur, le capot et sa bande claire, la calandre, les phares, le pot d'échappement */
  long(p(0,.36,.10),p(0,.34,.70),.185,.165,GRIS,1,.4);long(p(0,.47,.08),p(0,.43,.72),.205,.180,ROUGE,1,.55);long(p(0,.41,.79),p(0,.40,.825),.125,.115,NOIR,1,.3,.6);
  for(const g of[-1,1])long(p(g*.085,.485,.785),p(g*.085,.480,.825),.045,.042,'#fff2bf',1,.5,.5);long(p(0,.672,.12),p(0,.602,.66),.034,.028,CREME,1,1,0);long(p(-.13,.55,.50),p(-.13,.80,.50),.028,.026,GRIS);
  /* le tableau de bord et le volant */
  large(p(-.10,.60,.05),p(.10,.60,.05),.10,.10,NOIR);long(p(0,.64,.03),p(0,.775,-.05),.022,.022,GRIS);{const a=p(0,.775,-.05),b=p(0,.800,-.065),e=p(0,.812,-.072);long(a,b,.135,.135,NOIR,1,.15);long(b,e,.088,.088,'#5b6a72',1,.1,0)}
  /* les ailes, le siège, le bac à herbe */
  for(const g of[-1,1])long(p(g*.33,.50,-.66),p(g*.33,.50,-.20),.115,.105,ROUGE,.42);large(p(-.11,.52,-.36),p(.11,.52,-.36),.15,.15,NOIR,.5);long(p(0,.60,-.53),p(0,.86,-.60),.170,.150,NOIR,.42);
  large(p(-.19,.44,-.87),p(.19,.44,-.87),.225,.225,'#2f3d38',1.02,.7);large(p(-.18,.655,-.87),p(.18,.655,-.87),.205,.205,ROUGE,.22,.7)}

/* ---------- secours : le navigateur refuse la 3D. La même scène, dessinée à plat et plus simplement ---------- */
function secours(){
  const cv=document.createElement('canvas');cv.setAttribute('aria-hidden','true');let r=1;
  return{cv,plat:cv.getContext('2d'),cam:new T.PerspectiveCamera(),u:{uTexte:{value:null}},gl:{setPixelRatio(q){r=q},getPixelRatio:()=>r,setSize(w,h){cv.width=w*r;cv.height=h*r}}}}
const simplifier=m=>{R=secours();R.raison=m;if(m)console.warn('dessin simplifié :',m)};
/* la carte graphique peut lâcher en route. Le navigateur la rend souvent dans la seconde ; sinon on passe au dessin simplifié, et on revient s'il la rend plus tard */
function surveiller(){
  const vrai=R;let t=0;const voir=()=>{if(document.hidden){t=setTimeout(voir,1000);return}simplifier('carte graphique perdue');PF.rejouer()};
  R.cv.addEventListener('webglcontextlost',()=>{clearTimeout(t);t=setTimeout(voir,2500)});
  R.cv.addEventListener('webglcontextrestored',()=>{clearTimeout(t);if(R!==vrai){R=vrai;PF.rejouer()}});
  R.gl.debug.onShaderError=(g,p)=>{const m=g.getProgramInfoLog(p)||'';if(R===vrai&&!g.isContextLost())setTimeout(()=>{if(R===vrai){simplifier('dessin refusé '+m.trim().slice(0,120));PF.rejouer()}})}}
PF.terrain.aplat=function(){
  const c=this,x=R.plat,q=R.gl.getPixelRatio(),k=c.V.pxm.x,o=Math.cos(c.V.ya.x),s=Math.sin(c.V.ya.x),PAS=PI/.55411,NOIR='#17241b';
  const trait=(P,l,h)=>{x.beginPath();P.forEach((p,i)=>i?x.lineTo(...p):x.moveTo(...p));x.lineWidth=l;x.strokeStyle=h;x.stroke()},arc=(r,a,b,l,h)=>{x.beginPath();x.arc(0,0,r,a,b);x.lineWidth=l;x.strokeStyle=h;x.stroke()};
  /* le sol, en mètres : la tonte, les lignes, le texte peint */
  x.setTransform(q,0,0,q,0,0);x.fillStyle='#226c37';x.fillRect(0,0,c.W,c.H);x.setTransform(q*k*o,q*k*s,-q*k*s,q*k*o,q*c.W/2,q*c.V.cy.x);x.lineCap='round';x.lineJoin='round';
  x.fillStyle='#2c7f41';for(let i=-9;i<9;i++)x.fillRect(-95,2*i*PAS,190,PAS);
  const to=c.tondS||0,S=PF.tonte;
  if(to>.02){ /* la tonte : chaque bande est nette derrière le tracteur, plus sombre devant lui */
   x.globalAlpha=to;x.fillStyle='#246a37';x.fillRect(-150,-150,300,300);if(c.tond)c.tondD=c.tond.d%S.l;
   for(let n=0;n<S.N;n++){const d=c.tondD-n*(2*S.X+PI*S.L/2),f=clamp(d/2/S.X),g=n%2?-1:1;x.fillStyle=n%2?'#226c37':'#2c7f41';
    for(const[a,b]of[[0,f],[f,1]])if(b>a){const e=(((d-(a+b)*S.X)/S.l)%1+1)%1;x.globalAlpha=to*(1-.9*smooth(0,.62,.92*smooth(.1,.84,e)));x.fillRect(n*S.L-S.Y,g>0?S.X-2*S.X*b:-S.X+2*S.X*a,S.L,2*S.X*(b-a))}}
   x.globalAlpha=1}
  const l=(c.vueLarge?1.8:lerp(3.2,1.9,to))/k,use=`rgba(255,255,255,${1-.45*(c.usS||0)})`,H=c.trou*RAYON;
  if(c.vueLarge||to>.02){x.globalAlpha=clamp(c.traitS.x*1.6)*(c.vueLarge?1:to);x.lineWidth=l;x.strokeStyle='#fff';x.strokeRect(-34,-52.5,68,105);for(const g of[-1,1])for(const[w,h]of[[40.3,16.5],[18.3,5.5]])x.strokeRect(-w/2,g>0?52.5-h:-52.5,w,h);x.globalAlpha=1}
  if(!c.vueLarge){x.lineCap='butt';for(const g of[-1,1])trait([[g*H,0],[g*(to>.02?34:40),0]],l,use);arc(RAYON,-PI/2,-PI/2+TAU*c.arc*clamp(c.traitS.x*1.3),l,use);if(c.fait>.001)arc(RAYON,-PI/2,-PI/2+TAU*c.fait,l,'#fff');x.lineCap='round';
   c.peindre();x.globalCompositeOperation='screen';x.globalAlpha=c.txt.a||c.txt.ha?clamp(c.txt.p):0;x.drawImage(c.cvT,-GT,-GT+(c.dz||0),2*GT,2*GT);x.globalCompositeOperation='source-over';x.globalAlpha=1}
  if(c.mode==='cercle')for(const p of c.places)if(!p.q){const[X,Y]=c.xy(p);x.save();x.translate(X,Y);x.rotate(c.t*.2);x.setLineDash([.38,.32]);arc(.9,0,TAU,.16,'#fff');x.restore()}
  for(const j of c.j)if(j.toi&&!(j.w&&c.t<j.w)&&!j.sort){x.save();x.translate(j.x-.06*c.Tj*s,j.y-.06*c.Tj*o);const r=.43*c.Tj*(j.gr||1);arc(r,0,TAU,.24*c.Tj,'rgba(6,30,14,.6)');arc(r,0,TAU,.11*c.Tj,VERT);x.restore()}
  if(c.eauS>.02)for(const g of[-1,1]){const a=c.t*TAU/EAU.tour,por=Math.min(EAU.r,Math.max(2,(c.V.cy.x-c.zone.y-2*PF.rac.y-8)/k));x.save();x.translate(g*EAU.x,-.6);for(let i=1;i<9;i++){x.beginPath();x.moveTo(0,0);x.arc(0,0,por*c.eauS*(1-.03*i),a-.07*i,a+.03);x.fillStyle='rgba(235,248,250,.055)';x.fill()}x.restore();for(const[r,h]of[[.55,NOIR],[.3,'#ffc21f']]){x.beginPath();x.arc(g*EAU.x,-.2,r,0,TAU);x.fillStyle=h;x.fill()}}
  /* les joueurs et le ballon, du plus loin au plus proche */
  x.setTransform(q,0,0,q,0,0);const b=c.b,tracteur=j=>{ /* de profil ; quand il tourne, il se replie comme une carte */
    const[X,Y]=c.S(j.x,j.y),u=j.assis*smooth(0,.6,to)*k*.92,g=Math.cos(j.d+c.V.ya.x),P=(a,h)=>[X+a*u*g,Y-h*u],o=j.ten,rond=(a,h,r,k)=>{x.beginPath();x.ellipse(...P(a,h),r*u*Math.max(.15,Math.abs(g)),r*u,0,0,TAU);x.fillStyle=k;x.fill()};
    const M=[[[P(-.88,.42),P(-.88,.50)],.44,'#2f3d38'],[[P(-1.02,.72),P(-.74,.72)],.13,'#d71932'],[[P(-.6,.32),P(.62,.32)],.20,'#46545b'],[[P(-.56,.55),P(-.62,.92)],.13,NOIR],[[P(.02,.14),P(.22,.14)],.26,'#a80f24'],[[P(.22,.47),P(.64,.44)],.36,'#d71932'],[[P(-.32,.52),P(.04,.50),P(.06,.32)],.13,o.f],[[P(-.34,.66),P(-.32,.86)],.30,o.m],[[P(-.28,.86),P(-.06,.80)],.09,j.peau]];
    for(const[a,w]of M)trait(a,w*u+1.6,NOIR);for(const[a,w,h]of M)trait(a,w*u,h);for(const[a,w]of[[-.42,.25],[.50,.155]]){rond(a,w,w,NOIR);rond(a,w,w*.5,'#f3efe2');rond(a,w,w*.18,'#d71932')}
    const T0=P(-.32,1.18);x.beginPath();x.arc(...T0,.20*u+.8,0,TAU);x.fillStyle=NOIR;x.fill();x.beginPath();x.arc(...T0,.20*u,0,TAU);x.fillStyle=j.peau;x.fill();x.beginPath();x.arc(...T0,.20*u,PI*(g>0?.7:1.05),PI*(g>0?1.95:2.3));x.fillStyle=j.ch;x.fill()};
  if(c.mode==='cercle'){
    // Dans le rendu de secours, conserver un contact au sol lisible.
    const ombre=(X,Y,r,a)=>{x.beginPath();x.ellipse(X,Y,r,.52*r,0,0,TAU);x.fillStyle='rgba(0,17,14,'+a+')';x.fill()};
    for(const j of c.fig)if(j.role==='rond'&&c.t>=j.w)ombre(...c.S(j.x,j.y),.315*c.Tj*k,.29);
    if(b.vu>.02)ombre(...c.S(b.x,b.y),.14*c.Tj*k*b.vu,.49/(1+b.z/c.Tj*.64));
  }
  const L=c.fig.filter(j=>!(j.w&&c.t<j.w)).map(j=>[j.y,()=>{
    if(j.assis){tracteur(j);return}
    const[X,Y]=c.S(j.x,j.y),u=c.Tj*(j.gr||1)*Math.max(.04,j.s.x)*k,t=j.ten,f=Math.sin(j.fo||0)*(j.run||0)*.16,P=(a,h)=>[X+a*u,Y-h*u],dos=Math.sin(j.d)<-.3,m=j.oc>.5?'#ffe14d':t.m;
    const bord=T0=>{x.beginPath();x.arc(...T0,.20*u+1.5,0,TAU);x.fillStyle=NOIR;x.fill()},tete=T0=>{x.beginPath();x.arc(...T0,.20*u,0,TAU);x.fillStyle=dos?j===c.co?t.f:j.ch:j.peau;x.fill();if(!dos){x.beginPath();x.arc(...T0,.20*u,PI,TAU);x.fillStyle=j.ch;x.fill()}};
    if(c.mode==='cercle'&&j.role==='rond'){
      /* le corps en mouvement, projeté sur le canevas. Rien ne dit ici quel point est devant un autre : on peint donc les membres entiers,
         du plus loin au plus proche, chacun dans son ordre (la chaussette sur la jambe). La tête garde ce rond simple, posé en dernier */
      const M=[],G=R.G,H=R.H,loin=(y,z)=>y*SI+z*CO;let crane;
      R.G={seg(a,b,z,d,e,f,ra,rb,color){if(crane)return;const v=M[M.length-1];v.p.push([a,z,d,f,(ra+rb)*k,'#'+color.getHexString()]);v.z+=loin(b,z)+loin(e,f)}};
      R.H={seg(a,b,z,d,e,f){crane=crane||c.S((a+d)/2,(z+f)/2)}};
      const o={membre:()=>M.push({p:[],z:0}),aw:j.aw,x:j.x,z:j.y,y:0,d:j.d,s:u/k,t:c.t,id:j.ph,run:j.run||0,ph:j.fo||0,A:j.A||0,eq:j.eqs||0,piv:j.piv||0,hd:j.hd,leve:j.lev||0,peau:j.peau,ch:j.ch,cf:j.cf,ba:j.ba,traits:j.traits,corpulence:j.corpulence,epaules:j.epaules,sh:j.sh,ten:t,cha:j.oc||0,gant:t.g};
      try{posture(c,j,o);corps(o)}finally{R.G=G;R.H=H}
      /* les bras devant ou derrière le buste, le maillot par-dessus le short, le cou dans son col */
      const z=v=>v.z/v.p.length,[g1,g2,buste,...bras]=M,cou=bras.pop(),devant=q=>bras.filter(v=>z(v)>=z(buste)===q);cou.p.reverse();
      const L=[...devant(false),...(z(g1)<z(g2)?[g1,g2]:[g2,g1]),buste,...devant(true),cou].flatMap(v=>v.p);
      const pieces=(plus,h)=>{for(const[a,z,d,f,l,q]of L)trait([c.S(a,z),c.S(d,f)],Math.max(.5,l)+plus,h||q)};
      pieces(1.8,NOIR);bord(crane);pieces(0);tete(crane);return}
    const largeur=1+.09*(j.corpulence||0),haut=largeur+.14*(j.epaules||0);
    const M=[[[P(-.10,.42),P(-.10+f,.04)],.15*largeur,t.b],[[P(.10,.42),P(.10-f,.04)],.15*largeur,t.b],[[P(-.09,.46),P(.09,.46)],.26*largeur,t.s],[[P(-.24*haut,.84),P(-.29*largeur-f*.5,.54)],.12*largeur,j===c.co?t.m:j.peau],[[P(.24*haut,.84),P(.29*largeur-f*.5,.54)],.12*largeur,j===c.co?t.m:j.peau],[[P(-.12*haut,.80),P(.12*haut,.80)],.24,m],[[P(-.07*largeur,.62),P(.07*largeur,.62)],.26*largeur,m]];
    for(const[a,w]of M)trait(a,w*u+3,NOIR);bord(P(0,1.12));for(const[a,w,h]of M)trait(a,w*u,h);tete(P(0,1.12))}]);
  if(b.vu>.02)L.push([b.y+.01,()=>{const r=.125*c.Tj*c.gB*k*b.vu,[X,Y]=c.S(b.x,b.y,b.z+(b.m==='horl'?0:.125*c.Tj*c.gB));for(const[a,h]of[[r+1.5,NOIR],[r,'#fff'],[r*.42,NOIR]]){x.beginPath();x.arc(X,Y,a,0,TAU);x.fillStyle=h;x.fill()}}]);
  L.sort((a,b)=>a[0]-b[0]).forEach(p=>p[1]());
  for(const p of R.pd){const f=p.t/p.d,[X,Y]=c.S(p.x,p.z,p.y);x.beginPath();x.arc(X,Y,p.s*k*.4,0,TAU);x.fillStyle=`rgba(${p.v?'138,203,96':'255,255,255'},${p.a*(1-f*f)})`;x.fill()}
  for(const p of R.cf){const[X,Y]=c.S(p.x,p.z,p.y);x.save();x.translate(X,Y);x.rotate(p.a+p.t*3);x.fillStyle=p.k;x.fillRect(-.3*k,-.17*k,.6*k,.34*k);x.restore()}};

/* la taille des lettres de la date, en pixels, quand un mètre fait pxm pixels */
PF.terrain.lettre=function(pxm){return(this.gT||150)*2*GT/1024*pxm};
PF.trois={
 // L’aperçu utilise le même modèle, avec ses propres matériaux pour ne
 // modifier ni les contours ni la lumière de la partie en cours.
 portrait(sc){
  const trait={value:0},jeu={value:0},balle={value:new T.Vector4(0,0,0,0)};
  const G=pieces(260,20,5,trait,jeu,balle),H=pieces(120,26,9,trait,jeu,balle);
  sc.add(G.M,G.B,H.M,H.B);
  return (a,p)=>{
   const entier=!!a.entier,forme=PF.silhouette(a);
   trait.value=(entier?1.45:1.15)/p;jeu.value=entier?1:0;
   G.vide();H.vide();
   corps({...a,...forme,traits:PF.traitsVisage(a.traits),x:0,z:0,y:0,d:PI/2,s:entier?forme.gr:1,t:0,id:1,
    sh:'#ffd23c',ten:PF.tenue(a.m||'#d71932',a.f||'#ffffff',a.p||0,a.gb?1:0),
    gant:a.gb,fin:true,aw:[1,0,0,0,0],hd:-.22,leve:.45},{G,H});
   G.fin();H.fin();
  };
 },
 monter(c){ /* renvoie la toile ; le stade n'est construit qu'une fois */
  if(!R)try{construire();surveiller()}catch(e){simplifier(/creating webgl/i.test(e.message)?'':e.message)}
  PF.trois.finesse(R.niv||0,c);R.cf=[];R.pd=[];return R.cv},
 /* 0 = tout, 3 = le plus léger : moins de points à l'écran */
 finesse(n,c){if(!R)return;R.niv=n;if(R.G){R.H.allege(n>0);R.G.allege(n>1)}R.gl.setPixelRatio(Math.min([2.5,2,1.5,1.1][n],devicePixelRatio||1));R.gl.setSize(c.W,c.H,false)},
 get niveau(){return R?R.niv||0:0},get secours(){return!!(R&&R.plat)},get R(){return R}};
