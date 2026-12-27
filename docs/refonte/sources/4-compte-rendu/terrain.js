/* Ce que font les joueurs et le ballon. Tout est en mètres : x en travers de l'écran, y vers le bas.
   Trois scènes : « vide » (personne, le traceur de lignes ou la tondeuse), « cercle » (la brésilienne), « horloge » (le match, voir horloge.js).
   Le dessin est fait par scene3d.js. */
(function(){
const {lerp,clamp,Spring}=PF,TAU=Math.PI*2,PI=Math.PI,hyp=Math.hypot,RAYON=9.15;
const rnd=(a,b)=>a+Math.random()*(b-a);
/* les joueurs : peau, cheveux, coiffure (dessinées dans joueur.src.js), chaussures, taille, numéro */
const PERSOS=[['#f1c39c','#5b3821',10,'#ffd23c',1,9],['#7b4b2e','#2a1f1a',4,'#ffffff',1.02,7],['#dba278','#33241c',11,'#ff7a2e',1.03,4],['#f6d2b3','#c9963f',3,'#5cc8ff',.96,10],['#925e3c','#2a1f1a',9,'#ffffff',1.02,11],['#f4cba8','#b04a22',1,'#1d2622',1.04,1],['#c98c61','#2a1f1a',8,'#ffd23c',.98,8],['#f0c4a0','#8d8d8d',2,'#1d2622',1,5],['#6e432b','#2a1f1a',0,'#ff7a2e',1.03,6],['#cf9468','#3a2417',7,'#ffffff',.95,14],['#f5cfae','#2e2622',6,'#5cc8ff',1,2],['#9a6644','#2a1f1a',2,'#ffffff',1.02,3],['#dca67d','#5b3821',5,'#ffd23c',.97,17],['#74472d','#2a1f1a',1,'#5cc8ff',.98,12],['#f3c8a3','#c9963f',0,'#ff7a2e',1.01,15],['#c78a60','#2e2622',10,'#ffffff',1,13],['#925e3c','#2a1f1a',3,'#1d2622',.96,18],['#f1c39c','#5b3821',11,'#ffd23c',1.03,16],['#7b4b2e','#2a1f1a',7,'#ffffff',.96,20],['#dba278','#33241c',6,'#ff7a2e',1,19]];
/* où le ballon est touché : distance devant le joueur, hauteur (pour un joueur d'un mètre cinquante) */
const PIED=[.46,.47],TETE=[.19,1.56],PESE=12.5,PLAT=.5;
/* sa place au repos, quand personne ne le touche */
const REPOS=5.9;

/* Aucun match en vue : le jardinier tond. Le terrain est vu en entier et couché : X vers la droite, Y vers le bas, en mètres depuis le milieu.
   Il tond quatorze bandes de 5,40 m, la largeur des bandes d'un vrai terrain, avec un demi-tour au bout de chacune, puis il remonte par le côté gauche
   et recommence : son chemin est une boucle. Le tour dure une heure, à la vraie heure : à chaque ouverture de l'appli, il a avancé.
   Tout se déduit du chemin parcouru : sa place ici, la hauteur de l'herbe dans scene3d.src.js. Il n'y a rien à garder en mémoire, ni rien à charger.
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
  c.j=[];c.file=[];c.places=[];c.ordre=[];c.k=0;c.moi=null;c.evt=[];c.mes=0;c.mode='vide';
  c.b={x:0,y:REPOS,z:0,m:'sol',a:0,da:0,dir:0,chez:null,vers:null,hist:[],vu:0,v:0};
  c.txt={a:'',ha:'',hb:'',n:['','',''],p:0,lim:''};
  c.mesure();c.monteCam();c.camera(1/60)},
 dans(s,f){this.evt.push({t:this.t+s,f})},
 /* la place laissée libre entre les noms d'équipe et l'adresse */
 mesure(){this.zone=PF.rect('.rond')},
 /* demi-largeur visible, en mètres */
 demi(){return this.W/2/this.vue().pxm},
 /* plus il y a de places, plus les joueurs sont petits */
 grandeur(max){return clamp(TAU*RAYON/Math.max(6,this.places.length||16)/1.06,1.5,max)},
 taille(){const c=this;return c.mode==='vide'?2.45:c.grandeur(c.file.length?2.65:2.9)},

 /* --- les joueurs ---------------------------------------------------------- */
 creer(x,y,o={}){const c=this,k=c.k++,[peau,ch,cf,sh,gr,num]=PERSOS[k%20],g=k===5;
  const j=Object.assign({x,y,vx:0,vy:0,d:rnd(0,TAU),peau,ch,cf,sh,gr,num:k<20?num:k+1,gb:g,cap:k===8,ten:g?c.kit.g:c.kit.j,w:0,ph:k*1.7,pied:0,tete:0,cote:k%2?1:-1,s:new Spring(1,240,14),p:null,role:'',vm:24},o);c.j.push(j);return j},
 nous(){return this.j.filter(j=>!j.sort)},
 /* le maillot choisi pour ce match. S'il change sous nos yeux, les joueurs l'enfilent l'un après l'autre, en faisant le tour du cercle */
 habille(k,vite){const c=this;if(c.kit===k)return;c.kit=k;c.j.slice().sort((a,b)=>Math.atan2(a.y,a.x)-Math.atan2(b.y,b.x)).forEach((j,i)=>{const n=j.gb?k.g:k.j;if(vite)j.ten=n;else{j.tenN=n;j.tenT=c.t+i*.05}})},
 bord(cote,y){return[cote*(this.demi()+2.5),y]},
 sortir(j,x,y){const c=this;j.sort=1;if(j.p){j.p.q=null;j.p=null}j.role='';j.cha=0;const i=c.file.indexOf(j);if(i>=0)c.file.splice(i,1);const e=c.bord(j.x>=0?1:-1,j.y+rnd(-2,2));j.ex=x===undefined?e[0]:x;j.ey=y===undefined?e[1]:y;if(c.b.chez===j||c.b.vers===j)c.relance(j)},
 /* une place par joueur attendu, réparties sur le cercle ; celles du bas se remplissent en dernier */
 rond(N){
  const c=this,old=c.places;if(old.length===N)return;
  c.places=Array.from({length:N},(_,i)=>{const a=-PI/2+TAU*(i+.5)/N;return{i,a,ta:a,q:null}});
  old.filter(p=>p.q).sort((a,b)=>a.a-b.a).forEach(p=>{const v=c.places.filter(q=>!q.q);if(!v.length){p.q.p=null;p.q.role='';return}const m=v.reduce((m,q)=>Math.abs(q.a-p.a)<Math.abs(m.a-p.a)?q:m);m.q=p.q;p.q.p=m;m.a=p.a});
  if(!N){c.ordre=[];return}
  const res=N>4?[N/2|0,(N/2|0)-2]:[],reste=c.places.filter(p=>!res.includes(p.i)),o=[reste.shift()];
  while(reste.length){let b=0,bd=-1;reste.forEach((p,k)=>{const d=Math.min(...o.map(o=>{const e=Math.abs(o.i-p.i);return Math.min(e,N-e)}))*10-Math.abs(p.ta)*.01;if(d>bd){bd=d;b=k}});o.push(reste.splice(b,1)[0])}
  c.ordre=[...o,...res.map(i=>c.places[i])]},
 xy(p){return[Math.cos(p.a)*RAYON,Math.sin(p.a)*RAYON]},
 prend(j,p){j.p=p;p.q=j;j.role='rond';j.cha=0},
 /* un joueur entre : à une place libre, sinon sur la liste d'attente */
 arrive(w=0,j){
  const c=this,p=c.ordre.find(q=>!q.q),n=c.k;
  if(!j){let e;if(p){const[x,y]=c.xy(p);e=c.bord(x>=0?1:-1,y*.8)}else e=c.bord(c.bordLibre(),3);j=c.creer(e[0]+Math.sign(e[0])*(n%4)*1.6,e[1],{w:c.t+w,d:e[0]>0?PI:0})}
  if(p)c.prend(j,p);else c.auBord(j);return j},
 /* la liste d'attente : chacun va du côté où il y a le moins de monde, et n'en change plus */
 bordLibre(){const n=g=>this.file.filter(j=>j.bd===g).length+(g<0&&this.cp?1:0);return n(1)>n(-1)?-1:1},
 auBord(j){if(!this.file.includes(j)){j.bd=this.bordLibre();this.file.push(j)}j.role='file';j.cha=1},
 entre(){const c=this;while(c.file.length){const p=c.ordre.find(q=>!q.q);if(!p)break;const j=c.file.shift();c.prend(j,p)}},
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
    On le voit de dos : il ne ressemble à personne en particulier */
 placeCoach(){
  const c=this,v=c.vue(),z=c.zone,n=c.file.filter(j=>j.bd<0).length,x=n>2?-11.2:-12.5,s=c.Tj,B=c.bande();
  if(B)return[-B.x,Math.min(B.b,Math.max(3.8,B.h+n*Math.min(1.35*s,(B.b-B.h)/Math.max(1,n))))];
  return[x,c.W/2+x*v.pxm-.32*s*v.pxm>66?3.8:Math.min(3.8,(z.y+z.h-2*PF.rac.y-9-v.cy)/v.pxm)]},
 leCoach(dt){
  const c=this,la=c.cp&&c.mode==='cercle';let q=c.co;if(!q&&!la)return;
  if(!q)q=c.co={role:'coach',x:-c.demi()-2,y:c.placeCoach()[1],vx:0,vy:0,d:0,ph:2.3,s:{x:1},gr:1.07,cote:1,pied:0,tete:0,cha:0,peau:'#c98c61',cf:12,sh:'#1d2622',att:4};
  q.ten=PF.survet(c.kit.j); /* son survêtement suit le maillot du match */
  const[tx,ty]=la?c.placeCoach():[-c.demi()-2.5,q.y],dx=tx-q.x,dy=ty-q.y,l=hyp(dx,dy),v=la?Math.min(clamp(c.demi()*.18,3,4),l*1.8):c.mode==='cercle'?4.4:Math.max(8,c.demi()*.9),k=Math.min(1,dt*6);
  if(!la&&l<.9){c.co=null;return}
  q.vx+=((l?dx/l:0)*v-q.vx)*k;q.vy+=((l?dy/l:0)*v-q.vy)*k;q.x+=q.vx*dt;q.y+=q.vy*dt;
  const cap=hyp(q.vx,q.vy)>.9?Math.atan2(q.vy,q.vx):-.95;q.d+=((((cap-q.d+PI)%TAU)+TAU)%TAU-PI)*Math.min(1,dt*4)},
 /* Présent : un joueur de plus entre, comme n'importe quel autre. Aucun ne te représente : c.moi ne sert qu'à savoir
    si ta réponse est sur la liste d'attente. Absent après Présent : un joueur, n'importe lequel, s'en va */
 venir(){this.moi=this.arrive()},
 partir(){
  const c=this,m=c.moi;c.moi=null;if(!m)return;if(!m.sort&&m.role==='file'){c.sortir(m);return}
  const o=c.nous().filter(j=>j.role==='rond'&&j!==c.b.chez&&j!==c.b.vers);if(o.length)c.sortir(o[Math.random()*o.length|0]);c.entre()},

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

 /* --- la brésilienne : le ballon ne touche jamais le sol --------------------- */
 prets(){return this.j.filter(j=>j.role==='rond'&&!j.sort&&j.arr)},
 /* vu de dos, un joueur jongle sur le côté : son corps ne cache jamais le ballon. 0 de face, 1 de dos */
 dos(j){return PF.smooth(.2,.75,-Math.sin(j.d))},
 /* le point où ce joueur touchera le ballon : au bout du pied, ou sur le front */
 vise(j,t){const s=this.Tj*j.gr,q=t?0:this.dos(j),u=t?TETE[0]:lerp(PIED[0],.12,q),v=t?0:lerp(.09,.50,q)*j.cote;return[j.x+(Math.cos(j.d)*u-Math.sin(j.d)*v)*s,j.y+(Math.sin(j.d)*u+Math.cos(j.d)*v)*s*PLAT]},
 lance(j,T,tete,meme){const c=this,b=c.b,z1=(tete?TETE[1]:PIED[1])*c.Tj*j.gr,g=PESE*c.Tj;Object.assign(b,{m:'air',x0:b.x,y0:b.y,z0:b.z,z1,tt:tete,T,t:0,g,vz:(z1-b.z)/T+g*T/2,vers:j,chez:null,meme,ec:(Math.random()-.5)*(meme?.16:.34)*c.Tj,da:meme?-5:9});const v=c.vise(j,tete);b.dir=Math.atan2(v[1]-b.y,v[0]-b.x)},
 pose(x,y){Object.assign(this.b,{m:'va',px:x,py:y,vers:null,chez:null})},
 suivant(j){const c=this,P=c.prets(),o=P.filter(q=>q!==j&&(P.length<4||!c.b.hist.includes(q)));return o[Math.random()*o.length|0]||null},
 passe(j){const c=this,b=c.b,q=c.suivant(j);if(!q)return false;
  b.hist=[j,...b.hist].slice(0,2);c.lance(q,.86+hyp(q.x-b.x,q.y-b.y)/40+Math.random()*.18,Math.random()<.34?1:0,0);return true},
 /* le joueur visé s'en va : le ballon change de direction, ou retombe */
 relance(s){const c=this,b=c.b,q=c.mode==='cercle'&&c.suivant(s);if(q)c.lance(q,.8+hyp(q.x-b.x,q.y-b.y)/32,0,0);else if(b.m!=='horl'){b.m='tombe';b.vers=b.chez=null;b.v=0}},
 touche(j){const c=this,b=c.b,P=c.prets().length;b.chez=j;if(!b.meme)j.reste=P<2?99:b.tt?0:Math.random()*3|0;if(j.reste>3&&P>1)j.reste=0;
  if(b.tt)j.tete=1;else{j.pied=1;j.kp=j.cote;if(c.dos(j)<.5)j.cote=-j.cote}
  if(j.reste>0||!c.passe(j)){j.reste--;const seul=P<2;c.lance(j,seul?(Math.random()<.22?1.05:rnd(.52,.74)):rnd(.52,.68),seul&&Math.random()<.2?1:0,1)}},

 /* --- changer de scène --------------------------------------------------------- */
 scene(m,o={}){
  const c=this,was=c.mode,b=c.b;c.mode=m;c.evt=[];
  if(m==='horloge')c.entreHorloge(was,o);
  else{c.eau=0;c.coupB=null;b.dep=null;if(b.m==='horl'){b.m='sol';b.z=0}
   if(m==='vide'){c.nous().forEach(j=>c.sortir(j));c.moi=null;c.rond(0);c.pose(0,REPOS);c.traceur=o.trace?c.traceur&&!c.traceur.part?c.traceur:{}:null}
   else{
    if(c.traceur){if(c.traceur.vite)c.traceur.part=1;else c.traceur=null}
    if(was!=='cercle'){c.nous().forEach(j=>{j.role='';j.p=null});c.places=[];c.file=[]}
    c.rond(o.places);c.nous().filter(j=>!j.p&&!c.file.includes(j)).forEach(j=>c.arrive(0,j));
    const tot=o.n+(o.att||0)+(o.plus||0),la=c.nous();
    if(la.length>tot)la.slice(tot).forEach(j=>c.sortir(j));
    for(let i=la.length;i<tot;i++)c.arrive(.15+.05*(i-la.length));c.entre();c.moi=o.plus?c.file[c.file.length-1]||c.nous()[0]:null;
    if(b.m!=='air')c.pose(0,REPOS);b.pret=c.t+(was===m?.2:1.1)}}
  if(o.tond)c.tond=c.tond&&!c.tond.part?c.tond:{d:TONTE.heure(Date.now()/1000)};else if(c.tond)c.tond.part=1;
  c.arcT=o.trace||1;if(o.trace&&c.arc>o.trace)c.arc=0;
  c.cp=m==='cercle'&&!!o.coach;
  c.traitS.t=o.trait===undefined?1:o.trait;c.vueLarge=o.large||0;c.balle=o.balle===undefined?1:o.balle;c.mes=.9},

 step(dt){
  const c=this;c.t+=dt;const t=c.t,b=c.b;
  for(const e of c.evt.filter(e=>e.t<=t)){c.evt.splice(c.evt.indexOf(e),1);e.f()}
  if(c.mes>0){c.mes-=dt;c.mesure()}
  c.tjS.t=c.taille();c.Tj=c.tjS.step(dt);c.traitS.step(dt);
  c.trou=lerp(c.trou===undefined?1:c.trou,c.trouT===0?0:1,Math.min(1,dt*4));
  if(c.arc<c.arcT)c.arc=Math.min(c.arcT,c.arc+dt*(c.traceur?(c.traceur.vite?.32:.19):.9));else if(c.traceur&&c.arcT<.98)c.arc=c.arcT=Math.min(.9,c.arcT+dt*.0016);
  c.places.forEach(p=>{p.a=lerp(p.a,p.ta,Math.min(1,dt*5))});
  if(c.mode==='horloge')c.horloge(dt);
  c.secou=(c.secou||0)*Math.exp(-5.5*dt);if(c.onde){c.onde.r+=dt*24;c.onde.f*=Math.exp(-2.1*dt);if(c.onde.f<.01)c.onde=null}
  for(const j of c.j){
   if(j.tenT&&t>j.tenT){j.tenT=0;j.ten=j.tenN;j.s.x=.84}
   if(t<j.w)continue;let tx,ty,vm=24,vers=null;
   if(j.sort){tx=j.ex;ty=j.ey;vm=20}
   else if(j.role==='rond'&&j.p){const[x,y]=c.xy(j.p),w=j.arr?.12:0;tx=x+Math.cos(t*1.3+j.ph)*w;ty=y+Math.sin(t*1.7+j.ph)*w;if(b.vers===j&&b.m==='air'){tx+=Math.cos(j.d+1.57)*b.ec;ty+=Math.sin(j.d+1.57)*b.ec}
    vers=b.chez===j||(b.vers===j&&b.meme)?[0,0]:[b.x,b.y]}
   else if(j.role==='file'){const p=c.placeFile(j);tx=p[0]+Math.cos(t*1.1+j.ph)*.08;ty=p[1]+Math.sin(t*1.4+j.ph)*.08;vers=[b.x,b.y]}
   else continue;
   const dx=tx-j.x,dy=ty-j.y,l=hyp(dx,dy),sp=vm*Math.min(1,l/3.7),k=Math.min(1,dt*9);
   j.vx+=((l?dx/l:0)*sp-j.vx)*k;j.vy+=((l?dy/l:0)*sp-j.vy)*k;j.x+=j.vx*dt;j.y+=j.vy*dt;
   if(j.role==='rond'){if(l<.95)j.arr=1;if(l>2.4)j.arr=0}else j.arr=0;
   const cib=hyp(j.vx,j.vy)>1.45*c.Tj?Math.atan2(j.vy,j.vx):vers?Math.atan2(vers[1]-j.y,vers[0]-j.x):j.d;j.d+=((((cib-j.d+PI)%TAU)+TAU)%TAU-PI)*Math.min(1,dt*9);
   j.pied*=Math.exp(-8*dt);j.tete*=Math.exp(-8*dt);j.s.step(dt)}
  c.j=c.j.filter(j=>!(j.sort&&hyp(j.ex-j.x,j.ey-j.y)<2));
  c.leCoach(dt);c.tondre(dt);c.volBallon(dt);
  /* texte à la craie : on efface, on attend que la caméra se pose, on repeint */
  const T=c.txt,lim=c.mode==='cercle'?c.places.length:c.traceur?'traceur':'',change=T.a!==T.n[0]||T.ha!==T.n[1]||T.hb!==T.n[2]||T.lim!==lim,calme=Math.abs(c.V.pxm.t-c.V.pxm.x)<c.V.pxm.t*.12;
  if(change){T.p-=dt*4;if(T.p<=0){T.p=0;[T.a,T.ha,T.hb]=T.n;T.lim=lim}}else if(!calme&&T.p<1)T.p=Math.max(0,T.p-dt*4);else if(T.p<1)T.p=Math.min(1,T.p+dt*(c.vTxt||1.5));
  c.anime3(dt);c.apres&&c.apres(dt)},
 volBallon(dt){
  const c=this,b=c.b,t=c.t;b.vu=clamp(b.vu+(c.balle?dt*4:-dt*5));
  if(b.m==='sol'){if(c.mode==='cercle'&&t>(b.pret||0)){const q=c.prets()[0];if(q){c.lance(q,.7+hyp(q.x-b.x,q.y-b.y)/32,0,0)}}}
  else if(b.m==='air'){b.t+=dt;const f=clamp(b.t/b.T),j=b.vers,v=c.vise(j,b.tt);b.x=lerp(b.x0,v[0],f);b.y=lerp(b.y0,v[1],f);b.z=Math.max(0,b.z0+b.vz*b.t-b.g*b.t*b.t/2);b.a+=b.da*dt;
   if(b.t>=b.T){b.z=b.z1;if(!j.sort&&j.role==='rond'&&c.mode==='cercle')c.touche(j);else c.relance(j)}else if(j.sort)c.relance(j)}
  else if(b.m==='va'){const k=Math.min(1,dt*4),d=hyp(b.px-b.x,b.py-b.y);b.dir=Math.atan2(b.py-b.y,b.px-b.x);b.a+=d*dt*3;b.x=lerp(b.x,b.px,k);b.y=lerp(b.y,b.py,k);b.z=lerp(b.z,0,Math.min(1,dt*7));if(d<.08&&b.z<.05){b.m='sol';b.z=0}}
  else if(b.m==='tombe'){const g=PESE*2*c.Tj;b.v-=g*dt;b.z+=b.v*dt;if(b.z<0){b.z=0;b.v=Math.abs(b.v)*.5;if(b.v<.5*c.Tj){b.v=0;c.pose(0,REPOS)}}b.x=lerp(b.x,0,dt*1.4);b.y=lerp(b.y,REPOS,dt*1.4);b.a+=3*dt}},
};
})();
