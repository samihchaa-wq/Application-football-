/* La pelouse, les joueurs et le ballon. Une lumière blanche, égale partout et sans ombre : le jour ou les projecteurs, on ne sait pas. */
(function(){
const T=window.TROIS;if(!T)return;
/* Le dessin de la pelouse et des joueurs. Il ne décide de rien : il montre ce que terrain.js calcule (positions en mètres).
   Le sol est vu exactement de dessus : le cercle reste rond et la date se lit bien droite. Tout ce qui a une hauteur est
   couché vers le haut de l'écran, comme sur un plan illustré : on voit ainsi les visages, les maillots et les numéros. */
const {lerp,clamp,smooth,Spring}=PF,PI=Math.PI,TAU=PI*2,hyp=Math.hypot,RAYON=9.15;
const COUCHE=60*PI/180,SI=Math.sin(COUCHE),CO=Math.cos(COUCHE),LEV=1.4; /* LEV : les joueurs passent toujours devant ce qui est peint au sol */
const col=h=>new T.Color(h),rnd=(a,b)=>a+Math.random()*(b-a);
let R=null; /* un seul rendu pour toute la page */
/* ---------- pièces arrondies --------------------------------------------------------------------------
   Une silhouette est faite de cônes à bouts ronds (ou plats) entre deux points. Tous les joueurs tiennent dans deux
   objets : le corps, et la tête, plus finement arrondie. Une deuxième passe dessine le contour sombre. */
const JEU={value:0},OCC={value:new T.Vector4()};
const TRAIT={value:.05},LUM={value:new T.Vector3(0,.66,-.75).normalize()};
const FORME=`attribute float aH;attribute vec4 iA;attribute vec4 iB;
vec3 forme(out vec3 n){float r=mix(iA.y,iA.z,aH),c=max(iB.x,.04);
 n=normalize(vec3(normal.x,normal.y/c+(iA.y-iA.z)/max(iA.x,.05)*(1.-abs(normal.y))*step(.001,iA.x),normal.z/iA.w));
 return vec3(position.x*r,position.y*r*c+aH*iA.x,position.z*r*iA.w);}`;
/* deux tons francs et un reflet. La lumière tombe droit d'en haut, blanche et sans ombre portée : ce peut être midi, ou les projecteurs.
   Le reflet garde la couleur de la matière : un cheveu noir ne devient pas gris */
const TONS=`uniform vec3 uLum;uniform float uJeu;
vec3 tons(vec3 c,vec3 n){float l=dot(n,uLum);
 // Dans le rond, lumière diffuse, reflet du ciel et rebond de la pelouse.
 // Les teintes du maillot et les contours restent ceux du club.
 if(uJeu>.5){
  vec3 haut=vec3(0.,.5,-.8660254);
  float h=dot(n,haut),soleil=dot(n,vec3(-.368,.395,-.841));
  float jour=smoothstep(-.55,.93,soleil);
  vec3 ciel=mix(vec3(.48,.50,.57),vec3(1.12,1.085,1.05),jour);
  vec3 rebond=vec3(.039,.091,.052)*max(0.,-h);
  float bord=smoothstep(.55,1.,1.-abs(n.y))*smoothstep(-.4,.84,h);
  float reflet=smoothstep(.82,.99,dot(n,vec3(-.245,.72,-.649)));
  return c*(ciel+rebond)+(c*.32+vec3(.028,.03,.035))*(reflet+.92*bord);
 }
 vec3 o=c*mix(vec3(.70,.68,.78),vec3(1.),smoothstep(-.07,.09,l-.10));
 return o+(o*.55+vec3(.020))*smoothstep(.80,.93,l);}`;
function pieces(max,S,N,trait=TRAIT,jeu=JEU,balle=OCC){
  const r=[];for(let j=0;j<=N;j++)r.push([-PI/2+j*PI/2/N,0]);for(let j=0;j<=N;j++)r.push([j*PI/2/N,1]);
  const p=[],n=[],h=[],ix=[];r.forEach(([a,k],j)=>{const q=j%r.length&&j<r.length-1?Math.cos(a):0;for(let i=0;i<S;i++){const b=i/S*TAU,x=q*Math.cos(b),y=Math.sin(a),z=q*Math.sin(b);p.push(x,y,z);n.push(x,y,z);h.push(k)}});
  /* chaque anneau se referme sur son premier point : aucune fente entre deux facettes */
  for(let j=0;j<r.length-1;j++)for(let i=0;i<S;i++){const a=j*S+i,b=a+S,c=j*S+(i+1)%S,d=c+S;if(j)ix.push(a,b,c);if(j<r.length-2)ix.push(b,d,c)}
  const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.setAttribute('normal',new T.Float32BufferAttribute(n,3));g.setAttribute('aH',new T.Float32BufferAttribute(h,1));g.setIndex(ix);
  /* la même pièce en trois fois moins de facettes, pour un appareil qui peine : un anneau et un point sur deux, sauf les bouts et le milieu */
  const fin=g.index,peu=[],an=r.map((_,j)=>j).filter(j=>!(j%2)&&j<=N||!((j-N-1)%2)&&j>N||j===N||j===r.length-1);
  for(let k=0;k<an.length-1;k++)for(let i=0;i<S;i+=2){const a=an[k]*S+i,b=an[k+1]*S+i,c=an[k]*S+(i+2)%S,d=an[k+1]*S+(i+2)%S;if(k)peu.push(a,b,c);if(k<an.length-2)peu.push(b,d,c)}
  const gros=new T.BufferAttribute(new Uint16Array(peu),1);
  const iA=new T.InstancedBufferAttribute(new Float32Array(max*4),4),iB=new T.InstancedBufferAttribute(new Float32Array(max*4),4);for(const a of[iA,iB])a.setUsage(T.DynamicDrawUsage);g.setAttribute('iA',iA);g.setAttribute('iB',iB);
  const plein=new T.ShaderMaterial({uniforms:{uLum:LUM,uJeu:jeu,uBalle:balle},vertexShader:FORME+`varying vec3 vN,vC,vD,vMonde;varying vec4 vM;
    vec3 lin(vec3 s){return mix(s/12.92,pow((s+.055)/1.055,vec3(2.4)),step(.04045,s));}
    void main(){vec3 n;vec3 q=forme(n);vN=mat3(instanceMatrix)*n;vMonde=(modelMatrix*instanceMatrix*vec4(q,1.)).xyz;vC=instanceColor;vM=vec4(position.x,q.y/max(iA.x,.001),position.z,iB.z);
     vD=iB.z>.5?lin(vec3(floor(iB.w/65536.),mod(floor(iB.w/256.),256.),mod(iB.w,256.))/255.):vec3(0.);gl_Position=projectionMatrix*modelViewMatrix*instanceMatrix*vec4(q,1.);}`,
    /* ce qui est peint sur le tissu, dans une deuxième couleur. t va de 0 à 1 le long de la pièce.
       Les motifs de l'appli : 1 rayures verticales, 2 bandes horizontales, 3 bande diagonale. Puis 4 les côtés d'un maillot uni,
       5 le bas d'une chasuble, 6 le revers d'une manche, 7 les bandes d'une chaussette, 8 et 9 le côté d'un short, 10 semelle et lacets,
       11 les épaules d'une veste */
    fragmentShader:TONS+`varying vec3 vN,vC,vD,vMonde;varying vec4 vM;
    float ou(float m,vec3 p){float t=p.y;if(m>10.5)return t-.80;
     if(m<1.5)return -cos(atan(p.x,p.z)*6.);if(m<2.5)return -cos(t*12.566);if(m<3.5)return .36-abs(p.x-t*2.+1.05);
     if(m<4.5)return .24-abs(p.z);if(m<5.5)return .05-abs(t+.14);if(m<6.5)return t-.93;if(m<7.5)return .050-abs(abs(t-.215)-.115);
     if(m<9.5)return min(.26-abs(p.z),(m<8.5?p.x:-p.x));return max(-.42-p.z,min(min(.42-abs(p.x),p.z-.1),.24-abs(t-.52)));}
    vec3 motif(vec3 c){if(vM.w<.5)return c;float k=ou(vM.w,vM.xyz),w=fwidth(k)*.8;return mix(c,vD,smoothstep(-w,w,k));}
    uniform vec4 uBalle;
    void main(){
     vec3 c=tons(motif(vC),normalize(vN));
     if(uJeu>.5){
      // Relief très doux sur le tissu. Les plis suivent les coordonnées
      // du torse. Estomper les petits détails à distance.
      float pixel=fwidth(vM.y);
      float detail=1.-smoothstep(.056,.146,pixel);
      if(vM.w>.5&&vM.w<4.5){
       float pli=vM.y+.145*vM.x*vM.x-.067*vM.x;
       float bord=smoothstep(.72,1.10,vM.y);
       float angle=sin(pli*31.)+.42*sin(pli*48.+2.*vM.x);
       c*=1.-.145*bord+.062*detail*angle*(1.-smoothstep(.0,.56,pli));
      }else if(vM.w>9.5&&vM.w<10.5){
       float lacet=1.-smoothstep(.012,.036,abs(fract(vM.y*7.+.15)-.5)/7.);
       float centre=1.-smoothstep(.38,.51,abs(vM.x));
       float haut=smoothstep(.30,.5,vM.y)*(1.-smoothstep(.68,.75,vM.y));
       c+=vec3(.245)*detail*centre*haut*lacet*step(.32,vM.z);
      }
     }
     if(uBalle.w>.001){
      // Occlusion locale au contact, en unités de rayon du ballon.
      vec3 delta=(uBalle.xyz-vMonde)/uBalle.w;
      float d2=dot(delta,delta);
      float contact=1.-smoothstep(.85,3.8,d2);
      c*=1.-.33*contact;
     }
     gl_FragColor=vec4(c,1.);\n#include <colorspace_fragment>\n}`});
  /* le contour : la même forme, un peu gonflée et vue de l'intérieur. Repoussé en profondeur, il ne perce jamais le tissu */
  const bord=new T.ShaderMaterial({side:T.BackSide,polygonOffset:true,polygonOffsetFactor:2,polygonOffsetUnits:2000,uniforms:{uTrait:trait},vertexShader:FORME+`uniform float uTrait;varying vec3 vC;void main(){vec3 n;vec3 q=forme(n);vC=instanceColor;if(iB.y<.01){gl_Position=vec4(2.,2.,2.,1.);return;}vec4 w=instanceMatrix*vec4(q+n*uTrait*iB.y,1.);w.y-=uTrait*1.1;gl_Position=projectionMatrix*modelViewMatrix*w;}`,
    fragmentShader:`varying vec3 vC;void main(){gl_FragColor=vec4(vC*.035+vec3(.004,.011,.007),1.);\n#include <colorspace_fragment>\n}`});
  const M=new T.InstancedMesh(g,plein,max),B=new T.InstancedMesh(g,bord,max);
  M.instanceColor=new T.InstancedBufferAttribute(new Float32Array(max*3),3);for(const a of[M.instanceMatrix,M.instanceColor])a.setUsage(T.DynamicDrawUsage);
  B.instanceMatrix=M.instanceMatrix;B.instanceColor=M.instanceColor;for(const m of[M,B]){m.frustumCulled=false;m.count=0}
  const mt=M.instanceMatrix.array,cl=M.instanceColor.array,ia=iA.array,ib=iB.array;let k=0;
  return{M,B,allege(oui){g.setIndex(oui?gros:fin)},vide(){k=0},get n(){return k},fin(){M.count=B.count=k;for(const a of[M.instanceMatrix,M.instanceColor,iA,iB]){a.clearUpdateRanges();a.addUpdateRange(0,k*a.itemSize);a.needsUpdate=true}},
   /* une pièce de A à B, rayons ra et rb. plat : épaisseur d'avant en arrière ; bout : 1 rond, 0 plat ; trait : force du contour */
   seg(ax,ay,az,bx,by,bz,ra,rb,c,rx=1,ry=0,rz=0,plat=1,bout=1,trait=1,mo=0,c2=0){if(k>=max)return;let yx=bx-ax,yy=by-ay,yz=bz-az;const l=hyp(yx,yy,yz);if(l<1e-5){yx=0;yy=CO;yz=-SI}else{yx/=l;yy/=l;yz/=l}
    let d=rx*yx+ry*yy+rz*yz,xx=rx-d*yx,xy=ry-d*yy,xz=rz-d*yz,q=hyp(xx,xy,xz);if(q<.05){xx=yy;xy=-yx;xz=0;q=hyp(xx,xy)||1;if(q<.05){xx=1;xy=0;xz=0;q=1}}xx/=q;xy/=q;xz/=q;
    const o=k*16;mt[o]=xx;mt[o+1]=xy;mt[o+2]=xz;mt[o+3]=0;mt[o+4]=yx;mt[o+5]=yy;mt[o+6]=yz;mt[o+7]=0;mt[o+8]=xy*yz-xz*yy;mt[o+9]=xz*yx-xx*yz;mt[o+10]=xx*yy-xy*yx;mt[o+11]=0;mt[o+12]=ax;mt[o+13]=ay;mt[o+14]=az;mt[o+15]=1;
    const u=k*4;ia[u]=l;ia[u+1]=ra;ia[u+2]=rb;ia[u+3]=plat;ib[u]=bout;ib[u+1]=trait;ib[u+2]=mo;ib[u+3]=c2;const e=k*3;cl[e]=c.r;cl[e+1]=c.g;cl[e+2]=c.b;k++}}
}
const teintes={};const C=h=>teintes[h]||(teintes[h]=col(h)),CODE=c=>c.code===undefined?c.code=c.getHex():c.code;
/* deux couleurs mêlées, ou une teinte plus foncée ou plus claire, gardées en mémoire */
const MELE=(a,b,t)=>{const q=a+b+t;return teintes[q]||(teintes[q]=col(a).lerp(col(b),t))},TEINTE=(h,k)=>MELE(h,k<1?'#000000':'#ffffff',k<1?1-k:k-1);

/* ---------- un joueur, posé et animé ------------------------------------------------------------------ */
const P0=[0,0,0];
function genou(ax,ay,az,bx,by,bz,l1,l2,px,py,pz){ /* articulation entre A et B, pliée vers p */
  let dx=bx-ax,dy=by-ay,dz=bz-az,d=hyp(dx,dy,dz)||1e-4;const m=Math.min(d,(l1+l2)*.999);dx/=d;dy/=d;dz/=d;const a=(l1*l1-l2*l2+m*m)/(2*m),h=Math.sqrt(Math.max(0,l1*l1-a*a));
  let k=px*dx+py*dy+pz*dz,ux=px-k*dx,uy=py-k*dy,uz=pz-k*dz,q=hyp(ux,uy,uz)||1;P0[0]=ax+dx*a+ux/q*h;P0[1]=ay+dy*a+uy/q*h;P0[2]=az+dz*a+uz/q*h;return[ax+dx*m,ay+dy*m,az+dz*m]}
/* le maillot du match (deux couleurs, un motif) donne toute la tenue. L'appli n'enregistre ni le short ni les chaussettes : ils en découlent.
   Le numéro, la chasuble et le brassard changent de couleur s'ils devaient se confondre avec le maillot */
const lum=h=>{const c=C(h);return .2126*c.r+.7152*c.g+.0722*c.b},contraste=(a,b)=>{const x=lum(a)+.05,y=lum(b)+.05;return x>y?x/y:y/x};
const loin=(h,L)=>L.find(q=>{const a=C(h),b=C(q);return hyp(a.r-b.r,a.g-b.g,a.b-b.b)>.42})||L[L.length-1];
PF.tenue=(m,f,p=0,g=0)=>{const net=contraste(m,f)>1.5,s=net?f:'#'+TEINTE(m,.55).getHexString();
  return{m,f,p,g,s,l:m,c:m,b:s,n:contraste(m,f)>2.8?f:lum(m)>.36?'#14211a':'#ffffff',z:loin(m,['#ff7a00','#eaff3d']),a:loin(m,['#ffd23c','#14211a'])}};
/* le survêtement du coach : foncé, avec les épaules, la bande et la casquette dans une couleur du maillot du match */
PF.survet=k=>k.sv||(k.sv=(d=>({m:'#27324a',f:d,s:'#27324a',l:d,c:'#27324a',b:'#27324a',n:'#ffffff',p:11,z:d,a:d}))([k.m,k.f].find(h=>contraste(h,'#27324a')>1.9)||'#ffffff'));
const mel=(a,b,t)=>[lerp(a[0],b[0],t),lerp(a[1],b[1],t),lerp(a[2],b[2],t)];
const HA=.60,CU=.29,TI=.30,BR=.175; /* hauteur de hanche, cuisse, tibia, bras */
const BLANC='#ffffff';
// En profil comme sur la pelouse, la taille pilote aussi les contacts.
// Les deux autres choix agissent sur les volumes, jamais sur le niveau.
PF.silhouette=(a,origine=1)=>{
  const choix=(v,m)=>Number.isInteger(v)&&v>=0&&v<=2*m?v-m:0;
  // Le centre garde la taille historique du participant. Aux extrêmes,
  // rester dans les tolérances de contact des deux pieds (mouvement.cjs).
  const gr=[.87,.935,origine,(origine+1.065)/2,1.065][choix(a.taille,2)+2];
  return {gr,corpulence:choix(a.corpulence,2),epaules:choix(a.epaules,1)};
};
function corps(o,rendu=R){
  const G=rendu.G,s=o.s,Fx=Math.cos(o.d),Fz=Math.sin(o.d),Rx=-Fz,Rz=Fx,t=o.t,run=o.run||0,ph=o.ph||0,A=o.A||0,k=o.k||0,kg=o.kg||1,fin=o.fin;
  /* repère du joueur : r à sa droite, h vers le haut, f devant lui ; puis on le couche vers le haut de l'écran */
  const W=(r,h,f)=>{const dz=(Rz*r+Fz*f)*s,hh=(h+(o.y||0))*s;return[o.x+(Rx*r+Fx*f)*s,hh*CO+dz*SI+LEV,o.z+dz*CO-hh*SI]};
  let volume=o.volume;
  const pose=(X,a,b,ra,rb,c,plat,bout,trait,mo,c2)=>{const p=W(a[0],a[1],a[2]),q=W(b[0],b[1],b[2]);if(volume&&bout>=.5)volume(p,q,ra*s,rb*s,plat,bout);X.seg(p[0],p[1],p[2],q[0],q[1],q[2],ra*s,rb*s,c,Rx,Rz*SI,Rz*CO,plat,bout,trait,mo,c2)};
  const seg=(a,b,ra,rb,c,plat=1,bout=1,trait=1,mo=0,c2=0)=>pose(G,a,b,ra,rb,c,plat,bout,trait,mo,c2);
  const rep=o.aw?1-run:0,w=o.aw||[1,0,0,0,0],rb=rep*w[2]*(o.cheville?.016*Math.sin(t*4.8+o.id):Math.max(0,Math.sin(t*7+o.id))*.05),ap=rep*(Math.sin(t*.55+o.id*3)>0?1:-1)*smooth(0,.5,Math.abs(Math.sin(t*.55+o.id*3)))*.035;
  const veille=o.veille,angle=o.bassin||0;
  const res=Math.sin(t*2+o.id)*.5+.5,bob=rb+run*Math.abs(Math.sin(ph))*.045,cr=(o.cr||0)*.12+rep*(w[0]+w[2])*.025,hip=HA-(veille?.flex||0)-run*.03+bob-cr-k*.015-(o.acc||0),lean=.02+run*.13+(o.lean||0)-k*.07;
  const sw=Math.sin(ph)*run,bas=[(veille?.r||0)+(o.transfert||0)+ap*(1-k)+k*-kg*(.045+.04*(o.lat||0))+Math.sin(t*1.1+o.id)*.010*(1-run),hip,(o.recul||0)-.12*Math.sin(o.be||0)],tw=sw*.09+(o.torsion||0);
  /* le buste. be : penché en avant, ga : penché vers sa droite. X : un point du buste, compté depuis le cou (à droite, vers la tête, devant) */
  const cB=Math.cos(o.be||0),sB=Math.sin(o.be||0),cG=Math.cos(o.ga||0),sG=Math.sin(o.ga||0),cou=[bas[0]*.4+.43*sG,hip+.43*cB*cG+res*.006,lean+bas[2]+.43*sB*cG];
  const X=(r,h,f)=>[cou[0]+r*cG+h*sG,cou[1]-r*sG*cB+h*cB*cG-f*sB,cou[2]-r*sG*sB+h*sB*cG+f*cB];
  // Rotation à largeur constante entre les épaules, puis élévation
  // indépendante de chaque clavicule.
  const gabarit=o.corpulence||0,carrure=o.epaules||0;
  const taille=1+gabarit*.145,poitrine=1+gabarit*.083+carrure*.14;
  const membreLarge=1+gabarit*.082,bras=1+gabarit*.085+carrure*.048;
  const largeur=.17,lacet=Math.atan2(tw,largeur)+(veille?.epaule||0);
  const ep=g=>X(g*largeur*Math.cos(lacet),-.060+(g===o.eg?(o.ep||0)*.045:0)
    +g*((o.clavicule||0)+.29*(veille?.bras||0)),-g*largeur*Math.sin(lacet));
  const T1=o.ten,cha=o.cha>.5,m=C(T1.m),mf=C(T1.f),sh=C(T1.s),pe=C(o.peau),to=cha?C(T1.z):m,cl=CODE(C(T1.l||T1.m)),cb=CODE(C(T1.b)),cs=CODE(o.sh===BLANC?C('#b9c4cf'):TEINTE(o.sh,1.72));
  /* « membre » : le dessin sans 3D range les membres entiers, il doit savoir où chacun commence */
  const membre=o.membre||(()=>{});
  /* jambes : cuisse, short à ourlet droit, tibia, chaussette, chaussure */
  for(const g of[-1,1]){membre();
    const q=ph+(g>0?PI:0);let fx=g*(.105+.02*(1-run)),ff=Math.cos(q)*A*.82*run,fh=.052+Math.max(0,-Math.sin(q))*run*(.09+A*.42);ff-=run*.04;
    // Dans le cercle, la mise en tension se fait sur les avant-pieds.
    // Les deux chaussures ne sautillent plus ensemble pendant l'attente.
    fh+=(o.cheville?0:rb*.9)+Math.max(0,-Math.sin(q))*(o.piv||0)*.075*(g===kg?1-k:1);ff+=g*.035*(1-run)*(1-k)*(1+.6*w[1]);fx+=g*.03*rep*(.6+w[0]+w[3]*.5+w[4]*.7)*(1-k);
    const la=g===kg?k*(o.lat||0):0;if(k>.01&&g===kg){ff=lerp(ff,lerp(.33+k*.06,.06,o.lat||0),k);fh=lerp(fh,.09+(o.haut||.34)*k,k);fx=lerp(fx,g*lerp(.09,.38,o.lat||0),k)}
    // Reprojeter les empreintes fixes dans le repère du bassin avant
    // de résoudre le genou. Le geste actif peut libérer son propre pied.
    const empreinte=o.pieds?.p[g>0?1:0];
    if(empreinte){
      const w=o.pieds.poids;
      fx=lerp(fx,empreinte.r,w);ff=lerp(ff,empreinte.f,w);
      fh=lerp(fh,.052+(empreinte.h||0),w);
    }
    if(o.y>0){ff-=.08*g*smooth(0,.14,o.y);fh+=Math.min(.16,o.y*.5)}
    if(o.assis){fx=g*.185;fh=.30;ff=.38}
    let kr=lerp(g*.14,g*.9,la),kh=o.assis?1.4:0,kf=lerp(1,.45,la);const J=o.jb&&o.jb[g>0?1:0],jw=J?J.w:0; /* une jambe qui joue autrement que du pied */
    // Lever le talon autour des métatarses et conserver la pointe
    // en place. Le pied libre reste piloté par sa propre trajectoire.
    const bascule=empreinte&&g===o.porteur?(o.roule||0)*(1-jw)*o.pieds.poids:0;
    if(bascule){
      const d=empreinte.yaw+g*.108;
      fh+=.119*(Math.sin(bascule+.052)-.052);
      const avance=.119*(1-Math.cos(bascule));
      fx+=avance*Math.sin(d);ff+=avance*Math.cos(d);
    }
    if(empreinte)kr+=.56*empreinte.yaw;
    if(jw){fx=lerp(fx,g*J.r,jw);fh=lerp(fh,J.h,jw);ff=lerp(ff,J.f,jw);kr=lerp(kr,g*J.gr,jw);kh=lerp(kh,J.gh,jw);kf=lerp(kf,J.gf,jw)}
    const h0=[bas[0]+g*.080*Math.cos(angle),hip-.01,bas[2]-g*.080*Math.sin(angle)];
    if(o.cheville){
      // La rotule reste devant la jambe. Empêcher la flexion complète,
      // y compris à la reprise des appuis après un geste aérien.
      const dz=ff-h0[2],dy=h0[1]-fh-.02,dx=fx-h0[0],d=hyp(dz,dy,dx);
      // En fin d'extension, approcher la limite progressivement afin
      // d'éviter le verrouillage instantané de la rotule.
      const limite=.589,zone=.035;
      const l=d>limite-zone?limite-zone*Math.exp((limite-zone-d)/zone):Math.max(.157,d);
      const m=l/Math.max(.0001,d);
      fx=h0[0]+dx*m;fh=h0[1]-dy*m-.02;ff=h0[2]+dz*m;
      kh=dz/l;kf=dy/l;
      kr=clamp(kr,-.63,.63);
    }
    const an=genou(h0[0],h0[1],h0[2],fx,fh+.02,ff,CU,TI,kr,kh,kf),ge=P0.slice(),ha=[h0[0],h0[1]+.02,h0[2]],mi=mel(h0,ge,.76);
    if(o.coach){seg(ha,ge,.100,.086,sh,1,1,1,g>0?8:9,cl);seg(ge,mel(ge,an,.95),.086,.082,sh,1,.35,1,g>0?8:9,cl)} /* un pantalon */
    else{seg(mel(h0,ge,.5),ge,.080*membreLarge,.067*membreLarge,pe);seg(ge,an,.066*membreLarge,.052,pe);
     seg(ha,mi,.086*membreLarge,.121*membreLarge,sh,1,.35,1,g>0?8:9,cl);
     seg(mel(ge,an,.24),an,.076*membreLarge,.061,C(T1.c),1,.4,1,7,cb)}
    const roulement=o.cheville?rep*w[2]*smooth(0,1,Math.sin(t*4.8+o.id)*g):0;
    const pt=clamp(Math.max(0,-Math.sin(q))*run,0,1)*.09+.025*roulement,ta=[an[0],an[1]-.018,an[2]-.028],po=[an[0]+g*.014,an[1]-.028-pt,an[2]+.120];
    if(empreinte){
      const d=empreinte.yaw+g*.108;
      po[0]=an[0]+.12*Math.sin(d);po[2]=an[2]+.12*Math.cos(d);
      po[1]-=.43*(empreinte.h||0);
      if(bascule){
        po[1]-=.148*Math.tan(bascule);
        ta[1]+=.011*bascule;
      }
    }
    if(jw){const a=[an[0]+g*J.pr,an[1]+J.ph,an[2]+J.pf],b=[an[0]-g*J.pr*.23,an[1]-J.ph*.23,an[2]-J.pf*.23];for(let i=0;i<3;i++){po[i]=lerp(po[i],a[i],jw);ta[i]=lerp(ta[i],b[i],jw)}}
    if(o.cheville)o.cheville(h0,ge,an,ta,po,o.y||0);
    if(o.ombre){
      o.ombre(o,ha,ge,.086*membreLarge);o.ombre(o,ge,an,.064*membreLarge);
      o.ombre(o,ta,po,.065,1);
    }
    seg(ta,po,.064,.055,C(o.sh),1,1,1,10,cs)}
  /* maillot : porté par-dessus le short. Le torse porte le motif ; le col et le bas des manches, la deuxième couleur */
  membre();seg([bas[0]-.040,hip+.020,0],[bas[0]+.040,hip+.020,0],.120*membreLarge,.120*membreLarge,sh,.92);
  const v0=[bas[0]+.05*sG,hip+.05*cB*cG,bas[2]+.05*sB*cG],v1=X(0,-.110,0);
  if(o.ombre)o.ombre(o,v0,v1,.176*(taille+poitrine)/2,2);
  seg(v0,v1,o.coach?.180:.170*taille,o.coach?.182:.174*poitrine,to,.80,.60,1,cha?5:T1.p||4,cha?0xffffff:T1.p?CODE(mf):CODE(TEINTE(T1.m,.86)));
  /* bras : manche à revers, avant-bras, main ; le capitaine porte le brassard */
  for(const g of[-1,1]){membre();const e=ep(g),q=ph+(g>0?0:PI),cf=Math.cos(q)*A*.75*run;
    let mx=g*(.262-run*.02+k*.10+res*.008),mh=lerp(cou[1]-.365,cou[1]-.215+Math.max(0,cf)*.26,run),mf2=lerp(.055,.09+cf*.72,run)+.31*sB;mh+=k*.15;
    if(rep&&k<.4){let r=1,X=0,Y=0,Z=0;const vers=(p,x,y,z)=>{p*=rep;r-=p;X+=p*x;Y+=p*y;Z+=p*z}; /* où va la main, selon l'attitude */
     vers(.6*(w[0]+w[2]),g*.305,cou[1]-.285+Math.sin(t*2.6+o.id+g)*.02,.13);vers(.92*w[1],g*.190,hip+.075,.060);vers(w[3],-g*.075,cou[1]-.19-(g>0?.03:0),.21+(g>0?.03:0));vers(w[4],g*.165,hip+.050,.110);
     mx=mx*r+X;mh=mh*r+Y;mf2=mf2*r+Z}
    if(o.eq){mx=lerp(mx,g*(.37+Math.sin(t*2.1+o.id+g)*.02),o.eq*(1-run));mh=lerp(mh,cou[1]-.17+Math.sin(t*3+o.id*2+g)*.03,o.eq*(1-run))}
    if(o.pousse){mx=g*.15;mh=.70;mf2=.33}
    if(o.assis){mx=g*.12;mh=.80;mf2=.30}
    if(veille){
      mx+=veille.r*.49+g*.049*veille.pret;
      mh+=g*veille.bras+.075*veille.pret;
      mf2+=.091*veille.pret-g*(.13*veille.epaule+veille.bras+.163*veille.course);
      mh+=.083*Math.abs(veille.course)+.115*veille.ouvre;
      mx+=g*.064*veille.ouvre;
      // La main du côté libre réclame la passe. Le coude se déplie
      // en dernier, puis retombe pendant le premier pas.
      const demande=clamp(g*veille.signal);
      mx=lerp(mx,g*.39,demande);
      mh=lerp(mh,cou[1]+.228,demande);
      mf2=lerp(mf2,.124,demande);
      const reaction=clamp(Math.max(g*veille.joie,.77*veille.deux));
      mx=lerp(mx,g*.382,reaction);
      mh=lerp(mh,cou[1]+.221,reaction);
      mf2=lerp(mf2,.066,reaction);
    }
    const M=o.ma&&o.ma[g>0?1:0];if(M&&M.w){mx=lerp(mx,g*M.r,M.w);mh=lerp(mh,M.h,M.w);mf2=lerp(mf2,M.f,M.w)}
    // En fin de portée la main ralentit et le coude reste souple.
    if(o.cheville){
      const d=hyp(mx-e[0],mh-e[1],mf2-e[2]),limite=2*BR*.993,zone=.034;
      if(d>limite-zone){
        const r=(limite-zone*Math.exp((limite-zone-d)/zone))/d;
        mx=lerp(e[0],mx,r);mh=lerp(e[1],mh,r);mf2=lerp(e[2],mf2,r);
      }
    }
    const ma=genou(e[0],e[1],e[2],mx,mh,mf2,BR,BR,g*.5+.42*(o.coude||0),-.5+g*.45*(o.coude||0),-.8),co=P0.slice();
    // Résoudre le geste sur le squelette d'origine puis décaler tout le
    // bras avec la manche. Changer la carrure ne peut pas inverser le coude.
    if(poitrine!==1){
      const large=g*largeur*(poitrine-1),dx=large*Math.cos(lacet),dz=-large*Math.sin(lacet);
      for(const p of [e,co,ma]){
        p[0]+=dx*cG;p[1]-=dx*sG*cB+dz*sB;p[2]+=dz*cB-dx*sG*sB;
      }
    }
    if(o.ombre){o.ombre(o,e,co,.066*bras);o.ombre(o,co,ma,.046*bras)}
    if(o.coach){seg(e,co,.088,.070,m,1,1,1,g>0?8:9,CODE(mf));seg(co,ma,.068,.058,m,1,.5)} /* une veste */
    else{seg(mel(e,co,.55),co,.055*bras,.052*bras,o.gant?m:pe);seg(co,ma,.053*bras,.042,o.gant?m:pe);
     seg(e,mel(e,co,.84),.090*bras,.088*bras,m,1,.9,1,6,CODE(mf))}
    if(o.cap&&g<0&&fin)seg(mel(e,co,.30),mel(e,co,.54),.098*bras,.098*bras,C(T1.a),1,.1,0);
    if(o.gant)seg(ma,[ma[0],ma[1]-.02,ma[2]+.03],.066,.062,C('#f4f6f5'));else if(!o.coach||w[4]*rep<.6){
      // La main prolonge l'avant-bras, le poignet se relâche vers le bas.
      const bout=[ma[0]+g*.004,ma[1]-.014,ma[2]+.022];
      if(o.cheville){
        const v=ma.map((x,i)=>(x-co[i])/BR);
        v[1]-=.29;v[2]+=.14;
        const geste=(o.coude||0)*g;
        if(o.ombre){
          // Le poignet se détend après le coude sans casser la ligne
          // de l'avant-bras. Même palette et même volume de main.
          v[0]-=g*(.052+.11*geste);
          v[1]+=.15*geste;v[2]+=.083*geste;
        }
        const l=(o.ombre?.041:.026)/hyp(...v);
        for(let i=0;i<3;i++)bout[i]=ma[i]+v[i]*l;
      }
      if(o.ombre){
        seg(ma,bout,.049,.043,pe,.92);
        if(fin){
          const a=mel(ma,bout,.51),u=mel(ma,bout,.97);
          a[0]-=g*.021;a[2]+=.023;u[0]-=g*.024;u[2]+=.034;
          seg(a,u,.022,.018,pe,1,1,.29);
        }
      }else seg(ma,bout,.053,.047,pe);
    }
  }
  /* tête : elle suit le ballon des yeux */
  const hd=o.hd===undefined?0:clamp(o.hd,-1.1,1.1),ca=Math.cos(hd),sa=Math.sin(hd),in_=(o.hoche||0)-(o.leve||0);
  /* te : le cou penché en avant ; tp : le visage tourné vers le sol ; ro : la tête penchée sur le côté */
  const cT=Math.cos(o.te||0),sT=Math.sin(o.te||0),cP=Math.cos(o.tp||0),sP=Math.sin(o.tp||0),cR=Math.cos(o.ro||0),sR=Math.sin(o.ro||0),hc=[cou[0]+.215*sR,cou[1]+.215*cT*cR,cou[2]+.012+(o.hoche||0)*.07+.215*sT],
   H=(r,h,f)=>{const c=1-Math.abs(in_)*.12,h1=h*c-in_*f*.6,f1=f*c+in_*h*.6,h2=h1*cP-f1*sP,f2=f1*cP+h1*sP,r3=r*cR+h2*sR,h3=h2*cR-r*sR;return[hc[0]+r3*ca+f2*sa,hc[1]+h3,hc[2]-r3*sa+f2*ca]};
  const tet=(a,b,ra,rb,c,plat=1,bout=1,trait=1)=>pose(rendu.H,a,b,ra,rb,c,plat,bout,trait);
  membre();seg(X(0,-.05,0),[hc[0]-.10*sR,hc[1]-.10*cT,hc[2]-.10*sT],.070,.066,TEINTE(o.peau,.84));
  if(!cha)seg(X(0,-.046,.002),X(0,o.coach?.034:-.010,.004),.101,o.coach?.100:.086,mf,1,.25,.6);
  tet(H(0,-.050,.014),H(0,.030,-.004),.186,.214,pe);
  for(const g of[-1,1]){seg(H(g*.204,-.012,-.008),H(g*.208,.018,-.012),.036,.043,pe);if(fin)seg(H(g*.226,-.002,.006),H(g*.228,.010,.004),.018,.021,TEINTE(o.peau,.80),1,1,0)}
  if(o.ombre)o.ombre(o,hc,hc,.202,2);
  coiffure(tet,H,o);
  if(fin){
    // Le ballon ne voit que la tête d'origine, lunettes comprises ou non.
    // Les volumes ne sont demandés que près du ballon.
    if(o.traits&&volume){
      const contact=(a,b,ra,rb,c,plat=1,bout=1)=>{
        if(bout>=.5)volume(W(...a),W(...b),ra*s,rb*s,plat,bout);
      };
      visage(contact,contact,H,o,X,C(T1.n),cha,taille,poitrine);
      volume=null;
    }
    visage(seg,tet,H,o,X,C(T1.n),cha,taille,poitrine,o.traits);
  }
  /* le numéro : au milieu du dos, incliné comme lui. o.dos : le point ; o.axe : vers la droite, vers le haut, vers l'arrière */
  const dh=v1[1]-v0[1],df=v1[2]-v0[2],dl=hyp(dh,df),ah=dh/dl,af=df/dl,vers=(r,h,f)=>{const dz=Rz*r+Fz*f;return[Rx*r+Fx*f,h*CO+dz*SI,dz*CO-h*SI]};
  const dos=.143*lerp(taille,poitrine,.66);
  o.dos=W(lerp(v0[0],v1[0],.66),v0[1]+dh*.66+af*dos,v0[2]+df*.66-ah*dos);o.axe=[vers(1,0,0),vers(0,ah,af),vers(0,af,-ah)];
}

/* ---------- le visage : pensé pour être lu de loin, vu un peu d'en haut -------------------------------- */
/* la surface de la peau, à r de l'axe et à la hauteur h : tout y est posé, rien ne flotte ni ne s'enfonce */
const PEAU=(r,h)=>{const a=.0346-r*r-(h+.050)*(h+.050),b=.0458-r*r-(h-.030)*(h-.030);return Math.max(a>0?.014+Math.sqrt(a):0,b>0?-.004+Math.sqrt(b):0)+.001};
const TRAITS_BASE=[0,0,0,0,0,0,0];
PF.traitsVisage=valeurs=>{
  if(!Array.isArray(valeurs))return;
  const choix=TRAITS_BASE.map((_,i)=>Number.isInteger(valeurs[i])&&valeurs[i]>=0&&valeurs[i]<=4?valeurs[i]:0);
  return choix.some(Boolean)?choix:undefined;
};
function visage(seg,tet,H,o,X,bl,cha,taille,poitrine,options=TRAITS_BASE){
  const t=o.t,V=(r,h,e=0)=>H(r,h,PEAU(r,h)+e),noir=C('#17100c'),cil=(t*.31+o.id*.37)%1<.035,so=C(o.ch==='#c9963f'?'#8a6535':o.ch==='#8d8d8d'?'#666a6c':'#17100c'),lev=C('#5c211b');
  // Un regard très court précède la tête. Paupières décalées d'un
  // joueur à l'autre, sourcils relevés sur les balles hautes.
  const jeu=!!o.ombre,hauteur=clamp(o.leve||0,-.7,.7);
  const attention=o.veille?.pret||0,joie=Math.abs(o.veille?.joie||0);
  const rythme=(t*(.239+.045*Math.sin(o.id*3))+o.id*.331)%1;
  const ferme=jeu?smooth(.938,.973,rythme)*(1-smooth(.975,1,rythme))*(1-.98*attention):Number(cil);
  const regard=jeu?clamp(o.hd||0,-1,1)*.008:0;
  const haut=jeu?.011*hauteur:0;
  // Chaque choix à zéro reproduit le modèle initial. Tous les traits sont
  // posés sur la surface du crâne, dans le repère animé de la tête.
  const [yeux,ecart,sourcils,nez,bouche,marque,lunettes]=options;
  const axe=[.079,.062,.071,.087,.096][ecart],rose=MELE(o.peau,'#e0483c',.22);
  for(const g of[-1,1]){
    const x=g*axe+regard,y=.025+haut,ouvert=1-ferme;
    if(ferme>.86)seg(V(x-.025,y,.002),V(x+.023,y,.002),.0085,.0085,noir,1,1,0);
    else if(yeux===4){
      const a=V(x,y+.012*ouvert,.004);
      for(const k of[-1,1])seg(a,V(x+k*.027,y-.008*ouvert,.002),.010,.008,noir,1,1,0);
    }else{
      const r=[.0275,.031,.018,.020][yeux]-.013*ferme;
      const dh=[.019,.001,.022,.005][yeux]*ouvert;
      const dx=yeux===3?g*.013:0;
      tet(V(x-dx,y-dh,-.008),V(x+dx,y+dh,-.010),r,r,noir,1,1,0);
      if(ouvert>.26){
        const h=y+dh+.002*ouvert,reflet=Math.min(.0095,r*.36)*ouvert;
        const z=yeux===0?.018*ouvert:(r-.009)*ouvert;
        seg(V(x+dx-.009,h,z),V(x+dx-.009,h+.001,z),reflet,reflet,C(BLANC),1,1,0);
      }
    }
    const sourcil=jeu?.016*hauteur+.007*joie-.012*ferme:0;
    const h=.097+sourcil+(lunettes?.017:0),debut=h-.008*attention;
    const a=V(g*(axe-.033),debut-(sourcils===2?.018:0));
    const b=V(g*(axe+.033),h+(sourcils===2?.013:sourcils===4?-.024:-.004));
    if(sourcils===3){
      const sommet=V(g*axe,h+.014);
      seg(a,sommet,.010,.011,so,1,1,0);seg(sommet,b,.011,.007,so,1,1,0);
    }else{
      const r=[.0125,.021,.017,.010,.008][sourcils];
      seg(a,b,r,sourcils===0?.010:r*.77,so,1,1,0);
    }
    seg(V(g*.122,-.036,-.012),V(g*.126,-.034,-.012),.026,.026,rose,1,1,0);
    if(marque===1||marque===2){
      const c=TEINTE(o.peau,.46);
      for(const [u,v] of [[.065,-.034],[.093,-.048],[.118,-.036]]){
        const p=V(g*u,v,.016);seg(p,p,.0058,.0058,c,1,1,0);
      }
      if(marque===2)for(const u of [.047,.094,.145]){
        const p=V(g*u,-.058,.009);seg(p,p,.005,.005,c,1,1,0);
      }
    }
    if(marque===(g>0?3:4)){
      const p=V(g*.106,-.054,.012);seg(p,p,.009,.009,noir,1,1,0);
    }
  }
  const rn=[.021,.014,.026,.020,.019][nez],large=nez===4?.013:0;
  seg(V(-large,nez===3?.010:nez===4?-.022:-.010,-.006),V(large,nez===3?-.030:-.022,-.004),
    nez===0?.016:rn*.8,rn,TEINTE(o.peau,nez===0?.90:.80),1,1,0);
  const y=-.066+.003*joie,q=o.cf===2||o.cf===11?.020:.001;
  const l=[.040,.054,.034,.045,.052][bouche],rise=[.010,.018,-.002,.000,.010][bouche]+.012*joie;
  const coin=V(-l,y+rise,q),fin=V(l,y+(bouche===3?.017:rise),q);
  const u=V(-.014,y-.002,q),v=V(.014,y-.002,q);
  seg(coin,u,.0085,.0085,lev,1,1,0);seg(u,v,.0085,.0085,lev,1,1,0);seg(v,fin,.0085,.0085,lev,1,1,0);
  if(bouche===4){
    seg(V(-.024,y-.006,q),V(.024,y-.006,q),.020,.020,lev,1,1,0);
    seg(V(-.025,y-.003,q+.014),V(.025,y-.003,q+.014),.009,.009,C(BLANC),1,1,0);
  }
  if(lunettes){
    const c=lunettes===3?C('#96361f'):lunettes===4?C('#c99436'):C('#151a25');
    const carre=lunettes===2||lunettes===3,w=Math.min(.065,axe-.009),h=carre?.046:.057;
    // Monture légèrement cintrée, branches jusqu'aux oreilles.
    const point=(x,y)=>H(x,.026+y,.235-.86*x*x);
    const bord=(a,b)=>seg(a,b,.0078,.0078,c,1,1,0);
    bord(point(-axe+w,.003),point(axe-w,.003));
    for(const g of [-1,1]){
      const N=carre?8:12;
      const coin=i=>{
        const angle=i*TAU/N,arrondi=v=>carre?clamp(v*1.25,-1,1):v;
        return point(g*(axe+w*arrondi(Math.cos(angle))),h*arrondi(Math.sin(angle)));
      };
      let p=coin(0);
      bord(p,H(g*.206,.033,.005));
      for(let i=1;i<=N;i++){const suivant=coin(i);bord(p,suivant);p=suivant}
    }
  }
  /* l'écusson du club, sur le cœur */
  if(!cha){
    const motif=(h,f)=>{const l=lerp(taille,poitrine,clamp((h+.38)/.27));return X(-.072*l,h,f*l)};
    seg(motif(-.142,.130),motif(-.168,.132),.023,.012,bl,.5,1,0);
  }
}

/* ---------- douze coiffures, et la casquette du coach -------------------------------------------------------------------------------
   Les cheveux sont une sphère un peu plus grande que le crâne, décalée en arrière et vers le haut : leur limite est un
   cercle net, du haut du front à la nuque. */
const NH=.72,NF=-.694; /* la direction du décalage : vers le haut et l'arrière */
function coiffure(tet,H,o){
  const c=C(o.ch),f=o.cf,D=PI/180;
  const cale=(v=.06,k=c,l=.0075)=>{const q=H(0,.030+NH*v,-.004+NF*v),e=Math.sqrt(v*v+.0458-2*v*l);tet(q,q,e,e,k)};
  /* un point du crâne : azimut (0 devant), hauteur en degrés, distance au centre */
  const K=(az,e,l=.20)=>H(Math.sin(az*D)*Math.cos(e*D)*l,.030+Math.sin(e*D)*l,-.004+Math.cos(az*D)*Math.cos(e*D)*l);
  const boule=(az,e,r,l)=>{const q=K(az,e,l);tet(q,q,r,r,c)},meche=(a,b,ra,rb,l=.19,k=c,tr=1)=>tet(K(a[0],a[1],a[2]||l),K(b[0],b[1],b[2]||l),ra,rb,k,1,1,tr);
  const levre=()=>{for(const g of[-1,1])tet(H(g*.010,-.040,PEAU(.010,-.040)+.003),H(g*.056,-.054,PEAU(.056,-.054)),.0165,.0105,c,1,1,0)};
  /* la barbe, choisie à part : 1 naissante, 2 moustache, 3 bouc, 4 complète */
  const pousse=()=>{const b=o.ba;if(b===4)barbe();else if(b===2)levre();else if(b===3){levre();tet(H(-.018,-.128,PEAU(.018,-.128)-.020),H(.018,-.128,PEAU(.018,-.128)-.020),.040,.040,c,1,1,.5)}
   else if(b===1){const v=.036,q=H(0,-.050-.93*v,.014+.36*v),e=Math.sqrt(v*v+.0346-2*v*.046)-.004;tet(q,q,e,e,MELE(o.peau,o.ch,.38),1,1,.5)}};
  const barbe=()=>{const v=.036,q=H(0,-.050-.93*v,.014+.36*v),e=Math.sqrt(v*v+.0346-2*v*.046);tet(q,q,e,e,c,1,1,.7);for(const g of[-1,1])tet(H(g*.012,-.040,PEAU(.012,-.040)),H(g*.056,-.056,PEAU(.056,-.056)),.0135,.0100,c,1,1,0)};
  const epis=L=>{for(const[a,e,b,g,r]of L)tet(K(a,e,.205),K(b,g,.268),r,.012,c)};
  if(f===0){cale();meche([-34,50],[2,58],.052,.066,.185);meche([2,58],[34,50],.066,.046,.185);epis([[-160,72,-150,52,.060],[150,62,142,40,.060],[-130,34,-138,14,.055],[170,30,176,8,.058],[120,20,126,2,.050]])} /* court, relevé devant */
  else if(f===1){cale(.07);for(const[a,e,r]of[[-52,40,.058],[-26,52,.064],[2,54,.066],[29,51,.064],[55,40,.058],[-80,30,.056],[82,30,.056],[-60,68,.066],[0,78,.072],[60,68,.066],[-115,50,.066],[115,50,.066],[180,62,.068],[-150,30,.062],[150,30,.062],[180,20,.060]])boule(a,e,r,.198)} /* bouclé */
  else if(f===2)cale(.020,MELE(o.peau,o.ch,.40)); /* crâne rasé */
  else if(f===3){cale();meche([-40,46],[8,56],.040,.054,.188);meche([8,56],[40,46],.054,.038,.188); /* queue de cheval, élastique rouge */
    const b=Math.sin(o.t*3+o.id)*.02+(o.run||0)*Math.sin((o.ph||0)*2)*.05,q=H(0,.125,-.235);tet(H(0,.120,-.205),q,.050,.048,C('#d71932'),1,.4,.7);tet(q,H(b*.5,.060,-.300),.058,.062,c);tet(H(b*.5,.060,-.300),H(b,-.110,-.305-(o.run||0)*.06),.062,.024,c)}
  else if(f===4){cale(.17);const q=[.030+NH*.17,-.004+NF*.17];for(const[a,e]of[[0,48],[-42,40],[42,40],[-80,30],[80,30],[-20,78],[40,76],[180,70],[-120,20],[120,20],[180,20],[-150,55],[150,55]]){const l=.205,p=H(Math.sin(a*D)*Math.cos(e*D)*l,q[0]+Math.sin(e*D)*l,q[1]+Math.cos(a*D)*Math.cos(e*D)*l);tet(p,p,.078,.078,c)}} /* afro */
  else if(f===5){cale(.066);meche([-48,40],[-6,58],.036,.056,.188);meche([-6,58],[46,42],.056,.036,.188);for(const g of[-1,1])tet(H(g*.165,.060,-.075),H(g*.150,-.185,-.090),.078,.052,c);tet(H(0,.060,-.120),H(0,-.205,-.130),.150,.095,c,.62)} /* cheveux longs */
  else if(f===6){cale(.066);meche([-22,62],[20,62],.060,.060,.180);const q=l=>H(0,.030+NH*l,-.004+NF*l);tet(q(-.006),q(.032),.2235,.2255,C(BLANC),1,.03,.7)} /* bandeau */
  else if(f===7){cale();meche([-40,45],[0,54],.034,.046,.190);meche([0,54],[40,45],.046,.034,.190);const q=H(0,.262,-.115);tet(H(0,.225,-.095),H(0,.235,-.100),.060,.058,C('#d71932'),1,.5,.6);tet(q,q,.086,.086,c)} /* chignon */
  else if(f===8){cale(.030,MELE(o.peau,o.ch,.62));const P=[[0,44],[0,62],[0,82],[180,72],[180,50],[180,28]],l=[.214,.240,.244,.238,.226,.212];for(let i=0;i<5;i++)tet(K(...P[i],l[i]),K(...P[i+1],l[i+1]),.036,.036,c,1.55)} /* crête */
  else if(f===9){cale(.064);for(const[a,e,h]of[[-58,38,-.075],[-86,34,-.125],[-112,34,-.150],[-140,34,-.165],[180,36,-.170],[140,34,-.160],[112,34,-.150],[86,34,-.120],[58,38,-.080]]){const b=Math.sin(o.t*2.6+a+o.id)*.010+(o.run||0)*Math.sin((o.ph||0)*2)*.02,p=.232;tet(K(a,e,.196),H(Math.sin(a*D)*p+b,h,-.004+Math.cos(a*D)*p),.046,.034,c)}meche([-30,54],[6,60],.046,.054,.188);meche([6,60],[36,50],.054,.044,.188)} /* locks */
  else if(f===10){cale(.064);epis([[-150,60,-158,38,.062],[165,52,158,28,.062],[-120,30,-128,10,.055],[140,16,146,-4,.055],[-170,18,-172,-6,.055]]);meche([-44,44],[-14,58],.044,.070,.186);meche([-14,58],[28,54],.070,.060,.186);meche([28,54],[62,34],.060,.034,.190)} /* mèche sur le côté */
  else if(f===12){const k=C(o.ten.f),q=K(0,90,.262);cale(.052,k);tet(q,q,.026,.026,k,1,1,.5);tet(H(0,.112,.150),H(0,.082,.292),.128,.100,k,.24,.9)} /* casquette */
  else{cale(.056);meche([-36,48],[36,48],.040,.040,.190);epis([[-165,66,-155,46,.052],[155,50,148,30,.052],[-140,24,-146,6,.048],[172,16,176,-4,.048]])} /* très court */
  pousse();
}

/* Le dessin reste celui de joueur.src.js. Ces trajectoires sont exprimées
   dans le repère du bassin, en mètres pour un joueur de 1,50 m.
   Chaque événement garde sa propre horloge, même après le départ de la balle. */
const vuDe=(c,j,s)=>{const b=c.b,X=(b.x-j.x)/s,Z=(b.y-j.y)/.5/s,C=Math.cos(j.d),S=Math.sin(j.d);return[Z*C-X*S,(b.z+.14*c.Tj)/s,X*C+Z*S]};
/* Le pied suit le tibia dans le plan de flexion du genou. Même quand
   la jambe passe au-dessus du bassin, la pointe ne se retourne pas.
   Le repère vient des trois articulations, jamais d'un angle d'écran. */
function cheville(h,k,a,t,p,sol){
 const diff=(u,v)=>u.map((x,i)=>x-v[i]);
 const unit=v=>{const l=hyp(...v)||1;return v.map(x=>x/l)};
 const dot=(u,v)=>u[0]*v[0]+u[1]*v[1]+u[2]*v[2];
 const cross=(u,v)=>[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]];
 const tibia=unit(diff(k,a)),axe=unit(cross(diff(h,k),tibia)),avant=cross(axe,tibia);
 const cible=unit(diff(p,t)),incl=clamp(Math.asin(clamp(dot(cible,tibia),-1,1)),-.73,.42);
 // Limiter la torsion autour du tibia. Pas de changement de branche à ±π.
 const lacet=clamp(Math.atan2(dot(cible,axe),Math.max(.38,dot(cible,avant))),-.50,.50);
 const dir=avant.map((x,i)=>Math.cos(incl)*(x*Math.cos(lacet)+axe[i]*Math.sin(lacet))+tibia[i]*Math.sin(incl));
 const hauteur=a[1]+sol,appui=1-smooth(.065,.14,hauteur);
 const fond=Math.max(-.018*appui,.052-hauteur-.119*dir[1],.058-hauteur+.029*dir[1]);
 for(let i=0;i<3;i++){
  const base=a[i]+(i===1?fond:0);
  t[i]=base-.029*dir[i];p[i]=base+.119*dir[i];
 }
}

function posture(c,j,o){
  if(j.role==='rond'||j.ge?.length)o.cheville=cheville;
  o.be=o.ga=o.te=o.tp=o.ro=o.acc=o.ep=o.eg=0;
  // Le pied reste au sol pendant la prise d'information. Le bassin
  // se décale sur un seul appui et l'épaule opposée s'ouvre.
  if(j.role==='rond'&&!j.sort&&j.pieds){
    const phase=j.ph||0,t=c.t,libre=1-(o.run||0);
    const poids=Math.sin(t*1.83+phase+.62*Math.sin(t*.73+phase));
    const souffle=Math.sin(t*2.7+phase),appel=j.ouverture||0;
    const regard=clamp(o.hd||0,-.8,.8);
    const p=o.pieds=j.pieds,charge=p?.charge||0,frein=p?.frein||0;
    const elan=p?.elan||0,bras=p?.bras||0;
    const signal=j.signal||0,ouvre=j.intention||0;
    o.be=.233*elan-.116*frein+.13*ouvre;
    o.ga=.72*charge-.067*regard;
    o.te=-.04*elan+.065*frein;
    o.ro=-o.ga*.52;
    // L'épaule accompagne le pied opposé. Sur un pas chassé,
    // le bassin tourne moins et reste prêt à pivoter vers la passe.
    o.bassin=(j.offre?.104:.178)*bras;
    o.clavicule=-.023*bras;
    o.coude=.28*bras-.17*signal;
    o.recul=-.053*frein;
    const reaction=j.reaction,depuis=t-(reaction?.t??t);
    const joie=reaction&&depuis>0&&depuis<.95?
      smooth(0,.224,depuis)*(1-smooth(.402,.95,depuis))*libre*(1-appel):0;
    o.be-=.135*joie;o.ga+=.107*joie*(reaction?.cote||0);
    o.veille={
      joie:joie*(reaction?.cote||0),deux:reaction?.grand?joie:0,
      r:libre*(.042*poids+.035*regard+charge),
      flex:libre*(.022*(1-poids*poids)+.027*appel+.042*ouvre+.077*frein+(p?.flex||0)),
      epaule:libre*(.25*regard-.083*poids-.26*bras),
      bras:libre*(.026*Math.sin(t*1.83+phase-.56)+.012*souffle),
      pret:libre*appel,course:bras,signal,ouvre
    };
  }
  const L=j.ge;if(!L||!L.length)return;
  const t=c.t,B=vuDe(c,j,o.s),ja=[{w:0},{w:0}],ma=[{w:0},{w:0}];
  const aller=(k,x,w)=>o[k]=lerp(o[k]||0,x,w);
  const vers=(T,g,w,q)=>{
    const J=T[g>0?1:0];if(w<=0)return;
    if(!J.w)Object.assign(J,q,{w});
    else{
      // Mélange continu, y compris si le même pied doit rejouer.
      const total=w+J.w*(1-w);
      for(const k in q)J[k]=lerp(J[k],q[k],w/total);
      J.w=total;
    }
  };
  let actif=0;
  for(const e of L){
   const q=t-e.tc,f=t-e.tf,n=e.n,g=e.g,G=PF.touches[n];
   if(G){
    const velo=n==='bicyclette',scorpion=n==='scorpion',ciseau=n==='ciseau';
    const lateral=ciseau||n==='pivot',revers=n==='talon'||n==='talonSaute'||n==='pigeon'||scorpion;
    const haut=G.nuque||n==='front',tete=n==='tete'||n==='teteSautee';
    // L'appel est piloté par le pied d'appui, pas par le début de l'armé.
    const saut=G.saut||0,d=Math.sqrt(saut/9.1);
    const av=Math.max(G.av+.125,(G.saut?Math.sqrt(G.saut/6.25)+.38:0)),ret=velo?1.09:ciseau?.77:scorpion?.68:saut?.55:haut?.46:.50;
    const finTour=G.tour&&e.T?e.T:0;
    // Si une passe est brève, partir de la pose courante au premier
    // instant disponible. Ne jamais commencer au milieu de l'armé.
    const debut=Math.max(e.apresTour?-.22:-av,(e.debut??(e.tc-av))-e.tc);
    const termine=finTour&&L.some(p=>p.apresTour&&Math.abs(p.tc-e.tc-finTour)<.02);
    const sortie=termine?smooth(finTour-.12,finTour+.055,f):smooth(finTour+.045,finTour+ret,f);
    const k=smooth(debut,saut?-d:-.028,q)*(1-sortie);
    if(!k&&!(G.tour&&e.T&&q<e.T&&q>=0))continue;
    const onde=(a,b,d,x=q)=>smooth(a,b,x)*(1-smooth(b,d,x));
    const arm=onde(-av,-.175,.012),frappe=smooth(-.17,.085,q);
    const effort=e.force??.65,axe=e.axe||0,angleSortie=e.ecart||0;
    const choc=e.choc??.7,allonge=(e.sortie||0)*.014;
    const retour=onde(0,.12,.43,f),direction=Math.sin(e.direction??angleSortie);
    const pente=clamp(((e.descente||2.8)-1.4)/4);
    const reponse=clamp(.65*(e.entree||0)/6+.35*pente);
    // Le premier appui absorbe l'arrivée. La jambe guide ensuite le
    // ballon dans le prolongement de la passe réellement partie.
    const frein=reponse*onde(-.144,.012,.215);
    const transfert=choc*retour;
    const amorti=onde(-.07,.062,.28),charge=onde(-av,-.11,.115);
    const relache=onde(-.05,.14,.45,f),balance=onde(-av,-.055,.46,f);
    const torsion=clamp(axe*.53+angleSortie*.32,-.72,.72);
    const accompagne=G.tient?0:1;
    const suite=onde(-.025,.095,.34,f),passe=e.renvoi?1:.56;
    const appui=G.tient?PF.appui(e,t):{h:0,cote:0};
    const rel=G.tient?smooth(-.075,.115,f):0;
    // La poussée se prolonge dans le vol. A la réception, le genou
    // fléchit avant que le bassin remonte, le bras amortit un peu plus tard.
    const vol=saut?Math.max(0,saut-9.1*q*q):0;
    const appel=saut?onde(-d-.21,-d-.073,-d+.018):0;
    const reception=saut?onde(d-.023,d+.078,d+.305):0;
    const sol=.108*appel+.132*reception;
    const air=saut?smooth(-d,-d+.125,q)*(1-smooth(d-.135,d,q)):0;
    const croisement=n==='hop'||n==='crossover',double=n==='doubleTour';
    const phase=finTour?clamp(q/finTour):0;
    const amplitude=Math.sin(PI*phase)**2;
    // Un tour simple garde son appui. Sur les variantes sautées le
    // décollage occupe seulement la partie centrale de l'orbite.
    const milieu=double?.5:.415,demi=double?.292:.30;
    const envol=(croisement||double)?Math.max(0,1-((phase-milieu)/demi)**2):0;
    const bond=envol*(double?.19:.137);
    o.y=Math.max(o.y,vol+bond);
    actif=Math.max(actif,k,amplitude);
    // Appui sous la hanche opposée. Les bras précèdent le pied et
    // se referment après le contact, à des hauteurs légèrement différentes.
    const poids=G.nuque||n==='front'||tete||n==='genoux'||n==='poitrine'?0:1;
    const avance=smooth(-.21,.15,q),bal=poids*(avance-.46);
    let be=.105*arm-.09*frappe,ga=-g*.115*poids,te=.10,tp=.19;
    let acc=.048*arm+.018*onde(.06,.17,.34,f)+sol;
    // Le bassin passe sur l'appui avant la frappe. L'épaule opposée
    // se libère ensuite. Une passe courte garde une amplitude réduite.
    const simple=!velo&&!ciseau&&!scorpion&&!haut&&!G.nuque&&!G.tient;
    if(simple){
      const piedFixe=poids*(1-air);
      aller('transfert',-g*.060*piedFixe*balance+.024*torsion*relache,k);
      aller('recul',-.043*charge+.027*relache*effort-.022*frein,k);
      aller('torsion',g*(.052*arm-.079*relache)*effort-.08*torsion*balance-.058*direction*retour,k);
      acc+=.037*amorti*(1-effort)-.024*relache*effort+.027*frein-.015*transfert;
      be+=.059*frein-.08*transfert;
      ga+=direction*.075*retour;
      ga+=.090*torsion*balance;
      if(!tete&&!revers){
        te=.16*charge-.095*relache;tp=.245*charge-.115*relache;
        aller('hd',clamp(torsion*.67,-.50,.50)*smooth(-.195,.078,q),k*.85);
      }
    }
    // La hanche initie le transfert. L'épaule puis le poignet
    // rattrapent le mouvement avec des retards distincts.
    const style=Math.sin((j.num||o.id||0)*2.4+e.tc*1.71);
    const delai=.028+.016*style;
    const prepare=onde(-av,-.135-delai,.078);
    const suit=onde(0,.15+delai,.45,f);
    const reprise=onde(.09,.245+delai,.49,f);
    const elan=.60+.32*effort+.08*style;
    if(simple&&!tete&&!revers){
      const ressort=poids*elan;
      acc+=.035*prepare-.018*suit+.032*reprise;
      be+=.081*prepare-.08*suit+.095*reprise;
      ga+=g*ressort*(-.065*prepare+.11*suit-.052*reprise);
      te+=.13*prepare+.145*suit-.07*reprise;
      tp+=.082*prepare+.123*suit-.05*reprise;
      o.torsion+=g*k*ressort*(.046*prepare-.075*suit+.031*reprise);
      o.transfert+=g*k*ressort*(-.023*prepare+.046*suit-.019*reprise);
      o.recul+=k*ressort*(-.024*prepare+.042*suit-.012*reprise);
    }
    if(simple&&!tete&&!revers){
      // La rotation part des hanches, la cage thoracique suit et le
      // coude freine après la main lors du retour en position neutre.
      const pousse=onde(-av,-.09,.12),libere=onde(-.09,.064,.30,f);
      const pivot=g*poids*elan;
      aller('bassin',pivot*(.174*pousse-.22*libere+.06*reprise),k);
      aller('clavicule',pivot*(-.035*prepare+.052*suit-.022*reprise),k);
      aller('coude',pivot*(.48*prepare-.62*suit+.29*reprise),k);
      aller('ro',-.31*ga,k);
    }
    let largeur=.38+.063*arm+.04*frappe,brasH=.79+.095*arm-.045*suite;
    const pied=(side,w,r,h,z,incl=0,angle=.06,ouverture=.16)=>{
      // Pôle du genou perpendiculaire au tibia visé dans le plan
      // sagittal. Il reste devant, y compris sur une flexion arrière.
      const dz=z+.12*Math.sin(be),dy=.57-acc-h;
      const den=Math.max(.12,hyp(dz,dy)),long=.124*Math.cos(incl);
      vers(ja,side,w,{r,h,f:z,gr:ouverture,gh:dz/den,gf:dy/den,
        pr:long*Math.sin(angle),ph:.124*Math.sin(incl),pf:long*Math.cos(angle)});
    };
    // Un contrôle accompagne la descente. Un renvoi prend de
    // l'amplitude derrière le genou puis accélère dans les derniers cm.
    const basDuCorps=['pied','droit','gauche','interieur','exterieur','pichenette','aveugle','volee'].includes(n);
    const tire=e.renvoi&&basDuCorps,controle=!e.renvoi&&basDuCorps;
    // Remise en cloche : moins de recul du talon, puis la pointe
    // accompagne la montée de la balle. Garder la hauteur au contact.
    // La durée de préparation dépend du partenaire. Une passe
    // voisine demande moins d'armé, un contrôle haut amortit plus.
    const profondeur=clamp((e.sortie||0)/6);
    const vitesse=tire?(.367+.497*effort+.077*style):.47+.151*pente;
    const arme=onde(-.42,-.19,-.018),detente=onde(-.127,.07,.29);
    const pendule=onde(-.33,-.105,.075)-.93*onde(-.087,.122,.41,f);
    const repriseAppui=onde(.128,.286,.477,f);
    if(basDuCorps){
      const energie=vitesse*poids;
      const absorbe=onde(-.086,.092+.024*style,.352,f);
      const rebond=onde(.066,.24+.028*style,.486,f);
      const plante=onde(-.284,-.113,.072);
      if(j.pieds){
        // Cheville et genou porteurs prennent d'abord la charge.
        // Le coude revient après le bassin, le regard reste stabilisé.
        const lateral=g*(.67+.33*style);
        const prend=.041*plante+(.036+.03*pente)*absorbe-.031*rebond;
        o.transfert-=k*lateral*prend;
        o.bassin+=k*g*.081*(plante-.62*rebond);
        o.torsion-=k*g*.122*(absorbe-.48*rebond);
        o.clavicule+=k*g*.027*(absorbe-rebond);
        acc+=.035*plante+.039*pente*absorbe-.022*rebond;
        brasH+=.062*plante-.03*absorbe+.034*rebond;
        largeur+=.036*absorbe;
      }
      if(j.pieds){
        // Flexion du genou porteur puis déroulé du pied. La tête
        // reste avec le ballon jusqu'à la fin de l'amorti.
        const releve=onde(-.13,.089,.314,f);
        const roule=k*(tire?.172+.237*effort:.066+.07*pente)*releve;
        if(roule>(o.roule||0)){o.roule=roule;o.porteur=-g}
        const sortie=tire?smooth(.012,.242,f):0;
        const suitBalle=clamp(-(j.lev||0),-.35,.4)*(1-.66*sortie);
        tp+=.59*suitBalle-.17*sortie;
        te+=.21*suitBalle-.102*sortie;
        if(n!=='aveugle')aller('hd',clamp((j.hd||0)*.78+.22*direction*sortie,-.93,.93),k*.84);
        // Le coude opposé prolonge le geste après la frappe.
        const rappel=onde(.03,.195,.46,f);
        o.coude=(o.coude||0)-g*k*.32*rappel;
        o.clavicule=(o.clavicule||0)+g*k*.023*rappel;
        o.recul+=k*(.031*releve-.029*rappel);
      }
      // Bassin en avance sur la ligne d'épaules, tête stabilisée.
      o.bassin+=k*g*energie*(.26*arme-.31*detente+.12*repriseAppui);
      o.torsion+=k*g*energie*.075*pendule;
      o.transfert+=k*g*energie*(-.06*arme-.04*detente+.053*repriseAppui);
      be+=energie*(.185*arme-.16*detente+.225*repriseAppui);
      ga-=g*energie*(.13*arme+.155*detente-.093*repriseAppui);
      acc+=energie*(.055*arme-.028*detente+.066*repriseAppui);
      te+=.17*arme-.07*detente;
      tp+=.23*arme-.183*detente;
      aller('ro',-.53*ga,k);
      largeur+=.062*arme+.07*detente;
      brasH+=.093*arme+.065*detente-.139*repriseAppui;
      if(controle){
        const amortit=onde(-.085,.067,.252);
        acc+=(.024+.046*pente)*amortit;be+=.108*amortit;tp+=.15*amortit;
      }
    }
    if(G.nuque){
      be=1.065+.04*rel;te=1.26+.04*rel;tp=.91-.29*rel;
      const plonge=onde(-.38,-.16,.01),redresse=onde(.014,.205,.44,f);
      acc=.045-appui.h+.111*plonge+.048*redresse;
      ga=g*appui.cote*.52-.38*g*rel;brasH=.70+.21*plonge-.11*redresse;largeur=.465;
      be+=.21*plonge-.38*redresse;te-=.39*redresse;
      aller('torsion',g*(.45*appui.cote-.124*rel),k);
      aller('hd',g*(appui.cote-.67*rel),k);
      aller('transfert',g*(.06*plonge-.096*rel),k);
    }else if(tete||n==='front'){
      const coup=smooth(-.14,.073,q);
      if(tete){
        be=-.155+.295*coup;te=-.23+.46*coup;tp=-.24+.32*coup;
        const fouet=onde(-.32,-.115,.005),suit=onde(0,.115,.39);
        be+=-.292*fouet+.377*suit;te+=-.175*fouet+.288*suit;
        tp+=-.21*fouet+.21*suit;
        // Déplier la jambe au moment où le front part vers la balle.
        // La nuque accompagne le coup sans bloquer la tête en haut.
        const pousse=onde(-.13,.008,.18);
        acc+=.067*fouet+.092*suit-.009*pousse;
        be+=.017*pousse;te+=.025*pousse;
        o.recul=(o.recul||0)+k*.006*pousse;
        aller('hoche',-.33+.67*coup,k);brasH+=.173*(1-coup)-.108*suit;
        largeur+=.094*fouet-.105*suit;
      }else{
        be=-.055-.14*rel;te=.12-.22*rel;tp=-.57+.41*rel;
        acc=.023-appui.h;largeur=.445;
      }
    }else if(n==='epaule'||n==='opposee'){
      const hausse=smooth(-.13,.052,q)*(1-smooth(.07,.24,q));
      const baisse=onde(-.33,-.14,.005),relance=onde(.002,.134,.42);
      ga=-g*(.035+.128*hausse-.18*baisse+.17*relance);te=.02;tp=.035;
      acc+=.112*baisse+.071*relance;
      aller('torsion',g*(.1*baisse-.086*relance),k);
      aller('transfert',-g*(.094*baisse-.078*relance),k);
      brasH+=.065*baisse+.115*relance;
      aller('ro',-g*.416,k);o.eg=g;aller('ep',hausse+.77*onde(-.141,0,.137),k);
      if(n==='opposee')aller('hd',-g*.69,k);
    }else if(n==='poitrine'){
      // Le sternum s'efface à la réception, les bras restent ouverts.
      const amorti=smooth(-.036,.143,q);
      const ouvre=onde(-.42,-.142,.022),repli=onde(.05,.203,.49,f);
      be=.065-.37*amorti-.22*ouvre+.41*repli;te=-.305+.43*repli;tp=.224+.131*repli;
      largeur=.47+.062*ouvre-.156*repli;brasH+=.253*ouvre+.099*amorti-.13*repli;
      aller('recul',.07*ouvre-.088*amorti+.08*repli+.022*onde(-.2,-.019,.094),k);
      acc+=.067*amorti;
    }else if(n==='genoux'){
      // Les chaussures restent au sol pendant la pince.
      acc=.131-appui.h;be=-.14;te=.02;tp=.24;
      for(const side of [-1,1])pied(side,k,.156,.052,.09,-.17,.23,.04);
    }else if(n==='cuisse'){
      const l=frappe-.84+.12*transfert-.42*reprise;
      be=-.095-.08*suite+.22*arme+.18*repriseAppui;
      ga-=g*(.16*arme+.111*suite);brasH+=.16*arme-.129*repriseAppui;
      tp+=.18*arme;acc+=.086*arme+.043*repriseAppui;
      pied(g,k,.123,.305+.235*l+.046*suite+.043*onde(-.192,0,.19),.237+.108*l,-.73+.24*frappe,.12);
    }else if(revers){
      const lat=n==='pigeon',swing=smooth(-.215,.105,q);
      const plonge=onde(-.307,-.084,.053),tombe=onde(.008,.188,.47);
      be=(scorpion?1.22:lat?.53:.54)*(.44+.56*swing)+.18*plonge+.28*tombe;
      te=be*.85;tp=be*.65;ga=-g*(lat?.23:.105);
      const h=G.z-saut-.105+(swing-.748)*(scorpion?.74:.43)+.055*transfert;
      pied(g,k,G.v,h,G.u+.10*(1-swing),-.42-1.36*swing,lat?.37:.06,.095);
      aller('hd',g*(.74*plonge+.41*tombe),k);
      aller('torsion',g*(.079*plonge-.094*tombe),k);
      aller('transfert',-g*(.092*plonge+.057*tombe),k);
      if(scorpion)brasH=.57;else{brasH+=.186*plonge-.073*tombe;largeur+=.077*plonge}
    }else{
      const interne=n==='interieur'||n==='poseInterne',externe=n==='exterieur'||n==='poseExterne';
      const croise=n==='croise'||n==='clipper'||n==='foulard';
      const angle=interne?1.04:externe?-.61:croise?-.91:lateral?.47:.05;
      const pique=n==='pichenette',bloque=!!G.tient;
      const incl=bloque?.21+.16*rel:pique?-.24+.82*frappe:-.48+.55*frappe+.16*suite;
      const r=G.v-.096*Math.sin(angle);
      const z=G.u-.096*Math.cos(angle)*Math.cos(incl);
      const h=G.z-saut-.078-.096*Math.sin(incl)+appui.h
        -(n==='volee'?.030:ciseau?.052:externe&&!bloque?.060:velo?.061:.006);
      // Dégager le tibia en ouvrant la hanche. Le ballon doit être
      // joué par le dessus du pied. La cheville ne compense pas le genou.
      const dessus=['pied','droit','gauche','aveugle','pichenette'].includes(n)||G.tour;
      const arrive=onde(-.194,-.006,.17);
      const delta=frappe-smooth(-.17,.085,0);
      // Temps du genou, puis extension de la jambe. La vitesse n'est
      // pas nulle à l'impact. Pour un amorti le pied accompagne la chute.
      let bas=delta*(velo?.55:ciseau?.53:bloque?.13:(.145+.162*effort)*passe)+(.017+.044*effort)*suite+.042*transfert;
      const oriente=(.075*axe*delta+.082*Math.sin(angleSortie)*suite+
        .095*direction*retour)*accompagne;
      // D'abord le genou se referme, ensuite la pointe revient vers
      // le sol. La frappe suivante peut reprendre ce trajet en cours.
      const plie=(!bloque&&!croise&&!saut&&!G.tour)?onde(.05,.242,.47,f)*elan:0;
      const recul=.12*arm*(.64+.65*effort);
      let avant=delta*(croise?.07:velo?-.15:.24*passe)-recul+.055*effort*suite+allonge*retour;
      if(basDuCorps){
        // Le talon décolle avant le coup de pied. Allonge complète
        // au renvoi, retrait du pied pour amortir une réception.
        const retourPied=onde(.095,.221,.414,f);
        if(tire){
          const bascule=onde(-.385,-.17,-.014);
          const extension=onde(.004,.092,.259,f);
          avant+=vitesse*(-.151*bascule+(.026+.062*profondeur)*extension+.048*retourPied);
          bas+=vitesse*(.07*bascule+.15*extension+.074*retourPied);
        }else{
          bas+=(.041+.071*pente)*onde(-.217,-.068,.002)-(.048+.044*pente)*onde(0,.063,.20);
          avant+=.054*onde(-.245,-.094,0)-.091*onde(0,.103,.293);
        }
      }
      if(n==='clipper'){
        // La jambe de frappe passe derrière le mollet d'appui.
        // Porter le bassin à l'opposé du ballon en gardant la semelle.
        const efface=onde(-.305,-.032,.246);
        o.transfert+=g*k*.060*efface;
        o.recul+=.031*k*efface;
        ga-=g*.122*efface;
        avant-=.023*efface;
      }
      if(n==='aveugle')aller('hd',-g*.94,k);
      if(lateral){ga=-g*(ciseau?.86:.47);be=-.16;te=-.09;aller('ro',g*.23,k)}
      if(n==='pivot')o.d+=g*.54*(smooth(-.32,.22,q)-smooth(-.32,.22,0))*k;
      if(n==='volee')be-=.25*onde(-.186,.035,.28);
      if(velo){
        // Ciseaux des jambes, descente sur le flanc, appui du bras,
        // retour accroupi puis debout. Le bassin descend avant le buste.
        const couche=smooth(-.295,.025,q),tombe=smooth(.012,.305,q);
        const releve=smooth(.355,.85,q),plie=smooth(.055,.48,q);
        be=-1.38*couche+.92*releve+.49*smooth(.56,.92,q);
        te=be*.74;tp=be*.53;ga=-g*.34*tombe;acc=.39*tombe-.21*releve+.114*appel;
        brasH=.76-.58*tombe+.31*releve;
        pied(g,k,r,lerp(h+bas,.058,plie),lerp(.29-.09*(frappe-.75)+.10*smooth(.06,.32,q),.39,plie),incl,angle);
      }else{
        if(ciseau){acc+=.123*onde(.115,.285,.58);ga*=1-smooth(.135,.52,q)}
        if(dessus){
          // Le talon reste en retrait de la verticale du ballon.
          // Recul du bassin dès la montée, pointe relevée au contact.
          o.recul-=k*.063*arrive;
          avant-=.029*arrive;
          bas-=(n==='pichenette'?.023:.007)*arrive;
        }
        if(n==='interieur'||n==='exterieur'){
          // Le genou s'écarte de la ligne du ballon sur les bords du pied.
          o.recul-=k*arrive*(interne?.109:.076);
          avant-=arrive*(interne?.031:.039);
          bas+=arrive*(interne?-.006:.008);
        }
        bas+=arrive*(ciseau?.037:n==='volee'?.016:0);
        pied(g,k,r-(croise?.21:.045)*delta+g*oriente,Math.max(.052,h+bas-.14*plie),z+avant-.235*plie,incl-.53*plie+(dessus?.196:n==='interieur'?.152:n==='exterieur'?.067:0)*arrive,angle+g*torsion*.34*suite,
          interne?.53:externe?.38:croise?.07:lateral?.68:dessus?.14+.36*arrive:.14);
      }
    }
    if(saut){
      // La jambe libre ne se replie qu'après la dernière poussée.
      const replie=smooth(-d+.024,d-.044,q);
      const h=velo?lerp(.43,.07,replie):ciseau?lerp(.34,.078,replie):scorpion?.29:.135;
      const extension=velo?.25:ciseau?.225:scorpion?-.25:-.085;
      const pose=velo?smooth(-d,-d+.145,q)*(1-smooth(.47,.80,q)):air;
      pied(-g,pose,.137,h,extension,-.47);
      if(tete)pied(g,air,.13,.115,.045,-.54);
      if(!velo){
        be+=.15*appel+.19*reception;
        te+=.115*appel+.14*reception;
        ga-=g*.085*reception;
        brasH+=.09*air-.08*reception;
      }
    }
    // Les acrobaties ont chacune une sortie distincte. Un retour
    // vertical après un retourné donnerait l'impression de flotter.
    if(velo){
      const repousse=onde(.325,.613,.936),appui=smooth(.08,.286,q)*(1-smooth(.56,.857,q));
      const pivote=smooth(.054,.348,q)*(1-smooth(.637,.93,q));
      const enroule=onde(.24,.57,.97);
      // Contact du flanc, regroupement des jambes, poussée sur une
      // main, une semelle revient sous le corps avant la seconde.
      ga-=g*.43*pivote;
      be+=.31*enroule+.49*repousse;
      te+=.43*enroule+.21*repousse;tp+=.36*enroule;
      acc+=.067*repousse;
      aller('transfert',-g*.115*pivote,k);
      aller('torsion',g*(.086*air-.114*appui+.093*repousse),k);
      aller('hd',g*.57*pivote,k);
      aller('ro',g*.33*pivote,k);
      const replie=smooth(.32,.566,q)*(1-smooth(.78,1.02,q));
      pied(-g,replie,.152,.058,-.115,-.20);
      pied(g,onde(.34,.605,.976),.196,.06,.215,-.16);
    }else if(ciseau||n==='pivot'){
      // La jambe opposée emmène la rotation et reprend la charge.
      const taille=ciseau?1:.63;
      const croise=onde(-.247,-.09,.071),reception=onde(.07,.31,.642);
      o.bassin=g*taille*k*(.37*croise-.42*reception);
      aller('torsion',g*taille*(.139*croise-.155*reception),k);
      aller('transfert',g*taille*(.071*croise-.089*reception),k);
      be+=taille*(.23*croise+.47*reception);
      te+=taille*(.16*croise+.38*reception);
      tp+=taille*.31*reception;
      ga-=g*taille*(.19*croise-.15*reception);
      // Ne pas ramener la cheville en ligne droite à travers la hanche.
      // Elle redescend d'abord devant le corps avant de se replier.
      const repli=smooth(.054,.423,q);
      if(ciseau)pied(g,onde(.044,.382,.708),.27,.082,.415-.535*repli,-.38);
      else pied(g,onde(.073,.29,.514),.27,.086,-.12,-.38);
    }else if(scorpion){
      // Plongeon en avant, la jambe de rappel est pliée en retard.
      // Les bras passent sous les épaules pour freiner la descente.
      const plonge=onde(-.25,-.006,.255),rappel=onde(.035,.232,.49);
      be+=.30*plonge;te+=.27*plonge;
      acc+=.138*rappel;
      aller('recul',.131*plonge+.17*rappel,k);
      pied(-g,air,.155,.245+.128*plonge,-.335,-.67);
      pied(g,onde(.088,.282,.6),.206,.11,-.22,-.54);
    }
    if(G.tour&&e.T&&q>=0&&q<e.T){
      const p=q/e.T,autre=n==='hop'||n==='crossover',side=autre?-g:g;
      const a=TAU*G.tour*p-PI/2,r=autre?.187:.205;
      // Sur la portion haute, rapprocher la jambe de la hanche.
      const sommet=.5+.5*Math.sin(a),passage=Math.sin(PI*p);
      // Lors du croisement, la jambe de rappel passe derrière la
      // trajectoire. Commencer à la retirer dès que la pointe a franchi
      // le sommet, sans attendre la descente complète du ballon.
      const w=smooth(0,autre?.399:.106,p)*(1-smooth(autre?.568:.888,1,p));
      // Centre de l'orbite sur le ballon en vol, dans le repère du joueur.
      const repli=autre?smooth(.61,.952,p):0;
      pied(side,w,B[0]*side+Math.cos(a)*r+.135*repli,
        B[1]+Math.sin(a)*r-o.y-.015-.022*sommet-.105*repli,
        B[2]-.092+.052*passage-(autre?.035:.056)*sommet+(autre?.11*onde(.61,.84,1,p):0),.14*sommet-.19,.06,.22);
      if(!autre)pied(-g,amplitude,.126,.052+.065*envol,-g*.035,-.2);
      if(autre){
        const pose=smooth(0,.25,p)*(1-smooth(.78,1,p));
        pied(g,pose,n==='hop'?.15:.083,.052+.14*envol,n==='hop'?.028:.15,-.18);
      }
      ga+=side*(.14*Math.cos(a)-.11)*w;
      be-=.13*amplitude;acc+=.022*onde(.51,.68,.94,p);
      o.torsion=(o.torsion||0)+side*.09*Math.cos(a)*w;
      for(const b of [-1,1]){
        const oppose=b*side;
        const arc=Math.sin(TAU*p-.62);
        vers(ma,b,w,{r:.441+.048*sommet,h:.81+oppose*(.055+.112*arc),
          f:.091-.129*oppose*Math.cos(a*.5)});
      }
    }
    aller('be',be,k);aller('ga',ga,k);aller('te',te,k);aller('tp',tp,k);aller('acc',acc,k);
    for(const b of [-1,1]){
      const cot=b*g;
      const inertie=onde(-av+.04,-.086+cot*.034+delai,.16);
      const fouette=onde(0,.126+delai+.032*cot,.435,f);
      const relance=onde(.135,.30+delai,.51,f);
      const balancier=elan*(inertie-.88*fouette+.37*relance);
      const contre=basDuCorps?vitesse*cot*pendule:0;
      const oscillation=G.tient?Math.sin(7*q+cot*.54)*smooth(0,.18,q)*(1-smooth(0,.27,f)):0;
      // Pour les gestes couchés, la main accompagne sa propre épaule.
      if(velo){
        const air=onde(-.274,-.018,.199),pousse=onde(.047,.354,.82);
        const appui=cot<0?smooth(.045,.274,q)*(1-smooth(.458,.754,q)):0;
        const lance=onde(.248,.546,.883);
        const r=.29+.174*air+.226*appui+.086*lance;
        const h=.77-acc+.148*air-.281*appui+.097*cot*lance;
        const z=.018-.17*air-.035*appui+.24*lance+.117*cot*balancier;
        vers(ma,b,k,{r,h,f:z});
        continue;
      }
      if(scorpion){
        const plonge=onde(-.37,-.10,.236),freine=onde(.02,.224,.515);
        vers(ma,b,k,{r:.31+.088*plonge-.082*freine,
          h:.71-acc-.24*plonge-.205*freine+.06*cot*balancier,
          f:.14+.403*plonge+.48*freine-.082*cot*balancier});
        continue;
      }
      if(ciseau||n==='pivot'){
        const incl=Math.sin(ga),droit=Math.cos(ga),ep=.37*droit-b*.17*incl;
        const h=.60-acc+ep*Math.cos(be),z=.02+(ep-.12)*Math.sin(be);
        vers(ma,b,k,{r:.17*droit+b*.37*incl+.19+.05*balancier,h:h-.16-.04*cot+.085*balancier,f:z+.12-.1*cot*bal+.124*cot*balancier});
        continue;
      }
      if((n==='foulard'||n==='clipper')&&cot<0){
        // Sur le pied croisé, projeter le bras d'équilibre vers
        // l'avant pour dégager le flanc et ouvrir le passage au ballon.
        const ouvre=onde(-.53,-.115,.368),ramene=onde(-.101,.103,.38);
        vers(ma,b,k,{r:.288+.044*ouvre-.098*ramene,h:.784+.226*ouvre+.132*ramene,
          f:.105+.336*ouvre-.375*ramene});
        continue;
      }
      // Dégager l'avant-bras du chemin de la balle. Le coude
      // s'ouvre avant le contrôle puis la main redescend en retard.
      const passage=j.pieds&&e.recoit&&(basDuCorps||n==='cuisse'||n==='poitrine')?
        onde(-.38,-.073,.245)*smooth(-.06,.22,B[0]*b):0;
      vers(ma,b,k,{r:largeur+.078*passage-cot*.038*poids+.045*balancier-.078*contre,h:brasH-.124*passage-.133*contre-cot*.083*poids+.077*cot*balancier-.06*relance+.042*cot*oscillation,
        f:.055-.162*passage+.185*contre-(.31+.14*effort)*cot*bal+.16*Math.sin(be)-.073*b*torsion*balance+.09*cot*balancier-.048*cot*oscillation});
    }
   }
   if(e.n==='main'){ /* il se baisse, prend le ballon, se relève, le lâche */
    const p=(t-e.t0)/e.d,k=smooth(.02,.34,p)*(1-smooth(.44,.76,p)),m=f<0?smooth(.04,.32,p):Math.exp(-11*f);
    aller('be',1.25,k);aller('acc',.28,k);aller('te',1.15,k);aller('tp',.35,k);
    for(const g of[-1,1]){const l=f<0?0:Math.min(1,f*9)*.12;vers(ma,g,m,{r:B[0]*g+.135+l,h:f<0?B[1]:.93,f:f<0?B[2]-.03:.27})}}
   else if(e.n==='leve'){ /* la semelle sur le ballon, il le ramène, glisse le pied dessous et le remonte */
    const p=(t-e.t0)/e.d,k=f<0?smooth(0,.20,p):Math.exp(-10*f),so=smooth(.62,.80,p),re=smooth(.86,1,p);
    vers(ja,e.g,k,{r:.10,h:lerp(lerp(.335,.045,so),.20,re),f:lerp(lerp(B[2]-.05,.02,so),.16,re),gr:.14,gh:.25,gf:1,pr:.01,ph:lerp(-.02,.0,so),pf:.12});aller('te',.18,k);aller('tp',.18,k)}}
  // Sur une remise derrière soi, laisser monter la balle devant
  // le visage, puis passer sous elle quand elle dépasse le front.
  for(const e of L)if(e.lob){
    const q=t-e.tc,esquive=smooth(-.23,.054,q)*(1-smooth(.20,.49,q));
    o.be-=.41*esquive;o.te-=.49*esquive;o.tp-=.24*esquive;
    o.recul=(o.recul||0)-.07*esquive;
    o.acc+=.059*esquive;
  }
  if(o.veille)for(const cle in o.veille)o.veille[cle]*=1-actif;

  if(actif){o.run*=1-actif;o.piv*=1-actif;o.leve*=1-actif;if(o.aw)o.aw=o.aw.map(x=>x*(1-actif))}
  if(ja[0].w||ja[1].w)o.jb=ja;if(ma[0].w||ma[1].w)o.ma=ma;
}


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

})();
