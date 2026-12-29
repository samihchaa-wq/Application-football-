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
