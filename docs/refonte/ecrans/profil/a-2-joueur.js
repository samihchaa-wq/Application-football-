/* Fait par faire.py à partir de l'accueil validé : ne pas modifier ici. */
(function(){
PF.lerp=(a,b,t)=>a+(b-a)*t;PF.clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x));PF.smooth=(a,b,x)=>{const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)};
const T=window.TROIS,{lerp,clamp,smooth}=PF,PI=Math.PI,TAU=PI*2,hyp=Math.hypot;
const COUCHE=60*PI/180,SI=Math.sin(COUCHE),CO=Math.cos(COUCHE),LEV=1.4; /* LEV : les joueurs passent toujours devant ce qui est peint au sol */
const col=h=>new T.Color(h),rnd=(a,b)=>a+Math.random()*(b-a);
let R=null; /* un seul rendu pour toute la page */
/* ---------- pièces arrondies --------------------------------------------------------------------------
   Une silhouette est faite de cônes à bouts ronds (ou plats) entre deux points. Tous les joueurs tiennent dans deux
   objets : le corps, et la tête, plus finement arrondie. Une deuxième passe dessine le contour sombre. */
const TRAIT={value:.05},LUM={value:new T.Vector3(0,.66,-.75).normalize()};
const FORME=`attribute float aH;attribute vec4 iA;attribute vec4 iB;
vec3 forme(out vec3 n){float r=mix(iA.y,iA.z,aH),c=max(iB.x,.04);
 n=normalize(vec3(normal.x,normal.y/c+(iA.y-iA.z)/max(iA.x,.05)*(1.-abs(normal.y))*step(.001,iA.x),normal.z/iA.w));
 return vec3(position.x*r,position.y*r*c+aH*iA.x,position.z*r*iA.w);}`;
/* deux tons francs et un reflet. La lumière tombe droit d'en haut, blanche et sans ombre portée : ce peut être midi, ou les projecteurs.
   Le reflet garde la couleur de la matière : un cheveu noir ne devient pas gris */
const TONS=`uniform vec3 uLum;vec3 tons(vec3 c,vec3 n){float l=dot(n,uLum);
 vec3 o=c*mix(vec3(.70,.68,.78),vec3(1.),smoothstep(-.07,.09,l-.10));
 return o+(o*.55+vec3(.020))*smoothstep(.80,.93,l);}`;
function pieces(max,S,N){
  const r=[];for(let j=0;j<=N;j++)r.push([-PI/2+j*PI/2/N,0]);for(let j=0;j<=N;j++)r.push([j*PI/2/N,1]);
  const p=[],n=[],h=[],ix=[];r.forEach(([a,k],j)=>{const q=j%r.length&&j<r.length-1?Math.cos(a):0;for(let i=0;i<S;i++){const b=i/S*TAU,x=q*Math.cos(b),y=Math.sin(a),z=q*Math.sin(b);p.push(x,y,z);n.push(x,y,z);h.push(k)}});
  /* chaque anneau se referme sur son premier point : aucune fente entre deux facettes */
  for(let j=0;j<r.length-1;j++)for(let i=0;i<S;i++){const a=j*S+i,b=a+S,c=j*S+(i+1)%S,d=c+S;if(j)ix.push(a,b,c);if(j<r.length-2)ix.push(b,d,c)}
  const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.setAttribute('normal',new T.Float32BufferAttribute(n,3));g.setAttribute('aH',new T.Float32BufferAttribute(h,1));g.setIndex(ix);
  const iA=new T.InstancedBufferAttribute(new Float32Array(max*4),4),iB=new T.InstancedBufferAttribute(new Float32Array(max*4),4);for(const a of[iA,iB])a.setUsage(T.DynamicDrawUsage);g.setAttribute('iA',iA);g.setAttribute('iB',iB);
  const plein=new T.ShaderMaterial({uniforms:{uLum:LUM},vertexShader:FORME+`varying vec3 vN,vC,vD;varying vec4 vM;
    vec3 lin(vec3 s){return mix(s/12.92,pow((s+.055)/1.055,vec3(2.4)),step(.04045,s));}
    void main(){vec3 n;vec3 q=forme(n);vN=mat3(instanceMatrix)*n;vC=instanceColor;vM=vec4(position.x,q.y/max(iA.x,.001),position.z,iB.z);
     vD=iB.z>.5?lin(vec3(floor(iB.w/65536.),mod(floor(iB.w/256.),256.),mod(iB.w,256.))/255.):vec3(0.);gl_Position=projectionMatrix*modelViewMatrix*instanceMatrix*vec4(q,1.);}`,
    /* ce qui est peint sur le tissu, dans une deuxième couleur. t va de 0 à 1 le long de la pièce.
       Les motifs de l'appli : 1 rayures verticales, 2 bandes horizontales, 3 bande diagonale. Puis 4 les côtés d'un maillot uni,
       5 le bas d'une chasuble, 6 le revers d'une manche, 7 les bandes d'une chaussette, 8 et 9 le côté d'un short, 10 semelle et lacets,
       11 les épaules d'une veste */
    fragmentShader:TONS+`varying vec3 vN,vC,vD;varying vec4 vM;
    float ou(float m,vec3 p){float t=p.y;if(m>10.5)return t-.80;
     if(m<1.5)return -cos(atan(p.x,p.z)*6.);if(m<2.5)return -cos(t*12.566);if(m<3.5)return .36-abs(p.x-t*2.+1.05);
     if(m<4.5)return .24-abs(p.z);if(m<5.5)return .05-abs(t+.14);if(m<6.5)return t-.93;if(m<7.5)return .050-abs(abs(t-.215)-.115);
     if(m<9.5)return min(.26-abs(p.z),(m<8.5?p.x:-p.x));return max(-.42-p.z,min(min(.42-abs(p.x),p.z-.1),.24-abs(t-.52)));}
    vec3 motif(vec3 c){if(vM.w<.5)return c;float k=ou(vM.w,vM.xyz),w=fwidth(k)*.8;return mix(c,vD,smoothstep(-w,w,k));}
    void main(){gl_FragColor=vec4(tons(motif(vC),normalize(vN)),1.);\n#include <colorspace_fragment>\n}`});
  /* le contour : la même forme, un peu gonflée et vue de l'intérieur. Repoussé en profondeur, il ne perce jamais le tissu */
  const bord=new T.ShaderMaterial({side:T.BackSide,polygonOffset:true,polygonOffsetFactor:2,polygonOffsetUnits:2000,uniforms:{uTrait:TRAIT},vertexShader:FORME+`uniform float uTrait;varying vec3 vC;void main(){vec3 n;vec3 q=forme(n);vC=instanceColor;if(iB.y<.01){gl_Position=vec4(2.,2.,2.,1.);return;}vec4 w=instanceMatrix*vec4(q+n*uTrait*iB.y,1.);w.y-=uTrait*1.1;gl_Position=projectionMatrix*modelViewMatrix*w;}`,
    fragmentShader:`varying vec3 vC;void main(){gl_FragColor=vec4(vC*.035+vec3(.004,.011,.007),1.);\n#include <colorspace_fragment>\n}`});
  const M=new T.InstancedMesh(g,plein,max),B=new T.InstancedMesh(g,bord,max);
  M.instanceColor=new T.InstancedBufferAttribute(new Float32Array(max*3),3);for(const a of[M.instanceMatrix,M.instanceColor])a.setUsage(T.DynamicDrawUsage);
  B.instanceMatrix=M.instanceMatrix;B.instanceColor=M.instanceColor;for(const m of[M,B]){m.frustumCulled=false;m.count=0}
  const mt=M.instanceMatrix.array,cl=M.instanceColor.array,ia=iA.array,ib=iB.array;let k=0;
  return{M,B,vide(){k=0},get n(){return k},fin(){M.count=B.count=k;for(const a of[M.instanceMatrix,M.instanceColor,iA,iB]){a.clearUpdateRanges();a.addUpdateRange(0,k*a.itemSize);a.needsUpdate=true}},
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
function corps(o){
  const G=R.G,s=o.s,Fx=Math.cos(o.d),Fz=Math.sin(o.d),Rx=-Fz,Rz=Fx,t=o.t,run=o.run||0,ph=o.ph||0,A=o.A||0,k=o.k||0,kg=o.kg||1,fin=o.fin;
  /* repère du joueur : r à sa droite, h vers le haut, f devant lui ; puis on le couche vers le haut de l'écran */
  const W=(r,h,f)=>{const dz=(Rz*r+Fz*f)*s,hh=(h+(o.y||0))*s;return[o.x+(Rx*r+Fx*f)*s,hh*CO+dz*SI+LEV,o.z+dz*CO-hh*SI]};
  const pose=(X,a,b,ra,rb,c,plat,bout,trait,mo,c2)=>{const p=W(a[0],a[1],a[2]),q=W(b[0],b[1],b[2]);X.seg(p[0],p[1],p[2],q[0],q[1],q[2],ra*s,rb*s,c,Rx,Rz*SI,Rz*CO,plat,bout,trait,mo,c2)};
  const seg=(a,b,ra,rb,c,plat=1,bout=1,trait=1,mo=0,c2=0)=>pose(G,a,b,ra,rb,c,plat,bout,trait,mo,c2);
  const rep=o.aw?1-run:0,w=o.aw||[1,0,0,0,0],rb=rep*w[2]*Math.max(0,Math.sin(t*7+o.id))*.05,ap=rep*(Math.sin(t*.55+o.id*3)>0?1:-1)*smooth(0,.5,Math.abs(Math.sin(t*.55+o.id*3)))*.035;
  const res=Math.sin(t*2+o.id)*.5+.5,bob=rb+run*Math.abs(Math.sin(ph))*.045,cr=(o.cr||0)*.12+rep*(w[0]+w[2])*.025,hip=HA-run*.03+bob-cr-k*.015,lean=.02+run*.13+(o.lean||0)-k*.07;
  const sw=Math.sin(ph)*run,bas=[ap*(1-k)+k*-kg*(.045+.04*(o.lat||0))+Math.sin(t*1.1+o.id)*.010*(1-run),hip,0],cou=[bas[0]*.4,hip+.43+res*.006,lean],tw=sw*.09;
  const ep=g=>[cou[0]+g*.170,cou[1]-.060,cou[2]-g*tw];
  const T1=o.ten,cha=o.cha>.5,m=C(T1.m),mf=C(T1.f),sh=C(T1.s),pe=C(o.peau),to=cha?C(T1.z):m,cl=CODE(C(T1.l||T1.m)),cb=CODE(C(T1.b)),cs=CODE(o.sh===BLANC?C('#b9c4cf'):TEINTE(o.sh,1.72));
  /* jambes : cuisse, short à ourlet droit, tibia, chaussette, chaussure */
  for(const g of[-1,1]){
    const q=ph+(g>0?PI:0);let fx=g*(.105+.02*(1-run)),ff=Math.cos(q)*A*.82*run,fh=.052+Math.max(0,-Math.sin(q))*run*(.09+A*.42);ff-=run*.04;
    fh+=rb*.9;ff+=g*.035*(1-run)*(1-k)*(1+.6*w[1]);fx+=g*.03*rep*(.6+w[0]+w[3]*.5+w[4]*.7)*(1-k);
    const la=g===kg?k*(o.lat||0):0;if(k>.01&&g===kg){ff=lerp(ff,lerp(.33+k*.06,.06,o.lat||0),k);fh=lerp(fh,.09+(o.haut||.34)*k,k);fx=lerp(fx,g*lerp(.09,.38,o.lat||0),k)}
    if(o.y>.02){ff-=.08*g;fh+=Math.min(.16,o.y*.5)}
    if(o.assis){fx=g*.185;fh=.30;ff=.38}
    const h0=[bas[0]+g*.080,hip-.01,0],an=genou(h0[0],h0[1],h0[2],fx,fh+.02,ff,CU,TI,lerp(g*.14,g*.9,la),o.assis?1.4:0,lerp(1,.45,la)),ge=P0.slice(),ha=[h0[0],h0[1]+.02,h0[2]],mi=mel(h0,ge,.76);
    if(o.coach){seg(ha,ge,.100,.086,sh,1,1,1,g>0?8:9,cl);seg(ge,mel(ge,an,.95),.086,.082,sh,1,.35,1,g>0?8:9,cl)} /* un pantalon */
    else{seg(mel(h0,ge,.5),ge,.080,.067,pe);seg(ge,an,.066,.052,pe);
     seg(ha,mi,.086,.121,sh,1,.35,1,g>0?8:9,cl);
     seg(mel(ge,an,.24),an,.076,.061,C(T1.c),1,.4,1,7,cb)}
    const pt=clamp(Math.max(0,-Math.sin(q))*run,0,1)*.09,ta=[an[0],an[1]-.018,an[2]-.028],po=[an[0]+g*.014,an[1]-.028-pt,an[2]+.120];
    seg(ta,po,.064,.055,C(o.sh),1,1,1,10,cs)}
  /* maillot : porté par-dessus le short. Le torse porte le motif ; le col et le bas des manches, la deuxième couleur */
  seg([bas[0]-.040,hip+.020,0],[bas[0]+.040,hip+.020,0],.120,.120,sh,.92);
  const v0=[bas[0],hip+.050,.0],v1=[cou[0],cou[1]-.110,cou[2]];
  seg(v0,v1,o.coach?.180:.170,o.coach?.182:.174,to,.80,.60,1,cha?5:T1.p||4,cha?0xffffff:T1.p?CODE(mf):CODE(TEINTE(T1.m,.86)));
  /* bras : manche à revers, avant-bras, main ; le capitaine porte le brassard */
  for(const g of[-1,1]){const e=ep(g),q=ph+(g>0?0:PI),cf=Math.cos(q)*A*.75*run;
    let mx=g*(.262-run*.02+k*.10+res*.008),mh=lerp(cou[1]-.365,cou[1]-.215+Math.max(0,cf)*.26,run),mf2=lerp(.055,.09+cf*.72,run);mh+=k*.15;
    if(rep&&k<.4){let r=1,X=0,Y=0,Z=0;const vers=(p,x,y,z)=>{p*=rep;r-=p;X+=p*x;Y+=p*y;Z+=p*z}; /* où va la main, selon l'attitude */
     vers(.6*(w[0]+w[2]),g*.305,cou[1]-.285+Math.sin(t*2.6+o.id+g)*.02,.13);vers(.92*w[1],g*.190,hip+.075,.060);vers(w[3],-g*.075,cou[1]-.19-(g>0?.03:0),.21+(g>0?.03:0));vers(w[4],g*.165,hip+.050,.110);
     mx=mx*r+X;mh=mh*r+Y;mf2=mf2*r+Z}
    if(o.eq){mx=lerp(mx,g*(.37+Math.sin(t*2.1+o.id+g)*.02),o.eq*(1-run));mh=lerp(mh,cou[1]-.17+Math.sin(t*3+o.id*2+g)*.03,o.eq*(1-run))}
    if(o.pousse){mx=g*.15;mh=.70;mf2=.33}
    if(o.assis){mx=g*.12;mh=.80;mf2=.30}
    const ma=genou(e[0],e[1],e[2],mx,mh,mf2,BR,BR,g*.5,-.5,-.8),co=P0.slice();
    if(o.coach){seg(e,co,.088,.070,m,1,1,1,g>0?8:9,CODE(mf));seg(co,ma,.068,.058,m,1,.5)} /* une veste */
    else{seg(mel(e,co,.55),co,.055,.052,o.gant?m:pe);seg(co,ma,.053,.042,o.gant?m:pe);
     seg(e,mel(e,co,.84),.090,.088,m,1,.9,1,6,CODE(mf))}
    if(o.cap&&g<0&&fin)seg(mel(e,co,.30),mel(e,co,.54),.098,.098,C(T1.a),1,.1,0);
    if(o.gant)seg(ma,[ma[0],ma[1]-.02,ma[2]+.03],.066,.062,C('#f4f6f5'));else if(!o.coach||w[4]*rep<.6)seg(ma,[ma[0]+g*.004,ma[1]-.014,ma[2]+.022],.053,.047,pe)}
  /* tête : elle suit le ballon des yeux */
  const hd=o.hd===undefined?0:clamp(o.hd,-1.1,1.1),ca=Math.cos(hd),sa=Math.sin(hd),in_=(o.hoche||0)-(o.leve||0),hc=[cou[0],cou[1]+.215,cou[2]+.012+(o.hoche||0)*.07],
   H=(r,h,f)=>{const c=1-Math.abs(in_)*.12,h2=h*c-in_*f*.6,f2=f*c+in_*h*.6;return[hc[0]+r*ca+f2*sa,hc[1]+h2,hc[2]-r*sa+f2*ca]};
  const tet=(a,b,ra,rb,c,plat=1,bout=1,trait=1)=>pose(R.H,a,b,ra,rb,c,plat,bout,trait);
  seg([cou[0],cou[1]-.05,cou[2]],[hc[0],hc[1]-.10,hc[2]],.070,.066,TEINTE(o.peau,.84));
  if(!cha)seg([cou[0],cou[1]-.046,cou[2]+.002],[cou[0],cou[1]+(o.coach?.034:-.010),cou[2]+.004],.101,o.coach?.100:.086,mf,1,.25,.6);
  tet(H(0,-.050,.014),H(0,.030,-.004),.186,.214,pe);
  for(const g of[-1,1]){seg(H(g*.204,-.012,-.008),H(g*.208,.018,-.012),.036,.043,pe);if(fin)seg(H(g*.226,-.002,.006),H(g*.228,.010,.004),.018,.021,TEINTE(o.peau,.80),1,1,0)}
  coiffure(tet,H,o);
  if(fin)visage(seg,tet,H,o,cou,C(T1.n),cha);
  /* le numéro : au milieu du dos, incliné comme lui. o.dos : le point ; o.axe : vers la droite, vers le haut, vers l'arrière */
  const dh=v1[1]-v0[1],df=v1[2]-v0[2],dl=hyp(dh,df),ah=dh/dl,af=df/dl,vers=(r,h,f)=>{const dz=Rz*r+Fz*f;return[Rx*r+Fx*f,h*CO+dz*SI,dz*CO-h*SI]};
  o.dos=W(lerp(v0[0],v1[0],.66),v0[1]+dh*.66+af*.143,v0[2]+df*.66-ah*.143);o.axe=[vers(1,0,0),vers(0,ah,af),vers(0,af,-ah)];
}

/* ---------- le visage : pensé pour être lu de loin, vu un peu d'en haut -------------------------------- */
/* la surface de la peau, à r de l'axe et à la hauteur h : tout y est posé, rien ne flotte ni ne s'enfonce */
const PEAU=(r,h)=>{const a=.0346-r*r-(h+.050)*(h+.050),b=.0458-r*r-(h-.030)*(h-.030);return Math.max(a>0?.014+Math.sqrt(a):0,b>0?-.004+Math.sqrt(b):0)+.001};
function visage(seg,tet,H,o,cou,bl,cha){
  const t=o.t,V=(r,h,e=0)=>H(r,h,PEAU(r,h)+e),noir=C('#17100c'),cil=(t*.31+o.id*.37)%1<.035,so=C(o.ch==='#c9963f'?'#8a6535':o.ch==='#8d8d8d'?'#666a6c':'#17100c'),lev=C('#5c211b');
  for(const g of[-1,1]){
    if(cil)seg(V(g*.054,.022,.002),V(g*.102,.022,.002),.0085,.0085,noir,1,1,0);
    else{tet(V(g*.079,.006,-.008),V(g*.079,.044,-.010),.0275,.0275,noir,1,1,0);seg(V(g*.079-.009,.046,.018),V(g*.079-.009,.047,.018),.0095,.0095,C(BLANC),1,1,0)}
    seg(V(g*.046,.097),V(g*.112,.093),.0125,.0100,so,1,1,0);
    seg(V(g*.122,-.036,-.012),V(g*.126,-.034,-.012),.026,.026,MELE(o.peau,'#e0483c',.22),1,1,0)}
  seg(V(0,-.010,-.006),V(0,-.022,-.004),.016,.021,TEINTE(o.peau,.90),1,1,0);
  const y=-.066,q=o.cf===2||o.cf===11?.020:.001;
  seg(V(-.040,y+.010,q),V(-.014,y-.002,q),.0085,.0085,lev,1,1,0);seg(V(-.014,y-.002,q),V(.014,y-.002,q),.0085,.0085,lev,1,1,0);seg(V(.014,y-.002,q),V(.040,y+.010,q),.0085,.0085,lev,1,1,0);
  /* l'écusson du club, sur le cœur */
  if(!cha)seg([cou[0]-.072,cou[1]-.142,cou[2]+.130],[cou[0]-.072,cou[1]-.168,cou[2]+.132],.023,.012,bl,.5,1,0);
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
float herbe(vec2 P){return 1.;}vec2 haute(vec2 P,vec2 pas,float g,float aa,float ve){return vec2(0.);}vec2 fleurs(vec2 P,float aa,float ve){return vec2(0.);}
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
  if(so>0.){float b=step(mod(floor((P.y+38.)/5.4286),2.),.5);c=mix(c,mix(mix(uVertA,uVertB,b),mix(uVertA,uVertB,.34)*vec3(1.,.97,.86),smoothstep(0.,.62,herbe(P))*.9),so);}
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
function ballon(){ /* vingt faces blanches, douze noires, coutures */
  const g=1.618034,F=[];for(let k=0;k<3;k++)for(const s of[1,-1])for(const t of[1,-1]){const a=[0,s,t*g];F.push([a[k%3],a[(k+1)%3],a[(k+2)%3],1/2.327,1])}
  for(const a of[1,-1])for(const b of[1,-1])for(const c of[1,-1])F.push([a,b,c,1/2.267,0]);for(let k=0;k<3;k++)for(const s of[1,-1])for(const t of[1,-1]){const a=[0,s*g,t/g];F.push([a[k%3],a[(k+1)%3],a[(k+2)%3],1/2.267,0])}
  F.forEach(c=>{const l=hyp(c[0],c[1],c[2]);c[0]/=l;c[1]/=l;c[2]/=l});
  const W=512,Hh=256,cv=document.createElement('canvas');cv.width=W;cv.height=Hh;const x=cv.getContext('2d'),I=x.createImageData(W,Hh),d=I.data;
  for(let j=0;j<Hh;j++)for(let i=0;i<W;i++){const v=j/Hh*PI,uu=i/W*TAU,X=-Math.cos(uu)*Math.sin(v),Yy=Math.cos(v),Zz=Math.sin(uu)*Math.sin(v);let b=-9,b2=-9,p=0;for(const c of F){const q=(X*c[0]+Yy*c[1]+Zz*c[2])*c[3];if(q>b){b2=b;b=q;p=c[4]}else if(q>b2)b2=q}
    const co=clamp((.016-(b-b2))/.008),a=lerp(p?24:252,40,co*.9),o=(j*W+i)*4;d[o]=a;d[o+1]=a+(p?4:0);d[o+2]=a+(p?8:0);d[o+3]=255}
  x.putImageData(I,0,0);const t=new T.CanvasTexture(cv);t.colorSpace=T.SRGBColorSpace;t.anisotropy=4;const s=new T.SphereGeometry(1,28,20);
  const m=new T.Mesh(s,new T.ShaderMaterial({uniforms:{uLum:LUM,uC:{value:t}},vertexShader:'varying vec2 vU;varying vec3 vN;void main(){vU=uv;vN=mat3(modelMatrix)*normal;gl_Position=projectionMatrix*viewMatrix*modelMatrix*vec4(position,1.);}',fragmentShader:TONS+'uniform sampler2D uC;varying vec2 vU;varying vec3 vN;void main(){gl_FragColor=vec4(tons(texture2D(uC,vU).rgb,normalize(vN)),1.);\n#include <colorspace_fragment>\n}'}));
  const b=new T.Mesh(s,new T.MeshBasicMaterial({color:'#17241b',side:T.BackSide}));R.ballon=m;R.ballonB=b;R.sc.add(m,b)}
/* ---------- le joueur seul : il jongle, vu de face -------------------------------------------------------
   PF.avatar.montre(endroit, a) : il jongle dans cet endroit. PF.avatar.tetes(liste) : le même, en portrait, dessiné sur des canevas.
   a = {peau, ch, cf, ba} : peau, couleur et coupe de cheveux, barbe */
const COTE=.47,GR=12.5;let A=null,lieu=null,mt=0,avantT=0,ten;
const b={},j={};
function pret(){
 if(R!==null)return R;
 try{
  const cv=document.createElement('canvas');cv.setAttribute('aria-hidden','true');
  const gl=new T.WebGLRenderer({canvas:cv,antialias:true,alpha:true}),sc=new T.Scene(),cam=new T.PerspectiveCamera(40,1,.1,200);cam.position.set(0,100,0);cam.up.set(0,0,-1);cam.lookAt(0,0,0);
  const V=x=>({value:x}),vide=new T.DataTexture(new Uint8Array([0,0,0,255]),1,1);vide.needsUpdate=true;
  R={cv,gl,sc,cam,u:{uTexte:V(vide),uTxt:V(new T.Vector4(8,1,0,0)),uTrait:V(new T.Vector4(0,0,0,0)),uOnde:V(new T.Vector2()),uFait:V(new T.Vector2()),uLw:V(.1),uTrou:V(0),uArc:V(1),uTemps:V(0),uTxtP:V(0),uPx:V(.05),uCap:V(new T.Vector2(1,0)),uTond:V(new T.Vector3()),uVertA:V(col('#226c37')),uVertB:V(col('#2c7f41'))}};
  R.sol=new T.Mesh(new T.PlaneGeometry(200,200).rotateX(-PI/2),new T.ShaderMaterial({depthWrite:false,uniforms:R.u,vertexShader:'varying vec2 vSol;void main(){vSol=position.xz;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}',fragmentShader:SOL}));R.sol.renderOrder=-1;sc.add(R.sol);
  R.G=pieces(260,20,5);R.H=pieces(120,26,9);for(const q of[R.G,R.H])sc.add(q.M,q.B);ballon();gl.setClearColor(0,0);
  cv.addEventListener('webglcontextlost',e=>e.preventDefault());
 }catch(e){R=false;console.warn('avatar',e)}
 ten=R&&PF.tenue('#d71932','#ffffff');return R}
/* le cadre : largeur et hauteur en pixels, p pixels par mètre, (x, z) au milieu */
function cadre(w,h,d,p,x,z){const{gl,cam}=R;gl.setPixelRatio(d);gl.setSize(w,h,false);cam.position.set(x,100,z);cam.projectionMatrix.makeOrthographic(-w/2/p,w/2/p,h/2/p,-h/2/p,.1,200);cam.projectionMatrixInverse.copy(cam.projectionMatrix).invert();TRAIT.value=1.15/p;R.u.uPx.value=1/p}
const joueur=(a,o)=>{R.G.vide();R.H.vide();corps(Object.assign({x:0,z:0,y:0,d:PI/2,s:1,t:0,id:1,sh:'#ffd23c',ten,fin:true,aw:[1,0,0,0,0]},a,o));R.G.fin();R.H.fin()};

/* --- jongler : pied droit, pied gauche, et la tête de temps en temps --- */
const S=4; /* sa taille à l'écran est réglée par le cadre ; S donne la même finesse d'herbe qu'à l'accueil */
const but=t=>t?[0,.19*.5*S,1.56*S]:[-j.cote*.09*S,.46*.5*S,COTE*S];
function lance(){const tete=j.reste--<=0;if(tete)j.reste=4+Math.random()*4|0;const v=but(tete),T=tete?.80:.50+Math.random()*.14,g=GR*S;Object.assign(b,{x0:b.x,y0:b.y,z0:b.z,v,T,t:0,g,vz:(v[2]-b.z)/T+g*T/2,tt:tete})}
function debut(){Object.assign(j,{cote:1,kp:1,pied:0,tete:0,reste:3,hd:0});const v=but(0);Object.assign(b,{x:v[0],y:v[1],z:v[2],a:.6});lance()}
function pas(dt){b.t+=dt;const f=clamp(b.t/b.T);b.x=lerp(b.x0,b.v[0],f);b.y=lerp(b.y0,b.v[1],f);b.z=Math.max(0,b.z0+b.vz*b.t-b.g*b.t*b.t/2);b.a-=5*dt;
 if(b.t>=b.T){if(b.tt)j.tete=1;else{j.pied=1;j.kp=j.cote;j.cote=-j.cote}[b.x,b.y,b.z]=b.v;lance()}
 j.pied*=Math.exp(-8*dt);j.tete*=Math.exp(-8*dt)}
function dessine(){
 const r=lieu.getBoundingClientRect(),w=Math.round(lieu.clientWidth),h=Math.round(lieu.clientHeight);if(!w||!h)return;
 const p=h/(2.42*S*SI);cadre(w,h,Math.min(3,devicePixelRatio||1),p,0,-(1.06*S+LEV*0)*SI);
 R.sol.visible=R.ballon.visible=R.ballonB.visible=true;R.u.uTemps.value=mt;
 const arr=b.T-b.t,k=Math.max(j.pied,!b.tt?1-smooth(.02,.26,arr):0);
 joueur(A,{s:S,t:mt,id:0,k,kg:j.pied>.05&&!(arr<.26)?j.kp:j.cote,lat:0,eq:1,hoche:j.tete,leve:b.z>1.7*S?.6:0,hd:Math.sin(mt*.7)*.16});
 const rb=.125*S,H=rb+b.z;R.ballon.position.set(b.x,H*CO+LEV+.02,b.y-H*SI);R.ballon.position.y+=4;/* toujours devant lui */R.ballon.scale.setScalar(rb);R.ballon.rotation.set(b.a,0,0);R.ballonB.position.copy(R.ballon.position);R.ballonB.scale.setScalar(rb+TRAIT.value);
 R.gl.render(R.sc,R.cam)}
function tour(n){if(!lieu)return;if(!lieu.isConnected){lieu=null;return}const dt=Math.min(.05,(n-avantT)/1000||.016);avantT=n;if(!document.hidden){mt+=dt;pas(dt);dessine()}requestAnimationFrame(tour)}
PF.avatar={
 montre(e,a){A=a;const marche=!!lieu;lieu=e;if(!pret()){e.innerHTML='<p>Ton avatar ne peut pas s’afficher sur ce téléphone.</p>';e.classList.add('sans');lieu=null;return}
  if(!b.v)debut();e.prepend(R.cv);if(PF.still){b.t=b.T*.5;pas(0);dessine();return}dessine();if(!marche){avantT=performance.now();requestAnimationFrame(tour)}},
 change(a){A=a;if(lieu&&PF.still)dessine()},
 /* des portraits : [[canevas, a], …]. Sans fond : juste la tête et le haut du maillot */
 tetes(L){if(!pret())return;const d=Math.min(3,devicePixelRatio||1);R.sol.visible=R.ballon.visible=R.ballonB.visible=false;
  for(const[c,a]of L){const w=c.clientWidth||76,h=c.clientHeight||76;cadre(w,h,d,h/.74,0,-1.30*SI);joueur(a,{s:1,hd:-.22,leve:.45});R.gl.render(R.sc,R.cam);c.width=w*d;c.height=h*d;c.getContext('2d').drawImage(R.cv,0,0)}
  if(lieu)dessine()}};
})();
