/* Où va chacun sur la pelouse de l'accueil. Tout est en mètres : x en travers de l'écran, y vers le bas.
   Trois scènes : « vide » (personne, le traceur de lignes ou la tondeuse), « cercle » (la brésilienne), « horloge » (le match, voir horloge.js).
   Les corps, leurs pas, leurs gestes et le ballon du cercle viennent de l'équipe (avatars/equipe.js). Le dessin est fait par scene3d.js. */
(function(){
const {lerp,clamp,Spring}=PF,TAU=Math.PI*2,PI=Math.PI,hyp=Math.hypot,RAYON=9.15;
const rnd=(a,b)=>a+Math.random()*(b-a);
/* un angle ramené entre un demi-tour à gauche et un demi-tour à droite */
const ang=a=>((a+PI)%TAU+TAU)%TAU-PI;
/* on voit la pelouse de haut et les joueurs couchés : un mètre vers le fond n'en fait qu'un demi à l'écran */
const PLAT=.5;

/* Aucun match en vue : le jardinier tond. Le terrain est vu en entier et couché : X vers la droite, Y vers le bas, en mètres depuis le milieu.
   Il tond quatorze bandes de 5,40 m, la largeur des bandes d'un vrai terrain, avec un demi-tour au bout de chacune, puis il remonte par le côté gauche
   et recommence : son chemin est une boucle. Le tour dure une heure, à la vraie heure : à chaque ouverture de l'appli, il a avancé.
   Tout se déduit du chemin parcouru : sa place ici, la hauteur de l'herbe dans scene3d.js. Il n'y a rien à garder en mémoire, ni rien à charger.
   u : mètres pour une unité de dessin du bonhomme (le tracteur en fait deux de long) ; vite : sa vitesse quand la maquette montre le tour en accéléré */
const TONTE=PF.tonte=(()=>{
 const X=60,Y=38,N=14,u=4,L=2*Y/N,r=L/2,P=[];
 for(let n=0;n<N;n++){const y=L*(n+.5)-Y,g=n%2?-1:1;P.push([-g*X,y,g*X,y]);if(n<N-1)P.push([g*X,y+r,r,-PI/2,g>0?PI/2:-1.5*PI])}
 P.push([-X,Y-L,r,PI/2,PI],[-X-r,Y-L,-X-r,L-Y],[-X,L-Y,r,-PI,-PI/2]);
 let l=0;const M=P.map(p=>{const m={p,s:l,l:p.length<5?hyp(p[2]-p[0],p[3]-p[1]):Math.abs(p[4]-p[3])*p[2]};l+=m.l;return m});
 /* K : une bande et son demi-tour, en T secondes. Entre a et b, le tracteur est entier à l'écran : il y passe presque tout son temps */
 const K=2*X+PI*r,fin=N*K-PI*r,T=3600/N,a=5+1.1*u,b=2*X-5-.84*u;
 return{X,Y,N,L,l,fin,u,vite:50,
  /* où il en est, à cette seconde de l'heure. Quand on ouvre l'appli, on le voit toujours en entier */
  heure(s){s%=3600;const n=Math.floor(s/T);return n*K+a+(b-a)*clamp((s-n*T-4)/(T-14))},
  vitesse(d){d%=l;const n=Math.min(N-1,Math.floor(d/K)),e=d-n*K;return e<a?a/4:e<b?(b-a)/(T-14):(n<N-1?K-b:l-n*K-b)/10},
  en(d){d=((d%l)+l)%l;const m=M.find(m=>d<m.s+m.l)||M[0],f=(d-m.s)/m.l,p=m.p;if(p.length<5)return[lerp(p[0],p[2],f),lerp(p[1],p[3],f)];const a=lerp(p[3],p[4],f);return[p[0]+Math.cos(a)*p[2],p[1]+Math.sin(a)*p[2]]}}})();

PF.terrain={
 mount(){
  const c=this,s=(v,k,a)=>new Spring(v,k,a);c.t=0;
  c.traitS=s(0,9,6);c.arc=0;c.arcT=1;c.tjS=s(2.4,60,14);c.Tj=2.4;
  c.j=[];c.file=[];c.places=[];c.ordre=[];c.moi=null;c.evt=[];c.mes=0;c.mode='vide';
  /* le ballon : z la hauteur de son point le plus bas, p sa place devant ou derrière celui qui l'a, r son rayon, vu : il paraît et s'efface */
  c.b={x:0,y:5.9,z:0,p:0,vx:0,vy:0,r:0,m:'',vu:0};
  c.txt={a:'',ha:'',hb:'',n:['','',''],p:0,lim:''};
  c.mesure();c.monteCam();c.camera(1/60)},
 dans(s,f){this.evt.push({t:this.t+s,f})},
 /* la place laissée libre entre les noms d'équipe et l'adresse */
 mesure(){this.zone=PF.rect('.rond')},
 /* demi-largeur visible, en mètres */
 demi(){return this.W/2/this.vue().pxm},
 /* plus il y a de places, plus les joueurs sont petits */
 grandeur(max){return clamp(TAU*RAYON/Math.max(6,this.places.length||16)/1.06,1.5,max)},
 taille(){const c=this;return c.mode==='vide'?2.45:c.grandeur(c.file.length?2.9:3.2)},

 /* --- les joueurs ----------------------------------------------------------
    pret : son corps est chargé ; arr : il a pris sa place ; plante : il joue, ses pieds décident où il est (troupe.js) ; w : l'heure où il entre */
 creer(x,y,o){const j=Object.assign({x,y,vx:0,vy:0,nom:'',al:rnd(.92,1.08),w:0,s:new Spring(1,240,14),p:null,role:''},o);this.j.push(j);return j},
 nous(){return this.j.filter(j=>!j.sort)},
 /* le maillot choisi pour ce match. S'il change sous nos yeux, les joueurs l'enfilent l'un après l'autre, en faisant le tour du cercle */
 habille(k,vite){const c=this;if(c.kit===k)return;c.kit=k;c.j.slice().sort((a,b)=>Math.atan2(a.y,a.x)-Math.atan2(b.y,b.x)).forEach((j,i)=>{const n=j.gb?k.g:k.j;if(vite)j.ten=n;else{j.tenN=n;j.tenT=c.t+i*.05}})},
 bord(cote,y){return[cote*(this.demi()+2.5),y]},
 sortir(j,x,y){const c=this;j.sort=1;if(j.p){j.p.q=null;j.p=null}j.role='';j.cha=0;const i=c.file.indexOf(j);if(i>=0)c.file.splice(i,1);const e=c.bord(j.x>=0?1:-1,j.y+rnd(-2,2));j.ex=x===undefined?e[0]:x;j.ey=y===undefined?e[1]:y},
 /* une place par joueur attendu, réparties sur le cercle, la première tout en haut : c'est la tienne. Celles du bas, d'où on ne voit que
    le dos, se remplissent en dernier ; la tienne aussi, tant que tu n'es pas là */
 rond(N){
  const c=this,old=c.places;if(old.length===N)return;
  c.places=Array.from({length:N},(_,i)=>{const a=ang(-PI/2+TAU*i/N);return{i,a,ta:a,q:null}});
  old.filter(p=>p.q).sort((a,b)=>(b.q.toi||0)-(a.q.toi||0)||a.a-b.a).forEach(p=>{const v=c.places.filter(q=>!q.q);if(!v.length){p.q.p=null;p.q.role='';return}const m=v.reduce((m,q)=>Math.abs(ang(q.a-p.a))<Math.abs(ang(m.a-p.a))?q:m);m.q=p.q;p.q.p=m;m.a=m.ta+ang(p.a-m.ta)});
  if(!N){c.ordre=[];return}
  const res=N>4?[Math.ceil(N/2)-1,Math.ceil(N/2)]:[],reste=c.places.filter(p=>p.i&&!res.includes(p.i)),o=[c.places[0]];
  while(reste.length){let b=0,bd=-1;reste.forEach((p,k)=>{const d=Math.min(...o.map(o=>{const e=Math.abs(o.i-p.i);return Math.min(e,N-e)}))*10-Math.abs(p.ta)*.01;if(d>bd){bd=d;b=k}});o.push(reste.splice(b,1)[0])}
  c.ordre=[...o.slice(1),...res.map(i=>c.places[i]),o[0]]},
 // Une rotation des places sur cet appareil garde les voisins, les
 // réservations et les identités. Ne jamais permuter les participants.
 faceLocale(){
  const c=this,j=c.moi;
  if(c.mode!=='cercle'||!j?.toi||j.att||j.sort||j.role!=='rond'||j.p?.q!==j)return;
  const delta=ang(-PI/2-j.p.ta);
  if(Math.abs(delta)<1e-7)return;
  const direct=PF.still||!c.j.some(q=>q.arr&&q.role==='rond');
  for(const p of c.places){
   p.ta=ang(p.ta+delta);
   // À un demi-tour près, les arrondis ne doivent pas envoyer
   // deux voisins dans des sens opposés.
   const reste=ang(p.a-p.ta);
   p.a=direct?p.ta:p.ta+(Math.abs(Math.abs(reste)-PI)<1e-7?-Math.sign(delta)*PI:reste);
  }
  c.mes=Math.max(.5,c.mes||0);
 },
 xy(p){return[Math.cos(p.a)*RAYON,Math.sin(p.a)*RAYON]},
 prend(j,p){j.p=p;p.q=j;j.role='rond';j.cha=0},
 /* il va vers (x, y) sur ses jambes : il se tourne (vers), part, tient son allure, freine à temps. v : son allure, en mètres à lui par seconde.
    Celui qui entre court déjà. Rend ce qu'il lui reste à faire */
 va(j,x,y,v,dt){
  const e=j.ech||this.Tj,X=(x-j.x)/e,Z=(y-j.y)/PLAT/e,l=hyp(X,Z);if(j.plante){j.vers=null;return l}
  const a=hyp(j.vx,j.vy/PLAT)/e,loin=l>.3||a>.9;j.vers=loin?Math.atan2(X,Z):null;
  const face=loin&&j.cap!==undefined?clamp((Math.cos(j.vers-j.cap)-.3)/.5):1,s=Math.min(loin?v*j.al*face:.6,Math.sqrt(6.4*Math.max(0,l-.02))),f=s/(l||1);
  const dx=X*f*e-j.vx,dy=Z*f*e*PLAT-j.vy,k=j.lance?1:Math.min(1,dt*(s>a?3.4:9.5)*e/(hyp(dx,dy/PLAT)||1));j.lance=0;
  j.vx+=dx*k;j.vy+=dy*k;j.x+=j.vx*dt;j.y+=j.vy*dt;return l},
 /* la place libre où va un joueur. Celle du haut est la tienne : un autre ne la prend que s'il n'en reste pas d'autre */
 sommet(){return this.places.find(p=>!p.q&&Math.abs(ang(p.ta+PI/2))<1e-6)},
 libre(j){const a=this.sommet();return j.att?null:j.toi&&a||this.ordre.find(p=>!p.q&&p!==a)||a},
 /* l'appli apprend parfois juste après son entrée que ce joueur, c'est toi : il va à ta place, et personne d'autre ne bouge */
 cestToi(j){const c=this,a=c.moi!==j&&j.role==='rond'&&j.p&&c.sommet();c.moi=j;if(a){j.p.q=null;c.prend(j,a)}},
 /* un joueur entre : à une place libre, sinon sur la liste d'attente */
 arrive(w=0,j,o){
  const c=this,p=c.libre(j||o);
  if(!j){let e;if(p){const[x,y]=c.xy(p);e=c.bord(Math.abs(x)>.5?Math.sign(x):c.j.length%2?1:-1,y*.8)}else e=c.bord(c.bordLibre(),3);j=c.creer(e[0]+Math.sign(e[0])*(c.j.length%4)*1.6,e[1],Object.assign({w:c.t+w,lance:1},o))}
  if(p)c.prend(j,p);else c.auBord(j);return j},
 /* la liste d'attente : chacun va du côté où il y a le moins de monde, et n'en change plus */
 bordLibre(){const n=g=>this.file.filter(j=>j.bd===g).length+(g<0&&this.cp?1:0);return n(1)>n(-1)?-1:1},
 auBord(j){if(!this.file.includes(j)){j.bd=this.bordLibre();this.file.push(j)}j.role='file';j.cha=1},
 /* une place se libère : le premier qui attend la prend, sauf s'il est inscrit sur la liste d'attente du match */
 entre(){const c=this;for(;;){const i=c.file.findIndex(j=>!j.att);if(i<0)return;const j=c.file[i],p=c.libre(j);if(!p)return;c.file.splice(i,1);c.prend(j,p)}},
 /* quand la hauteur manque entre les deux boutons d'un côté, on se tient en colonne dans la bande libre entre ces boutons et le cercle */
 bande(){
  const c=this,s=c.Tj,v=c.vue(),z=c.zone,k=v.pxm,a=RAYON+.95*s,b=(c.W/2-2*PF.rac.x-2)/k-.36*s;
  return(z.h-4*PF.rac.y-8)/k<2.1*s&&b>a?{x:clamp(12.5,a,b),h:(z.y-v.cy)/k+1.3*s,b:(z.y+z.h-v.cy)/k-.12*s}:null},
 /* en chasuble, au bord, dans l'espace libre entre le bouton du haut et celui du bas : deux par colonne, seul au milieu.
    S'il manque de la place, ils se serrent */
 placeFile(j){
  const c=this,s=c.Tj,v=c.vue(),z=c.zone,F=c.file.filter(q=>q.bd===j.bd),i=F.indexOf(j),B=c.bande(),e=clamp(((z.h-4*PF.rac.y-8)/v.pxm-1.42*s)/2,.34*s,.80*s),mil=(z.y+z.h/2-v.cy)/v.pxm+.64*s;
  if(B){const co=j.bd<0&&c.cp?1:0,m=F.length+co,pas=Math.min(1.35*s,(B.b-B.h)/Math.max(1,m-1));return[j.bd*B.x,(co?c.placeCoach()[1]:mil+(m-1)/2*pas)-(m-1-i)*pas]}
  /* du côté du coach, on se met d'abord au-dessus de lui */
  const coach=j.bd<0&&c.cp,col=k=>coach?[0,1,0][k]===undefined?k-1:[0,1,0][k]:k>>1,n=Math.max(...F.map((_,k)=>col(k))),pas=Math.min(.92*s,(c.demi()-RAYON-1.42*s)/Math.max(1,n));
  return[j.bd*(c.demi()-.62*s-col(i)*pas),mil+(coach?i===2?e:-e:i%2?e:i+1<F.length?-e:0)]},

 /* le coach, s'il s'est mis présent. Il entre en marchant, se met un peu en retrait du cercle, hors des boutons, et suit le ballon des yeux.
    Il a la même tête dans tous les clubs : il ne ressemble à personne en particulier */
 placeCoach(){
  const c=this,v=c.vue(),z=c.zone,n=c.file.filter(j=>j.bd<0).length,x=n>2?-11.2:-12.5,s=c.Tj,B=c.bande();
  if(B)return[-B.x,Math.min(B.b,Math.max(3.8,B.h+n*Math.min(1.35*s,(B.b-B.h)/Math.max(1,n))))];
  return[x,c.W/2+x*v.pxm-.32*s*v.pxm>66?3.8:Math.min(3.8,(z.y+z.h-2*PF.rac.y-9-v.cy)/v.pxm)]},
 leCoach(dt){
  const c=this,la=c.cp&&c.mode==='cercle';let q=c.co;if(!q&&!la)return;
  if(!q)q=c.co={role:'coach',x:-c.demi()-2,y:c.placeCoach()[1],vx:0,vy:0,al:1,s:new Spring(1,240,14)};
  q.ten=c.kit.j;q.s.step(dt); /* son survêtement suit le maillot du match */
  if(!q.pret)return;
  const[x,y]=la?c.placeCoach():[-c.demi()-2.5,q.y],l=c.va(q,x,y,la?1.5:c.mode==='cercle'?1.8:5,dt);
  if(!la&&l<.5)c.co=null},
 /* --- aucun match en vue : il tond, l'herbe repousse derrière lui, il recommence -------- */
 tondre(dt){
  const c=this,q=c.tond,S=TONTE;c.tondS=clamp((c.tondS||0)+(q&&!q.part?dt*2.2:-dt*3.4));if(!q)return;if(q.part&&!c.tondS){c.tond=null;return}
  /* si l'appareil demande moins d'animations, il reste où il est */
  const pas=PF.still?0:dt*(q.vite?S.vite*(1+1.3*Math.sin(PI*clamp((q.d%S.l-S.fin)/(S.l-S.fin)))):S.vitesse(q.d)),e=.38*S.u;q.d+=pas;
  /* l'avant et l'arrière suivent le même chemin : le tracteur tourne sans déraper. Il est dessiné un peu plus bas : il couvre ainsi toute sa bande */
  const[ax,ay]=S.en(q.d-e),[bx,by]=S.en(q.d+e),X=(ax+bx)/2,Y=(ay+by)/2+.24*S.u,a=Math.atan2(by-ay,bx-ax);q.x=Y;q.y=-X;q.cap=a-PI/2;
  /* il avance si lentement que c'est le reste qui le montre au travail : des brins coupés volent derrière la lame, le moteur lâche de petits nuages */
  if(!pas)return;const z=()=>Math.random()-.5,o=Math.cos(q.cap),i=Math.sin(q.cap);
  if(Math.random()<dt*22)c.poudre(1,()=>{const f=rnd(2.5,8),g=-(.98+.13*Math.random())*S.u,h=z()*.44*S.u;return{x:q.x+.14*S.u+o*g-i*h,y:.4,z:q.y+i*g+o*h,vx:z()*2-o*f,vz:z()*2-i*f,vy:rnd(4,8),s:rnd(.45,.8),d:rnd(.5,.85),a:1,v:rnd(.4,1)}});
  if((q.pot=(q.pot||0)-dt)<0){q.pot=rnd(.5,.9);c.poudre(1,()=>({x:q.x+(o*.50+i*.13)*S.u,y:.84*S.u,z:q.y+(i*.50-o*.13)*S.u,vx:-o+z()*.5,vz:-i+z()*.5,vy:rnd(2,3),s:rnd(.6,.85),d:rnd(1.3,1.9),a:.5,leger:1}))}},

 /* de retour sur l'appli : il a avancé pendant ce temps */
 recale(){const q=this.tond;if(q&&!q.part&&!q.vite)q.d=TONTE.heure(Date.now()/1000)},

 /* --- changer de scène --------------------------------------------------------- */
 scene(m,o={}){
  const c=this,was=c.mode,b=c.b;c.mode=m;c.evt=[];if(m!==was)c.troupe.arrete();
  if(m==='horloge')c.entreHorloge(was,o);
  else{c.eau=0;c.coupB=null;b.dep=null;b.m='';
   if(m==='vide'){c.moi=null;c.nous().forEach(j=>c.sortir(j));c.rond(0);c.traceur=o.trace?c.traceur&&!c.traceur.part?c.traceur:{}:null}
   else{
    if(c.traceur){if(c.traceur.vite)c.traceur.part=1;else c.traceur=null}
    if(was!=='cercle'){c.nous().forEach(j=>{j.role='';j.p=null});c.places=[];c.file=[]}
    c.rond(o.places);c.nous().filter(j=>!j.p&&!c.file.includes(j)).forEach(j=>c.arrive(0,j));c.entre()}}
  if(o.tond)c.tond=c.tond&&!c.tond.part?c.tond:{d:TONTE.heure(Date.now()/1000)};else if(c.tond)c.tond.part=1;
  c.arcT=o.trace||1;if(o.trace&&c.arc>o.trace+.01)c.arc=0;
  c.cp=m==='cercle'&&!!o.coach;
  c.traitS.t=o.trait===undefined?1:o.trait;c.vueLarge=o.large||0;c.balle=o.balle===undefined?1:o.balle;c.mes=.9},

 step(dt){
  const c=this;c.t+=dt;const t=c.t;
  for(const e of c.evt.filter(e=>e.t<=t)){c.evt.splice(c.evt.indexOf(e),1);e.f()}
  c.faceLocale();
  if(c.mes>0){c.mes-=dt;c.mesure()}
  c.tjS.t=c.taille();c.Tj=c.tjS.step(dt);c.traitS.step(dt);
  c.trou=lerp(c.trou===undefined?1:c.trou,c.trouT===0?0:1,Math.min(1,dt*4));
  if(c.arc<c.arcT)c.arc=Math.min(c.arcT,c.arc+dt*(c.traceur?(c.traceur.vite?.32:Math.min(.19,.004+1.6*(c.arcT-c.arc))):.9)); /* le traceur rejoint en douceur l'endroit où en est la semaine */
  c.places.forEach(p=>{p.a+=clamp((p.ta-p.a)*5,-.5,.5)*dt});
  if(c.mode==='horloge')c.horloge(dt);
  c.secou=(c.secou||0)*Math.exp(-5.5*dt);if(c.onde){c.onde.r+=dt*24;c.onde.f*=Math.exp(-2.1*dt);if(c.onde.f<.01)c.onde=null}
  for(const j of c.j){
   if(j.tenT&&t>j.tenT){j.tenT=0;j.ten=j.tenN;j.s.x=.84}
   j.s.step(dt);if(t<j.w||!j.pret)continue;
   /* on entre en trottinant ; ensuite, pour changer de place, on marche, ou on presse le pas si c'est loin */
   let x,y;if(j.sort){x=j.ex;y=j.ey}else if(j.role==='rond'&&j.p)[x,y]=c.xy(j.p);else if(j.role==='file')[x,y]=c.placeFile(j);else continue;
   const l=c.va(j,x,y,j.sort?5:!j.arr?4.6:hyp(x-j.x,(y-j.y)/PLAT)>3.5*c.Tj?3.2:1.7,dt);
   if(j.sort)j.arr=0;else if(j.plante||l<.3)j.arr=1}
  c.j=c.j.filter(j=>!(j.sort&&hyp(j.ex-j.x,j.ey-j.y)<2));
  c.leCoach(dt);c.tondre(dt);
  /* texte à la craie : on efface, on attend que la caméra se pose, on repeint */
  const T=c.txt,lim=c.mode==='cercle'?c.places.length:c.traceur?'traceur':'',change=T.a!==T.n[0]||T.ha!==T.n[1]||T.hb!==T.n[2]||T.lim!==lim,calme=Math.abs(c.V.pxm.t-c.V.pxm.x)<c.V.pxm.t*.12;
  if(change){T.p-=dt*4;if(T.p<=0){T.p=0;[T.a,T.ha,T.hb]=T.n;T.lim=lim}}else if(!calme&&T.p<1)T.p=Math.max(0,T.p-dt*4);else if(T.p<1)T.p=Math.min(1,T.p+dt*(c.vTxt||1.5));
  c.anime3(dt);c.apres&&c.apres(dt)},
};
})();
