/* Ce que font les joueurs et le ballon. Tout est en mètres : x en travers de l'écran, y vers le bas.
   Trois scènes : « vide » (personne, le traceur de lignes ou la tondeuse), « cercle » (la brésilienne), « horloge » (le match, voir horloge.js).
   Le dessin est fait par scene3d.js. */
(function(){
const {lerp,clamp,Spring}=PF,TAU=Math.PI*2,PI=Math.PI,hyp=Math.hypot,RAYON=9.15;
const rnd=(a,b)=>a+Math.random()*(b-a);
/* un angle ramené entre un demi-tour à gauche et un demi-tour à droite */
const ang=a=>((a+PI)%TAU+TAU)%TAU-PI;
/* les joueurs : peau, cheveux, coiffure (dessinées dans joueur.src.js), chaussures, taille, numéro */
const PERSOS=[['#f1c39c','#5b3821',10,'#ffd23c',1,9],['#7b4b2e','#2a1f1a',4,'#ffffff',1.02,7],['#dba278','#33241c',11,'#ff7a2e',1.03,4],['#f6d2b3','#c9963f',3,'#5cc8ff',.96,10],['#925e3c','#2a1f1a',9,'#ffffff',1.02,11],['#f4cba8','#b04a22',1,'#1d2622',1.04,1],['#c98c61','#2a1f1a',8,'#ffd23c',.98,8],['#f0c4a0','#8d8d8d',2,'#1d2622',1,5],['#6e432b','#2a1f1a',0,'#ff7a2e',1.03,6],['#cf9468','#3a2417',7,'#ffffff',.95,14],['#f5cfae','#2e2622',6,'#5cc8ff',1,2],['#9a6644','#2a1f1a',2,'#ffffff',1.02,3],['#dca67d','#5b3821',5,'#ffd23c',.97,17],['#74472d','#2a1f1a',1,'#5cc8ff',.98,12],['#f3c8a3','#c9963f',0,'#ff7a2e',1.01,15],['#c78a60','#2e2622',10,'#ffffff',1,13],['#925e3c','#2a1f1a',3,'#1d2622',.96,18],['#f1c39c','#5b3821',11,'#ffd23c',1.03,16],['#7b4b2e','#2a1f1a',7,'#ffffff',.96,20],['#dba278','#33241c',6,'#ff7a2e',1,19]];
/* les prénoms, inventés : dans l'appli, c'est le nom affiché de chacun. Toucher un avatar le montre */
const PRENOMS=['Théo','Moussa','Hugo','Louis','Ibrahim','Victor','Karim','Bruno','Samba','Adam','Paul','Yanis','Lucas','Omar','Maxime','Rayan','Kévin','Antoine','Malik','Nolan','Gabin','Sofiane','Mathis','Amadou','Jules','Enzo','Bilal','Simon','Idriss','Arthur','Noé','Walid','Tom','Marius','Ismaël','Romain'];
/* ton avatar : le même que dans la maquette de Profil. Il a 14 jours d'ouverture, comme dans celle des badges : deuxième niveau */
const TOI={toi:1,nom:'Toi',peau:'#dba278',cf:0,ch:'#1c1614',ba:4,sh:'#ffd23c',gr:1,niv:1,gb:false,cap:false};
// Déplacement partagé par le corps et la balle pendant un contact prolongé.
PF.appui=(e,t)=>{
 const q=Math.max(0,t-e.tc),p=clamp(q/(e.tf-e.tc||1)),haut=TOUCHES[e.n].nuque||e.n==='front';
 // Amorti à la descente, puis impulsion encore en mouvement au lâcher.
 const seuil=haut?.048:.075,u=clamp(1+(t-e.tf)/.14);
 const h=-seuil*Math.sin(PI*clamp(q/.32))+(haut?.037:.083)*u*u*u;
 const roule=PF.smooth(.63,1,p);
 return {h,avance:e.n==='front'?.175*roule:0,
  cote:(e.n==='roulette'?.115*Math.sin(TAU*PF.smooth(0,1,p)):0)
      +(TOUCHES[e.n].nuque?.29*roule:0)};
};
const PESE=10.4,PLAT=.5;
/* Le niveau donne un plafond de touches et débloque des gestes cumulés, dans
   l'ordre demandé (docs/refonte/ETAT.md) : le pied, puis la tête et la cuisse,
   puis le talon et l'épaule, et tout le reste à 100 jours. « seul » : les
   renvois qu'il montre aussi quand il n'a personne à qui passer le ballon.
   Un blocage et sa libération forment un seul contact continu. */
const PALIERS=[
 {j:0, reception:['pied','interieur'], place:['droit','gauche'], renvoi:['pied']},
 {j:10,reception:['exterieur'], place:[], renvoi:['exterieur','pichenette','volee','aveugle']},
 {j:20,reception:['cuisse','tete','croise','suspension'], place:['cuisse'], renvoi:['cuisse','tete','teteSautee'], seul:['tete']},
 {j:50,reception:['epaule','opposee'], place:['epaule'], renvoi:['talon','pigeon','epaule','foulard','pivot','talonSaute'], seul:['talon']},
 {j:100,reception:['poitrine','amortiNuque'],
  place:['tour','inverse','crossover','hop','doubleTour','nuque','roulette','pose','poseInterne','poseExterne','genoux','front','clipper'],
  renvoi:['scorpion','ciseau','bicyclette']}
];
const NIVEAUX=PF.niveaux=PALIERS.map(({j},i)=>{
 const groupe=k=>PALIERS.slice(0,i+1).flatMap(p=>p[k]||[]);
 const reception=groupe('reception'),place=groupe('place'),renvoi=groupe('renvoi');
 return {j,n:i+1,reception,place,renvoi,seul:[...place,...groupe('seul')],g:[...new Set([...reception,...place,...renvoi])]};
});
/* Point de contact local (avant, côté, hauteur sous le ballon) et durée de préparation. */
const contact=(u,v,z,av=.3,options={})=>({u,v,z,av,...options});
const pied=contact(.45,.115,.43,.34,{simple:true});
const tour=(sens=1)=>contact(.425,.13,.275,.35,{tour:sens,simple:true});
const nuque=tient=>contact(.225,0,.895,.42,{tient,nuque:true,pr:1});
const TOUCHES=PF.touches={
 pied,droit:{...pied,cote:1},gauche:{...pied,cote:-1},
 cuisse:contact(.255,.115,.695,.30,{pr:1}),tete:contact(.285,0,1.395,.34),
 interieur:contact(.39,.06,.37),exterieur:contact(.36,.34,.41),
 poitrine:contact(.268,0,.853),epaule:contact(.041,.218,1.052,.34),
 croise:contact(.38,-.12,.42),suspension:contact(.42,.12,.72,.4,{saut:.18}),
 opposee:contact(.071,.219,1.05,.38),amortiNuque:nuque(.35),
 pose:contact(.47,.10,.46,.30,{tient:.85,pr:1}),
 poseInterne:contact(.38,.08,.39,.32,{tient:.75}),
 poseExterne:contact(.32,.33,.41,.32,{tient:.75}),
 genoux:contact(.24,0,.525,.36,{tient:.57}),nuque:nuque(.94),roulette:nuque(1.05),
 front:contact(.10,0,1.423,.42,{tient:.85}),
 tour:tour(),inverse:tour(-1),doubleTour:tour(2),hop:tour(),crossover:tour(-1),
 clipper:contact(-.16,-.23,.35,.4,{arriere:true}),
 pichenette:contact(.46,.11,.29),volee:contact(.55,.14,.65),
 teteSautee:contact(.285,0,1.555,.46,{saut:.16}),aveugle:contact(.42,.14,.40),
 talon:contact(-.44,.29,.52,.32,{arriere:true}),
 talonSaute:contact(-.44,.29,.73,.4,{arriere:true,saut:.21}),
 pigeon:contact(-.24,.39,.58,.35,{arriere:true}),
 foulard:contact(-.07,-.32,.28,.37),pivot:contact(.39,.40,.73,.4,{saut:.12}),
 scorpion:contact(-.52,.22,1.12,.47,{arriere:true,saut:.29}),
 ciseau:contact(.38,.39,1.06,.48,{saut:.30}),
 bicyclette:contact(.225,.12,1.42,.60,{saut:.34})
};
// Répartition en jeu libre uniquement. Le niveau définit les choix
// possibles, le nombre de touches le plus fréquent reste un ou deux.
const LONGUEURS=[[1],[54,46],[38,44,18],[31,41,21,7],[26,38,23,9,4]];
const USAGE=[
 {pied:34,interieur:19,cuisse:19,poitrine:11,exterieur:6,tete:6,
  epaule:3,croise:2.6,opposee:1.9,suspension:1.7,amortiNuque:1.6},
 {droit:25,gauche:25,cuisse:19,epaule:6,tour:5.7,inverse:3.3,hop:2.1,
  crossover:2.2,doubleTour:1.6,pose:3,poseInterne:1.9,poseExterne:1.8,
  genoux:1.5,clipper:1.9,front:1.9,nuque:2.2,roulette:1.6},
 {pied:35,volee:16,cuisse:9,exterieur:9,tete:8,pichenette:8,talon:5,
  epaule:3,aveugle:3,teteSautee:3,pigeon:1.9,foulard:2.7,pivot:2.5,
  talonSaute:1.7,ciseau:3.5,bicyclette:2.5,scorpion:2.2}
];
const special=n=>{
 const a=TOUCHES[n];
 return a.tour||a.tient||a.arriere||['pivot','ciseau','bicyclette','foulard'].includes(n);
};
const acrobatie=n=>['ciseau','bicyclette','scorpion','talonSaute','pivot'].includes(n);
const pioche=poids=>{
 let tir=Math.random()*poids.reduce((a,b)=>a+b,0);
 const index=poids.findIndex(v=>(tir-=v)<0);
 return index<0?poids.length-1:index;
};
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
  const j=Object.assign({x,y,vx:0,vy:0,d:rnd(0,TAU),nom:PRENOMS[k%PRENOMS.length],peau,ch,cf,ba:cf===2||cf===11?4:0,sh,gr,num:k<20?num:k+1,gb:g,cap:k===8,ten:g?c.kit.g:c.kit.j,w:0,ph:k*1.7,ge:[],niv:[1,2,0,3,1,2,4,1,0,2,3,1,2,0,1,4,2,1,3,0][k%20],cote:k%2?1:-1,s:new Spring(1,240,14),p:null,role:'',vm:24},o);if(j.toi)j.ten=c.kit.j;c.j.push(j);return j},
 nous(){return this.j.filter(j=>!j.sort)},
 /* le maillot choisi pour ce match. S'il change sous nos yeux, les joueurs l'enfilent l'un après l'autre, en faisant le tour du cercle */
 habille(k,vite){const c=this;if(c.kit===k)return;c.kit=k;c.j.slice().sort((a,b)=>Math.atan2(a.y,a.x)-Math.atan2(b.y,b.x)).forEach((j,i)=>{const n=j.gb?k.g:k.j;if(vite)j.ten=n;else{j.tenN=n;j.tenT=c.t+i*.05}})},
 bord(cote,y){return[cote*(this.demi()+2.5),y]},
 sortir(j,x,y){const c=this;j.sort=1;if(j.p){j.p.q=null;j.p=null}j.role='';j.cha=0;const i=c.file.indexOf(j);if(i>=0)c.file.splice(i,1);const e=c.bord(j.x>=0?1:-1,j.y+rnd(-2,2));j.ex=x===undefined?e[0]:x;j.ey=y===undefined?e[1]:y;if(c.b.chez===j||c.b.vers===j)c.relance(j)},
 /* une place par joueur attendu, réparties sur le cercle ; celles du bas se remplissent en dernier */
 rond(N){
  const c=this,old=c.places;if(old.length===N)return;
  c.places=Array.from({length:N},(_,i)=>{const a=-PI/2+TAU*(i+.5)/N;return{i,a,ta:a,q:null}});
  old.filter(p=>p.q).sort((a,b)=>a.a-b.a).forEach(p=>{const v=c.places.filter(q=>!q.q);if(!v.length){p.q.p=null;p.q.role='';return}const m=v.reduce((m,q)=>Math.abs(ang(q.a-p.a))<Math.abs(ang(m.a-p.a))?q:m);m.q=p.q;p.q.p=m;m.a=m.ta+ang(p.a-m.ta)});
  if(!N){c.ordre=[];return}
  const res=N>4?[N/2|0,(N/2|0)-2]:[],reste=c.places.filter(p=>!res.includes(p.i)),o=[reste.shift()];
  while(reste.length){let b=0,bd=-1;reste.forEach((p,k)=>{const d=Math.min(...o.map(o=>{const e=Math.abs(o.i-p.i);return Math.min(e,N-e)}))*10-Math.abs(p.ta)*.01;if(d>bd){bd=d;b=k}});o.push(reste.splice(b,1)[0])}
  c.ordre=[...o,...res.map(i=>c.places[i])]},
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
 // Le joueur peut ouvrir le buste pour une passe latérale. Fixer
 // cette limite AVANT le calcul de la trajectoire et du point de contact.
 deFace(j,d){
  return j.toi&&!j.sort&&j.role==='rond'&&j.y<-.35*RAYON?
   PI/2+clamp(ang(d-PI/2),-1.04,1.04):d
 },
 xy(p){return[Math.cos(p.a)*RAYON,Math.sin(p.a)*RAYON]},
 prend(j,p){j.p=p;p.q=j;j.role='rond';j.cha=0},
 /* un joueur entre : à une place libre, sinon sur la liste d'attente */
 arrive(w=0,j,o){
  const c=this,p=c.ordre.find(q=>!q.q),n=c.k;
  if(!j){let e;if(p){const[x,y]=c.xy(p);e=c.bord(x>=0?1:-1,y*.8)}else e=c.bord(c.bordLibre(),3);j=c.creer(e[0]+Math.sign(e[0])*(n%4)*1.6,e[1],Object.assign({w:c.t+w,d:e[0]>0?PI:0},o))}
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
  if(!q)q=c.co={role:'coach',x:-c.demi()-2,y:c.placeCoach()[1],vx:0,vy:0,d:0,ph:2.3,ge:[],s:{x:1},gr:1.07,cote:1,cha:0,peau:'#c98c61',cf:12,sh:'#1d2622',attitude:4};
  q.ten=PF.survet(c.kit.j); /* son survêtement suit le maillot du match */
  const[tx,ty]=la?c.placeCoach():[-c.demi()-2.5,q.y],dx=tx-q.x,dy=ty-q.y,l=hyp(dx,dy),v=la?Math.min(clamp(c.demi()*.18,3,4),l*1.8):c.mode==='cercle'?4.4:Math.max(8,c.demi()*.9),k=Math.min(1,dt*6);
  if(!la&&l<.9){c.co=null;return}
  q.vx+=((l?dx/l:0)*v-q.vx)*k;q.vy+=((l?dy/l:0)*v-q.vy)*k;q.x+=q.vx*dt;q.y+=q.vy*dt;
  const cap=hyp(q.vx,q.vy)>.9?Math.atan2(q.vy,q.vx):-.95;q.d+=((((cap-q.d+PI)%TAU)+TAU)%TAU-PI)*Math.min(1,dt*4)},
 /* Présent : ton avatar entre, avec son cercle vert ; à toi seul il est montré. S'il n'y a plus de place, il attend au bord.
    Absent après Présent : c'est lui qui s'en va, et le premier de la liste d'attente prend sa place */
 venir(w=0){if(!this.moi)this.moi=this.arrive(w,0,TOI)},
 partir(){const c=this,m=c.moi;c.moi=null;if(!m||m.sort)return;c.sortir(m);c.entre()},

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
 dos(j,d=j.d){return PF.smooth(.2,.75,-Math.sin(d))},
 /* le point où ce geste rencontre le ballon. g : du côté droit (1) ou gauche (-1) */
 vise(j,n='pied',g=j.cote,d=j.d){const c=this,G=TOUCHES[n];return c.pres(j,G.u,G.v*g,d)},
 pres(j,u,v,d=j.d){const s=this.Tj*j.gr,C=Math.cos(d),S=Math.sin(d);return[j.x+(C*u-S*v)*s,j.y+(S*u+C*v)*s*PLAT]},
 /* La cible est choisie avant d'armer la dernière touche, y compris
    en jeu direct. Un voisin peut recevoir une remise courte. */
 oriente(j,n,meme){
  const c=this,b=c.b,fin=j.suite&&!j.suite.length&&!j.serie;
  const entree=meme?j.ver??j.d:Math.atan2((b.y-j.y)/PLAT,b.x-j.x);
  const q=b.cible=fin?c.suivant(j,entree):null;
  if(TOUCHES[n].arriere)return j.d;
  const ecart=q?ang(Math.atan2((q.y-j.y)/PLAT,q.x-j.x)-entree):0;
  // Une passe en une touche se joue de trois quarts. Sur place, le
  // dernier contrôle donne plus de temps pour ouvrir la hanche.
  return entree+clamp(ecart*(meme?.70:.39),-.96,.96)},
 lance(j,T,n='pied',meme=0,g=0,pes=PESE){
  const c=this,b=c.b,G=TOUCHES[n],s=c.Tj,depart=b.chez,precedent=b.e;
  const z1=G.z*s*j.gr,p=pes*s;
  if(b.vers&&precedent&&precedent.tc>c.t)b.vers.ge=b.vers.ge.filter(e=>e!==precedent);
  const face=c.deFace(j,c.oriente(j,n,meme)),cible=b.cible;
  const entree=Math.atan2((b.y-j.y)/PLAT,b.x-j.x);
  const ecart=cible?ang(Math.atan2((cible.y-j.y)/PLAT,cible.x-j.x)-face):0;
  const orientation=ang(face-j.d);
  j.ver=face;
  if(G.cote)g=G.cote;
  else if(meme&&G.arriere&&n!=='clipper'){
   // Le lob part du côté où le ballon vient d'être contrôlé.
   const lateral=Math.cos(face)*(b.y-j.y)/PLAT-Math.sin(face)*(b.x-j.x);
   g=Math.abs(lateral)>.035*s?Math.sign(lateral):j.cote;
  }
  else if(n==='opposee')g=-j.cote;
  else if(!g)g=G.pr===1?(Math.cos(face)>0?1:-1):n==='epaule'?j.ep=-(j.ep||1):j.cote;
  if(!g)g=1;
  // En trois quarts, choisir le côté du ciseau dès le contrôle,
  // avant de calculer le lob. Éviter la superposition avec la tête.
  if(meme&&n==='ciseau'){
   const projection=cote=>Math.abs(G.u*Math.cos(face)-G.v*cote*Math.sin(face));
   if(projection(g)<.28&&projection(-g)>.35)g=-g;
  }
  // Un geste croisé se joue du côté dégagé. Sur les grands groupes,
  // vérifier avant la chandelle que le contact ne tombera pas sur
  // la tête ou le maillot d'un voisin dans la projection du terrain.
  if(meme&&(n==='foulard'||n==='clipper')&&c.j.length>2){
   const espace=cote=>{
    const [X,Y]=c.vise(j,n,cote,face),h=z1/s+.14;
    const dz=(Y-j.y)/(s*PLAT),haut=h*PLAT+dz*Math.sqrt(1-PLAT*PLAT);
    let libre=.56;
    for(const v of c.j){
     if(v===j||!v.arr||v.sort||Math.abs(X-v.x)>s)continue;
     for(const a of [.87,1.31]){
      const z=(Y-v.y)/s-(h-a*v.gr)*Math.sqrt(1-PLAT*PLAT);
      libre=Math.min(libre,Math.hypot((X-v.x)/s,z,haut-a*v.gr*PLAT));
     }
    }
    return libre;
   };
   const marge=espace(g);
   if(marge<.43&&espace(-g)>marge+.065)g=-g;
  }
  // Les deux coordonnées de réception sont figées ici. Le joueur
  // ajuste son appui, le ballon ne poursuit jamais une cible mobile.
  const base=j.p&&j.arr&&!j.ox&&!j.oy?c.xy(j.p):[j.x,j.y];
  // Fixer à l'avance un point de rencontre accessible. Les remises
  // courtes restent près du cercle, les longues se coupent en allant
  // au-devant du ballon. Tenir compte du pied et de la sortie prévue.
  const porteeInitiale=hyp(b.x-base[0],b.y-base[1])/s;
  const entre=!!(j.p&&j.arr&&!meme&&!j.ox&&!j.oy&&porteeInitiale>1.18);
  const marge=entre?PF.smooth(1.18,3.8,porteeInitiale):0;
  const initiative=Math.sin((j.ph||0)+c.t*1.865+g*.68);
  const avance=entre?(.148+.279*marge+.079*initiative)*(G.nuque?.68:1):0;
  const pas=entre?clamp(.19*Math.sin(entree-face)-g*(.066+.062*marge)
    +.094*Math.sin(ecart)+.062*Math.cos(c.t*1.86),-.255,.255):0;
  let x=meme?j.x:base[0]+s*(Math.cos(entree)*avance-Math.sin(face)*pas);
  let y=meme?j.y:base[1]+s*PLAT*(Math.sin(entree)*avance+Math.cos(face)*pas);
  if(entre&&c.j.length>12){
   // Réserver aussi la largeur des bras de celui qui reste sur la
   // couronne. Si la réception serait trop serrée, raccourcir ou
   // décaler le dernier pas AVANT de résoudre la trajectoire.
   const [X,Y]=c.pres({x,y,gr:j.gr},G.u,G.v*g,face);
   let proche=.82,decalage=0;
   for(const v of c.j){
    if(v===j||!v.arr||v.sort)continue;
    const r=hyp(X-v.x,Y-v.y)/s;
    if(r<proche){proche=r;decalage=Math.atan2(Y-v.y,X-v.x)}
   }
   const espace=Math.min(.202,.82-proche)*s;
   x+=espace*Math.cos(decalage);y+=espace*PLAT*Math.sin(decalage);
  }
  const [x1,y1]=c.pres({x,y,gr:j.gr},G.u,G.v*g,face);
  const dx=x1-b.x,dy=y1-b.y,portee=hyp(dx,dy)/s;
  const renvoi=!!j.suite&&!j.suite.length&&!j.serie;
  const arriere=depart&&!meme&&TOUCHES[precedent?.n]?.arriere;
  if(depart&&!meme){
   // Mesurer l'écart entre partenaires avant le pas de réception.
   // Un voisin reçoit une remise souple, un joueur de l'autre côté
   // une cloche plus ample. La gravité et les jongles restent inchangés.
   const distance=hyp(j.x-depart.x,j.y-depart.y)/s;
   const geste=precedent?.n;
   const aerien=acrobatie(geste);
   // Séparer le rythme du geste et la hauteur d'arrivée. Sur le même
   // trajet, un extérieur file un peu plus, une pichenette prend l'air.
   // Le pied et le rythme propre au passeur nuancent deux remises.
   const tempo=Math.sin((depart.ph||0)+c.t*.91+(precedent?.g||1)*1.6);
   const variation=geste==='pichenette'?.094:geste==='exterieur'?-.044:
    geste==='tete'||geste==='teteSautee'?-.062:geste==='cuisse'?.029:0;
   const loin=PF.smooth(2.5,6.6,distance);
   const hautDepart=PF.smooth(.72,1.43,b.z/s);
   const hautArrivee=PF.smooth(.72,1.4,z1/s);
   const rythme=aerien?clamp(.758+.067*distance+.028*tempo,.81,1.19):
    clamp(.609+.139*distance-.114*loin+variation+.034*tempo
      -(.064*hautDepart+.056*hautArrivee)*(.45+.55*loin),.633,1.43);
   // Le ballon doit encore franchir la tête sur une talonnade et
   // arriver en descente, même si les deux contacts sont très décalés.
   const haut=Math.max(z1,b.z);
   const sommet=Math.max(haut+s*(G.nuque?.68:.16),arriere?2.04*s:0);
   const degagement=Math.sqrt(2*(sommet-b.z)/p)+Math.sqrt(2*(sommet-z1)/p);
   T=Math.max(rythme,degagement,.32+Math.abs(orientation)*.152,G.av+.132);
  }
  // Résistance horizontale linéaire. Normaliser l'intégrale sur toute
  // la durée pour conserver le point de contact et la parabole verticale.
  const frein=depart&&!meme?Math.min(.169,.032*portee):0;
  const chute=frein?-Math.expm1(-frein):0;
  const vitesse=portee/T*(frein?frein/chute:1);
  const axe=meme?0:Math.sin(ang(entree-face));
  const force=cible?clamp(hyp(cible.x-x,cible.y-y)/s/8.4,.15,.73):.34;
  const e=b.e={n,g,debut:c.t,tc:c.t+T,tf:c.t+T+(G.tient||0),recoit:!meme,renvoi,force,axe,ecart,entree:vitesse*Math.exp(-frein),descente:(p*T/2+(b.z-z1)/T)/s};
  // Prévenir le buste dès l'armé du contrôle précédant le lob.
  e.lob=G.z<.8&&!G.tient&&!G.tour&&!!TOUCHES[j.suite?.[0]]?.arriere;
  j.ge.push(e);
  // Après un contrôle haut, déplacer le joueur sous la trajectoire.
  // La balle garde sa parabole. Tenir compte du temps disponible avant
  // la touche suivante pour limiter la vitesse du pas d'ajustement.
  const ajuste=meme&&!G.arriere&&!G.nuque&&!TOUCHES[precedent?.n]?.tour&&
    !TOUCHES[precedent?.n]?.nuque&&precedent?.n!=='front'&&
    Math.max(b.z,z1)>.61*s?Math.min(.164,T*T*.57)*s:0;
  // Le temps de lecture varie avec le lob. Les deux pas gardent
  // leur cadence, et le pied porteur est posé avant les derniers 25 %.
  const cadence=entre?Math.min(T,.685+.087*marge):T;
  const attente=.73*(T-cadence);
  j.offre=null;
  j.appel={ajuste,entree:entre,g,t:c.t,duree:T,cadence,attente,x0:j.x,y0:j.y,x,y,d0:j.d,v0:clamp(j.vd||0,-2.8,2.8),orientation};
  if(depart&&precedent){
   // L'impulsion est le changement de vitesse normale au contact.
   const avant=b.m==='tenu'?0:(b.vz||0)-(b.g||0)*(b.T||0);
   precedent.choc=clamp(((z1-b.z)/T+p*T/2-avant)/(10*s),.16,1.18);
   precedent.portee=portee;
   precedent.monte=((z1-b.z)/T+p*T/2)/s;
   precedent.sortie=vitesse;precedent.direction=ang(Math.atan2(dy/PLAT,dx)-depart.d);
   if(!meme&&depart.p){
    const [X,Y]=c.xy(depart.p),d=depart.d;
    const geste=precedent.n,delai=geste==='bicyclette'?.81:TOUCHES[geste]?.saut?.37:.16;
    const angle=clamp(precedent.direction,-1.25,1.25);
    const a=ang(c.deFace(depart,d+angle*.39)-d);
    depart.accompagne={t:c.t,d,a,g:precedent.g,delai,x:X,y:Y,x0:depart.x,y0:depart.y,
      elan:TOUCHES[geste]?.saut?0:clamp(vitesse*.027,.06,.154)*s,axe:d+angle};
   }
  }
  // Réaction décalée des deux partenaires les plus proches après
  // une acrobatie, hors du chemin du ballon. Aucun tirage supplémentaire.
  if(depart&&!meme&&['bicyclette','scorpion','ciseau'].includes(precedent?.n)){
   const voisins=c.prets().filter(q=>q!==j&&q!==depart&&q.p)
    .sort((a,b)=>hyp(a.x-depart.x,a.y-depart.y)-hyp(b.x-depart.x,b.y-depart.y));
   for(const [i,q] of voisins.slice(0,2).entries()){
    const X=depart.x-q.x,Y=depart.y-q.y;
    q.reaction={t:c.t+.132+.095*i,cote:Math.cos(q.d)*Y-Math.sin(q.d)*X>0?1:-1,grand:i===0};
   }
  }
  // L'effet dépend du pied qui a frappé. La composante latérale
  // est nulle au départ et à l'arrivée, sur l'axe perpendiculaire au vol.
  const coupe=precedent?.n==='exterieur'?1:precedent?.n==='interieur'?-.68:
   precedent?.n==='foulard'?-.83:precedent?.n==='pivot'?.66:0;
  const effet=depart&&!meme&&!arriere?coupe*(precedent?.g||1)*Math.min(.185,.044*portee):0;
  // Le pied qui donne l'impulsion choisit l'axe de rotation. Ne pas
  // changer de sens suivant le pied que choisira le destinataire.
  const frappe=precedent?.n,source=precedent?.g||g;
  const souple=['cuisse','epaule','opposee','poitrine','amortiNuque'].includes(frappe);
  const pique=frappe==='tete'||frappe==='teteSautee'||frappe==='scorpion';
  const spin=meme?(TOUCHES[frappe]?.tour?3.9:souple?1.38:2.44):
   (pique?2.36:souple?2.08:3.42)+Math.min(3.47,vitesse*.82);
  const rotation=effet?clamp(-4.2*effet,-.71,.71):source*(meme?.23:.09);
  const axeVol=meme?depart.d:Math.atan2(dy/PLAT,dx);
  const sens=pique?1:-1;
  // Pour un pied croisé derrière le genou, le ballon reste du côté
  // du pied d'appui, y compris au retour devant le corps.
  const croise=n==='clipper'||n==='foulard';
  const courbe=!meme?0:croise?-g*.326:G.arriere?g*.425:
    G.nuque?g*.32:frappe==='clipper'?-source*.324:0;
  Object.assign(b,{m:'air',x0:b.x,y0:b.y,z0:b.z,p0:b.p||0,x1,y1,p1:(y1-y)/PLAT,
   z1,T,t:0,g:p,vz:(z1-b.z)/T+p*T/2,vers:j,chez:null,meme,
   da:spin,frein,chute,effet,rotation,axeVol,sens,dir:Math.atan2(dy,dx),sortie:null,degage:0,
   courbe,cap:effet?Math.atan2(dy/PLAT,dx):face,e})},
 pose(x,y){Object.assign(this.b,{m:'va',px:x,py:y,vers:null,chez:null})},
 suivant(j,face=j.d){
  const c=this,P=c.prets(),o=P.filter(q=>q!==j&&(P.length<4||!c.b.hist.includes(q)));
  const poids=o.map(q=>{
   const a=ang(Math.atan2((q.y-j.y)/PLAT,q.x-j.x)-face);
   const pret=q.ge.some(e=>e.n==='bicyclette'&&c.t-e.tf<.9)?.08:1;
   // Lever la tête avant de donner. Alterner petites remises et
   // changements de côté, en favorisant le joueur déjà en appui.
   const distance=hyp(q.x-j.x,(q.y-j.y)/PLAT)/c.Tj;
   const loin=PF.smooth(2.6,5.6,distance);
   const variation=c.derniereLongueur>4.65?1.31-.59*loin:.86+.43*loin;
   const ouvert=q.offre&&c.t>q.offre.t+q.offre.duree*.65?1.36:1;
   // Sur un cercle plein, éviter la passe qui raserait la tête
   // d'un voisin. Tester la corde dans le plan du terrain avant
   // de choisir la cible, et non lorsque la balle arrive sur lui.
   let ligne=1;
   if(P.length>12){
    const dx=q.x-j.x,dy=q.y-j.y,l2=dx*dx+dy*dy;
    for(const v of P){
     if(v===j||v===q||!l2)continue;
     const x=v.x-j.x,y=v.y-j.y,u=(x*dx+y*dy)/l2;
     if(u<=.04||u>=.96)continue;
     const marge=hyp(x-dx*u,y-dy*u)/c.Tj;
     ligne=Math.min(ligne,.024+.976*PF.smooth(.34,.89,marge));
    }
   }
   return ligne*pret*variation*ouvert*(.29+.71*Math.cos(a*.5)**2);
  });
  let tir=Math.random()*poids.reduce((a,x)=>a+x,0);
  return o.find((q,i)=>(tir-=poids[i])<=0)||o[0]||null},
 passe(j){const c=this,b=c.b,P=c.prets(),q=b.cible&&b.cible!==j&&P.includes(b.cible)?b.cible:c.suivant(j);b.cible=null;if(!q)return false;
  c.derniereLongueur=hyp(q.x-j.x,(q.y-j.y)/PLAT)/c.Tj;
  b.hist=[j,...b.hist].slice(0,2);j.suite=null;j.ver=undefined;c.lance(q,1,c.accueil(q),0);return true},
 /* le joueur visé s'en va : le ballon change de direction, ou retombe */
 relance(s){const c=this,b=c.b,q=c.mode==='cercle'&&c.suivant(s);if(q)c.lance(q,.8+hyp(q.x-b.x,q.y-b.y)/32,c.accueil(q));else if(b.m!=='horl'){b.m='tombe';b.vers=b.chez=null;b.v=0}},
 /* Décider avant le départ de la passe : en une touche, préparer directement le renvoi. */
 accueil(j){
  const N=NIVEAUX[j.niv],r=this.rythme||(this.rythme={repos:0,depuis:0,recents:[]});
  const n=1+pioche(LONGUEURS[j.niv].map((w,i)=>{
   const long=i>=3&&r.long;
   return w*(long?.14:1)*(i===j.longueur-1&&N.n>2?.76:1);
  }));
  const bloc=[];
  const choisir=(liste,categorie)=>{
   const dernier=bloc[bloc.length-1];
   // Une seule figure par possession. Laisser passer une remise
   // simple après une figure et espacer deux grandes acrobaties.
   const choix=liste.filter(x=>!special(x)||
    (!r.repos&&!bloc.some(special)&&!(r.recentVol&&acrobatie(x))));
   const options=choix.length?choix:liste;
   const poids=options.map(x=>{
    let w=USAGE[categorie][x]||1;
    const age=r.recents.indexOf(x);
    if(special(x)){
     if(age>=0)w*=.085;
     else w*=1+Math.min(1.45,r.depuis*.23);
    }
    if(x===dernier)w*=.23;
    if(x===r.fin&&categorie===2)w*=.25;
    if(x===j.fin&&categorie===2)w*=.56;
    if(x===j.debut&&categorie===0)w*=.56;
    if(x===r.debut&&categorie===0)w*=.57;
    // Alternance des pieds et sortie du contrôle vers une surface
    // voisine. Une poitrine descend plus souvent sur la cuisse.
    if(dernier==='poitrine'&&x==='cuisse')w*=2.6;
    if((dernier==='droit'&&x==='gauche')||(dernier==='gauche'&&x==='droit'))w*=2;
    if(dernier==='cuisse'&&['volee','gauche','droit'].includes(x))w*=1.6;
    if(dernier&&TOUCHES[dernier].z>.8&&acrobatie(x))w*=.26;
    if(!dernier&&categorie===2&&x==='pied')w*=1.45;
    return w;
   });
   return options[pioche(poids)];
  };
  if(n===1){
   bloc.push(choisir(N.renvoi.filter(x=>!TOUCHES[x].arriere&&
    !['bicyclette','ciseau','foulard'].includes(x)),2));
  }else{
   bloc.push(choisir(N.reception,0));
   for(let i=1;i<n;i++){
    const avant=TOUCHES[bloc[i-1]],fin=i===n-1;
    let options=(fin?N.renvoi:N.place).filter(x=>!bloc.slice(1).includes(x));
    if(avant.tour)options=fin?['pied']:['droit','gauche'];
    else if(avant.tient||avant.arriere){
     options=options.filter(x=>!TOUCHES[x].tient&&!TOUCHES[x].arriere&&!TOUCHES[x].nuque);
     if(avant.nuque||avant===TOUCHES.front)options=fin?['pied','cuisse']:['droit','gauche','cuisse'];
    }
    bloc.push(choisir(options,fin?2:1));
   }
  }
  const figure=bloc.some(special),acro=bloc.some(acrobatie);
  r.repos=figure?1:Math.max(0,r.repos-1);
  r.recentVol=acro?4:Math.max(0,(r.recentVol||0)-1);
  r.depuis=figure?0:r.depuis+1;
  r.recents=bloc.concat(r.recents).slice(0,14);
  j.longueur=n;r.long=n>=4;
  r.debut=j.debut=bloc[0];r.fin=j.fin=bloc[n-1];
  j.suite=bloc.slice(1);return bloc[0]},
 seul(j,a){
  const G=TOUCHES[a],L=NIVEAUX[j.niv].seul;
  if(G.tour||G.tient||G.arriere||Math.random()<.30)return 'pied';
  const recent=j.solo||[];
  const x=L[pioche(L.map(n=>{
   let w=USAGE[1][n]||USAGE[2][n]||1;
   if(special(n)&&recent.slice(0,2).some(special))return 0;
   if(n===a||recent.includes(n))w*=.24;
   return w;
  }))];
  j.solo=[x,...recent].slice(0,5);
  return x},
 vol(a,b,z0){
  const A=TOUCHES[a],B=TOUCHES[b];
  // Une nuque ou un front se dégage vers le bas, sans catapulter la balle.
  if(A.nuque||a==='front')return (.82+Math.sqrt(.82**2+2*PESE*(z0-B.z)))/PESE;
  // La cuisse et le buste absorbent l'arrivée. Conserver un
  // rebond bas pour que la balle reste devant le corps.
  const marge=A.tient?.165:a==='cuisse'?.176:a==='poitrine'?.095:
    a==='epaule'||a==='opposee'?.163:A.simple?(B.tour?.264:.251):.296;
  const lift=acrobatie(b)?.187:B.tour?.096:.116;
  const dos=B.arriere||A.arriere||B.nuque||b==='foulard';
  const h=Math.max(z0+marge,B.z+lift,dos?1.875:0)+Math.random()*(dos?.064:.117);
  const temps=Math.sqrt(2*(h-z0)/PESE)+Math.sqrt(2*(h-B.z)/PESE);
  return B.saut?Math.max(temps,Math.sqrt(B.saut/9.1)+.36):temps},
 touche(j){
  const c=this,b=c.b,e=b.e,G=TOUCHES[e.n];b.chez=j;e.tc=e.tf=c.t;
  if(G.simple&&c.dos(j)<.5)j.cote=-e.g;
  if(c.prets().length<2){if(!j.serie){j.serie=1;j.nt=0;j.vus=null;j.tient=8+Math.random()*9|0}j.suite=null}
  else if(!b.meme||!j.suite||j.serie){j.serie=0;j.suite=j.suite||[];j.nt=0}j.nt++; /* nt : sa première touche, sa deuxième… */
  if(G.tient){e.tf=c.t+G.tient;b.m='tenu';return} /* il le garde posé un instant */
  c.enchaine(j)},
 /* la touche suivante : pour lui, ou il renvoie */
 enchaine(j){
  const c=this,b=c.b,e=b.e,s=c.Tj*j.gr;let n=j.suite&&j.suite.shift();
  if(!n){if(c.passe(j))return;if(!j.niv&&j.nt>=j.tient)return c.perd(j);n=c.seul(j,e.n)}
  if(TOUCHES[e.n].tour){
   e.T=e.n==='doubleTour'?.676:.55;
   if(n==='droit'||n==='gauche')n=e.g===1?'droit':'gauche';
   c.lance(j,e.T,n,1,e.g,PESE*j.gr);b.e.apresTour=true;return}
  c.lance(j,c.vol(e.n,n,b.z/s),n,1,0,PESE*j.gr);
  if(TOUCHES[e.n].nuque)b.degage=e.g;else if(e.n==='front')b.degage=e.g*.68},

 /* --- seul, au départ, il perd parfois le ballon --------------------------------
    Sa dernière touche part de travers, d'un côté puis de l'autre de sa place. Le ballon rebondit, il va le chercher, il recommence */
 perd(j){
  const c=this,b=c.b,s=c.Tj*j.gr,[x,y]=c.xy(j.p),k=j.rate=-(j.rate||(x>0?1:-1)),T=.86,X=x+k*(.62+Math.random()*.22)*s,Y=y+(.10+Math.random()*.16)*s,g=PESE*c.Tj;
  Object.assign(b,{m:'perdu',chez:j,vers:null,vx:(X-b.x)/T,vy:(Y-b.y)/T,v:(0-b.z)/T+g*T/2,va:c.t+.42,da:7,dir:Math.atan2(Y-b.y,X-b.x)});j.suite=null;j.serie=0;j.ver=undefined},
 /* il s'est arrêté à côté du ballon : au début il le ramasse à la main, plus tard il le remonte du pied */
 ramasse(j){
  const c=this,b=c.b,main=j.niv<2,[x,y]=c.xy(j.p),d=main?1.30:.86;j.ox=j.x-x;j.oy=j.y-y;
  const s=c.Tj*j.gr,X=(b.x-j.x)/s,Z=(b.y-j.y)/PLAT/s,C=Math.cos(j.d),S=Math.sin(j.d);
  b.e={n:main?'main':'leve',g:Math.cos(j.d)>0?1:-1,t0:c.t,d,tc:c.t,tf:c.t+d,u:X*C+Z*S,v:-X*S+Z*C};j.ge.push(b.e);b.m='pris'},

 /* --- changer de scène --------------------------------------------------------- */
 scene(m,o={}){
  const c=this,was=c.mode,b=c.b;c.mode=m;c.evt=[];
  if(m==='horloge')c.entreHorloge(was,o);
  else{c.eau=0;c.coupB=null;b.dep=null;if(b.m==='horl'){b.m='sol';b.z=0}
   if(m==='vide'){c.moi=null;c.nous().forEach(j=>c.sortir(j));c.rond(0);c.pose(0,REPOS);c.traceur=o.trace?c.traceur&&!c.traceur.part?c.traceur:{}:null}
   else{
    if(c.traceur){if(c.traceur.vite)c.traceur.part=1;else c.traceur=null}
    if(was!=='cercle'){c.nous().forEach(j=>{j.role='';j.p=null});c.places=[];c.file=[]}
    c.rond(o.places);c.nous().filter(j=>!j.p&&!c.file.includes(j)).forEach(j=>c.arrive(0,j));
    if(!o.plus&&c.moi)c.partir();
    const tot=o.n+(o.att||0),la=c.nous().filter(j=>!j.toi);
    if(la.length>tot)la.slice(tot).forEach(j=>c.sortir(j));
    for(let i=la.length;i<tot;i++)c.arrive(.15+.05*(i-la.length));c.entre();if(o.plus)c.venir(.15+.05*Math.max(0,tot-la.length));
    if(b.m!=='air')c.pose(0,REPOS);b.pret=c.t+(was===m?.2:1.1)}}
  if(o.tond)c.tond=c.tond&&!c.tond.part?c.tond:{d:TONTE.heure(Date.now()/1000)};else if(c.tond)c.tond.part=1;
  c.arcT=o.trace||1;if(o.trace&&c.arc>o.trace+.01)c.arc=0;
  c.cp=m==='cercle'&&!!o.coach;
  c.traitS.t=o.trait===undefined?1:o.trait;c.vueLarge=o.large||0;c.balle=o.balle===undefined?1:o.balle;c.mes=.9},

 // Pieds en coordonnées de terrain. Un pied en charge garde son point
 // fixe pendant que la hanche le dépasse. L'autre rejoint sa nouvelle
 // empreinte en arc. Mise à jour à l'horloge physique, jamais au dessin.
 // Le voisin de la cible fait un pas pour se rendre disponible.
 // Au passage suivant, il peut reprendre sa place. Les coordonnées
 // sont bornées par l'espace entre deux partenaires de la couronne.
 demarque(){
  const c=this,b=c.b,t=c.t,s=c.Tj,dest=b.vers;
  if(PF.still||!dest||!dest.arr||c.places.length<3)return;
  const libres=c.prets().filter(j=>j!==dest&&j.p&&!j.ox&&!j.oy&&
   !j.offre&&j!==b.chez&&(!j.accompagne||t-j.accompagne.t>j.accompagne.delai+.76)&&
   (!j.derniereOuverture||t-j.derniereOuverture>2.65));
  const dist=(x,y,j)=>hyp(x-j.x,(y-j.y)/PLAT)/s;
  for(const j of libres){
   j.priorite=dist(dest.x,dest.y,j)+1.55*Math.cos(t*2.7+j.ph);
   if(j===b.cible)j.priorite-=4;
  }
  libres.sort((a,b)=>a.priorite-b.priorite);
  let places=Math.min(3,Math.ceil(c.places.length/6));
  for(const j of libres){
   if(!places)break;
   const [x,y]=c.xy(j.p);
   if(dist(x,y,j)>.17||hyp(j.vx,j.vy)>.58*s)continue;
   const distance=Math.min(...c.j.filter(q=>q!==j&&q.arr&&!q.sort).map(q=>dist(x,y,q)));
   const libre=PF.smooth(.84,2.1,distance);
   if(libre<.12)continue;
   const a=Math.atan2(-y/PLAT,-x),C=Math.cos(a),S=Math.sin(a);
   const cote=Math.sign((dest.y-y)*C/PLAT-(dest.x-x)*S)||1;
   const signale=j===b.cible,tempo=.5+.5*Math.sin(t*5.7+j.ph*2);
   const pas=cote*(.084+libre*(.09+.096*tempo));
   const avant=signale?.138:.037+.083*tempo;
   let X=x+s*(C*avant-S*pas),Y=y+s*PLAT*(S*avant+C*pas);
   if(c.places.length>12){
    // Laisser le couloir libre pendant la descente du lob.
    const dx=b.x1-b.x0,dy=b.y1-b.y0;
    const u=clamp(((X-b.x0)*dx+(Y-b.y0)*dy)/(dx*dx+dy*dy||1));
    if(hyp(X-b.x0-u*dx,Y-b.y0-u*dy)<.81*s){
     X=x-.146*s*C;Y=y-.146*s*PLAT*S;
    }
   }
   if(c.j.some(q=>q!==j&&q.arr&&!q.sort&&dist(X,Y,q)<.91))continue;
   // Un pivot peut avoir laissé un pied en l'air. Laisser ce pied
   // finir le premier pas avant de délester l'autre jambe.
   const pieds=j.pieds?.p;
   const reprise=pieds?.[0].h>0?-1:pieds?.[1].h>0?1:0;
   j.offre={p:j.p,t:t+(reprise?0:.038+.173*tempo),duree:.53+.125*tempo,x0:j.x,y0:j.y,x:X,y:Y,
    d:c.deFace(j,a+.23*cote),g:reprise||cote};
   j.derniereOuverture=t;places--;
  }
 },
 phasePas(plan){return (this.t-plan.t-plan.attente)/plan.cadence},
 appuis(j,dt,plan,retour){
  const c=this,t=c.t,s=c.Tj*j.gr;
  if(!j.arr||!j.p||j.sort||j.role!=='rond'||j.ox||j.oy||PF.still||
     hyp(j.vx,j.vy)>s*1.35){j.pieds=null;return}
  const a=j.d,C=Math.cos(a),S=Math.sin(a);
  const sol=(g,x,y,d,r,f)=>({x:x+s*(f*Math.cos(d)-r*g*Math.sin(d)),
    y:y+PLAT*s*(f*Math.sin(d)+r*g*Math.cos(d)),d});
  const libre=g=>sol(g,j.x,j.y,a,.156,g*.076);
  const P=j.pieds||(j.pieds={p:[libre(-1),libre(1)],poids:0});
  P.poids=Math.min(1,P.poids+dt*6);
  const temps=plan?c.phasePas(plan):0;
  let flex=0,bras=0,charge=0;
  for(let i=0;i<2;i++){
   const p=P.p[i],g=i?1:-1;
   const offre=j.offre;
   let but,debut,fin,hausse=.068;
   if(plan&&plan.entree){
    // Petit pas avec le pied libre, puis pose franche de l'appui
    // avant l'armé. Le buste ralentit après la pose du pied.
    const premier=g===plan.g,d=plan.d0+plan.orientation;
    but=sol(g,plan.x,plan.y,d,premier?.14:.127,premier?-.132:.043);
    debut=plan.t+plan.attente+plan.cadence*(premier?.006:.332);
    fin=plan.t+plan.attente+plan.cadence*(premier?.32:.648);
    hausse=premier?.107:.092;
   }else if(retour){
    // Le pied de frappe amortit l'élan. Revenir au cercle en deux pas.
    const premier=g===retour.g;
    but=sol(g,retour.x,retour.y,retour.d+retour.a,.153,g*.068);
    debut=retour.t+retour.delai+(premier?.279:.035);
    fin=debut+.231;
    hausse=.085;
   }else if(offre){
    const premier=g===offre.g;
    but=sol(g,offre.x,offre.y,offre.d,.161,.064*g);
    debut=offre.t+(premier?0:.452)*offre.duree;
    fin=debut+.426*offre.duree;
    hausse=premier?.076:.058;
   }
   const cible=plan?.entree?plan:retour||offre;
   if(cible&&p.ordre!==cible){
    p.ordre=cible;
    p.pas={debut,fin,but,x:p.x,y:p.y,d:p.d,h:p.h||0,hausse};
   }else if(!cible&&!p.pas&&!P.p[1-i].pas){
    // Rattrapage après une rotation, une touche sur place ou un
    // déplacement de la couronne. Ne jamais lever deux appuis à la fois.
    but=libre(g);
    const ecart=hyp(but.x-p.x,(but.y-p.y)/PLAT)/s;
    if(ecart>.127||Math.abs(ang(a-p.d))>.64){
     p.pas={debut:t,fin:t+.209,but,x:p.x,y:p.y,d:p.d,h:0,hausse};
    }
   }
   const pas=p.pas;
   if(pas){
    const u=clamp((t-pas.debut)/(pas.fin-pas.debut)),v=PF.smooth(0,1,u);
    const arc=Math.sin(PI*u)**2;
    p.x=lerp(pas.x,pas.but.x,v);p.y=lerp(pas.y,pas.but.y,v);
    p.d=pas.d+ang(pas.but.d-pas.d)*v;
    p.h=(1-v)*pas.h+pas.hausse*arc;
    flex+=.032*arc;bras+=g*arc;charge-=g*.052*arc;
    if(u>=1){p.pas=null;p.h=0}
   }
   const X=(p.x-j.x)/s,Z=(p.y-j.y)/s/PLAT;
   p.r=clamp(Z*C-X*S,g*.14-.137,g*.14+.137);
   p.f=clamp(X*C+Z*S,-.265,.265);
   p.yaw=clamp(ang(p.d-a),-.42,.42);
  }
  // Abaisser le centre de gravité et charger l'appui opposé juste
  // avant le départ. Ce transfert précède le lever du pied libre.
  const lecture=plan?.entree?PF.smooth(.01,.16,t-plan.t)*
   PF.smooth(-.32,-.055,temps)*(1-PF.smooth(-.055,.15,temps)):0;
  P.flex=flex+.049*lecture;P.bras=bras;P.charge=charge-(plan?.g||0)*.05*lecture;
  const tempsLibre=j.offre?clamp((t-j.offre.t)/j.offre.duree):0;
  P.elan=plan?.entree?Math.sin(PI*clamp(temps/.73))**2:.57*Math.sin(PI*tempsLibre)**2;
  P.frein=plan?.entree?Math.sin(PI*clamp((temps-.435)/.38))**2:0;
 },
 step(dt){
  // Sous-pas de la brésilienne uniquement. Même échantillonnage en
  // 30, 60 ou 120 Hz, sans accélérer les autres scènes de l'accueil.
  if(this.mode==='cercle'&&dt>1/120+1e-8){
   const n=Math.ceil(dt*120-1e-8);
   for(let i=0;i<n;i++)this.step(dt/n);
   return
  }
  const c=this;c.t+=dt;const t=c.t,b=c.b;
  for(const e of c.evt.filter(e=>e.t<=t)){c.evt.splice(c.evt.indexOf(e),1);e.f()}
  c.faceLocale();
  if(c.mes>0){c.mes-=dt;c.mesure()}
  c.tjS.t=c.taille();c.Tj=c.tjS.step(dt);c.traitS.step(dt);
  c.trou=lerp(c.trou===undefined?1:c.trou,c.trouT===0?0:1,Math.min(1,dt*4));
  if(c.arc<c.arcT)c.arc=Math.min(c.arcT,c.arc+dt*(c.traceur?(c.traceur.vite?.32:Math.min(.19,.004+1.6*(c.arcT-c.arc))):.9)); /* le traceur rejoint en douceur l'endroit où en est la semaine */
  c.places.forEach(p=>{p.a+=clamp((p.ta-p.a)*5,-.68,.68)*dt});
  if(c.mode==='horloge')c.horloge(dt);
  c.secou=(c.secou||0)*Math.exp(-5.5*dt);if(c.onde){c.onde.r+=dt*24;c.onde.f*=Math.exp(-2.1*dt);if(c.onde.f<.01)c.onde=null}
  if(c.mode==='cercle'&&b.m==='air'&&!b.meme&&b.e&&b.e!==c.volLu){
   c.volLu=b.e;c.demarque();
  }
  for(const j of c.j){
   if(j.tenT&&t>j.tenT){j.tenT=0;j.ten=j.tenN;j.s.x=.84}
   if(t<j.w)continue;let tx,ty,vm=24,vers=null;
   if(j.sort){tx=j.ex;ty=j.ey;vm=20}
   else if(j.role==='rond'&&j.p){const[x,y]=c.xy(j.p),w=j.arr?.039:0;tx=x+(j.ox||0)+Math.cos(t*1.3+j.ph)*w;ty=y+(j.oy||0)+Math.sin(t*1.7+j.ph)*w;
    /* sans le ballon, le corps s'ouvre vers celui qui l'a ou va l'avoir, et la tête fait le reste */
    const q=b.vers||b.chez;vers=q===j?[0,0]:q&&q.role==='rond'?[q.x*.6,q.y*.6]:[b.x,b.y];
    if(b.chez===j&&b.m==='perdu'){vers=[b.x,b.y];tx=j.x;ty=j.y;if(t>b.va){ /* il va le chercher, et s'arrête juste à côté */
      if(j.ver===undefined)j.ver=b.x+b.vx*.5>j.x?.42:PI-.42;const p=c.pres({x:b.x,y:b.y,d:j.ver,gr:j.gr},-.37,-.10*(Math.cos(j.ver)>0?1:-1));tx=p[0];ty=p[1];vm=13}}
    else if(b.chez===j&&b.m==='pris'){tx=j.x;ty=j.y}}
   else if(j.role==='file'){const p=c.placeFile(j);tx=p[0]+Math.cos(t*1.1+j.ph)*.08;ty=p[1]+Math.sin(t*1.4+j.ph)*.08;vers=[b.x,b.y]}
   else continue;
   const plan=j.appel,place=plan&&!j.sort&&j.role==='rond'&&b.vers===j&&(b.m==='air'||b.m==='tenu');
   const rec=j.accompagne;
   const retour=!place&&rec&&!j.sort&&j.arr&&j.role==='rond'&&t-rec.t<rec.delai+.59&&
     hyp(tx-rec.x,ty-rec.y)<.56&&b.chez!==j?rec:null;
   if(j.offre){
    const r=j.offre;
    if(c.mode!=='cercle'||r.p!==j.p||place||retour||j===b.chez||!j.arr||j.sort||
       PF.still||t>r.t+r.duree+.48||hyp(tx-r.x,ty-r.y)>.49*c.Tj)j.offre=null;
   }
   const suivi=retour&&t-retour.t<.40?retour:null;
   const dx=tx-j.x,dy=ty-j.y,l=hyp(dx,dy),sp=vm*Math.min(1,l/3.7),k=Math.min(1,dt*9);
   j.vx+=((l?dx/l:0)*sp-j.vx)*k;j.vy+=((l?dy/l:0)*sp-j.vy)*k;j.x+=j.vx*dt;j.y+=j.vy*dt;
   if(place){
    const phase=c.phasePas(plan);
    const u=plan.entree?.36*PF.smooth(.02,.4,phase)+.64*PF.smooth(.26,.732,phase):PF.smooth(0,.73,phase);
    const recul=plan.ajuste*Math.sin(PI*clamp(phase))**2;
    j.x=lerp(plan.x0,plan.x,u)-Math.cos(j.ver)*recul;
    j.y=lerp(plan.y0,plan.y,u)-Math.sin(j.ver)*recul*PLAT;
    j.vx=j.vy=0
   }else if(retour){
    const q=t-retour.t;
    const u=PF.smooth(retour.delai,retour.delai+.56,q);
    const pousse=retour.elan*PF.smooth(0,.206,q)*(1-u);
    j.x=lerp(retour.x0,retour.x,u)+pousse*Math.cos(retour.axe);
    j.y=lerp(retour.y0,retour.y,u)+pousse*Math.sin(retour.axe)*PLAT;
    j.vx=j.vy=0
   }else if(j.offre){
    const r=j.offre,q=(t-r.t)/r.duree;
    // Le bassin suit le pied libre avec un léger retard.
    const u=.58*PF.smooth(.044,.54,q)+.42*PF.smooth(.378,.95,q);
    j.x=lerp(r.x0,r.x,u);j.y=lerp(r.y0,r.y,u);j.vx=j.vy=0;
   }
   if(j.role==='rond'){if(l<.95)j.arr=1;if(l>2.4&&b.chez!==j)j.arr=0;
    /* il a ramassé le ballon à côté de sa place : il y revient tranquillement en jonglant */
    if(j.ox&&!(b.chez===j&&(b.m==='perdu'||b.m==='pris'))){const r=hyp(j.ox,j.oy),q=Math.max(0,1-dt*Math.min(2.2,1.1*c.Tj/r));j.ox*=q;j.oy*=q;if(r<.01)j.ox=j.oy=0}}else{j.arr=0;j.ox=j.oy=0}
   const au=b.chez===j||b.vers===j;if(!au&&!j.suite)j.ver=undefined;
   /* il se tourne comme un corps qui a un poids : il s'élance, puis ralentit avant d'arriver, juste à temps pour toucher le ballon. En courant, il regarde devant lui */
   let cib=au&&j.ver!==undefined&&!j.sort?j.ver:vers?Math.atan2(vers[1]-j.y,vers[0]-j.x):j.d;const co=PF.smooth(1.2,2.5,hyp(j.vx,j.vy)/c.Tj);if(co)cib+=ang(Math.atan2(j.vy,j.vx)-cib)*co;
   if(j.arr&&b.m!=='perdu'&&b.m!=='pris')cib=c.deFace(j,cib);
   if(place){
    const r=clamp((t-plan.t)/(plan.duree*.83));
    j.vd=plan.orientation*6*r*(1-r)/(plan.duree*.83)+plan.v0*(1-r)*(1-3*r);
    j.d=plan.d0+plan.orientation*r*r*(3-2*r)+plan.v0*plan.duree*.83*r*(1-r)**2;
   }else if(suivi){
    const r=clamp((t-suivi.t)/.4);
    j.d=suivi.d+suivi.a*r*r*(3-2*r);j.vd=suivi.a*6*r*(1-r)/.4;
   }else{
   const w=au?10.5:5.7;j.vd=clamp((j.vd||0)+(ang(cib-j.d)*w*w-2*w*(j.vd||0))*dt,-9,9);j.d+=j.vd*dt;}
   if(b.chez===j&&b.m==='perdu'&&t>b.va&&!b.z&&l<.16*c.Tj&&hyp(b.vx,b.vy)<.5*c.Tj)c.ramasse(j);
   if(c.mode==='cercle')c.appuis(j,dt,place?plan:null,retour);
   j.s.step(dt)}
  c.j=c.j.filter(j=>!(j.sort&&hyp(j.ex-j.x,j.ey-j.y)<2));
  c.leCoach(dt);c.tondre(dt);c.volBallon(dt);
  /* texte à la craie : on efface, on attend que la caméra se pose, on repeint */
  const T=c.txt,lim=c.mode==='cercle'?c.places.length:c.traceur?'traceur':'',change=T.a!==T.n[0]||T.ha!==T.n[1]||T.hb!==T.n[2]||T.lim!==lim,calme=Math.abs(c.V.pxm.t-c.V.pxm.x)<c.V.pxm.t*.12;
  if(change){T.p-=dt*4;if(T.p<=0){T.p=0;[T.a,T.ha,T.hb]=T.n;T.lim=lim}}else if(!calme&&T.p<1)T.p=Math.max(0,T.p-dt*4);else if(T.p<1)T.p=Math.min(1,T.p+dt*(c.vTxt||1.5));
  c.anime3(dt);c.apres&&c.apres(dt)},
 volBallon(dt){
  const c=this,b=c.b,t=c.t;b.vu=clamp(b.vu+(c.balle?dt*4:-dt*5));
  if(b.m==='sol'){if(c.mode==='cercle'&&t>(b.pret||0)){const q=c.prets()[0];if(q){c.lance(q,.7+hyp(q.x-b.x,q.y-b.y)/32,c.prets().length>1?c.accueil(q):'pied')}}}
  else if(b.m==='air'){
   const j=b.vers;
   b.t=Math.min(b.T,b.t+dt);
   const f=b.t/b.T;
   const u=b.frein?-Math.expm1(-b.frein*f)/b.chute:f;
   b.x=lerp(b.x0,b.x1,u);b.y=lerp(b.y0,b.y1,u);b.p=lerp(b.p0,b.p1,u);
   if(!b.meme&&b.frein){
    // À proximité du corps la profondeur est locale. Faire entrer la
    // sphère du bon côté du joueur sans la faire passer dans son torse.
    const profondeur=(b.y1-b.y0)/PLAT-(b.p1-b.p0);
    const bord=x=>x*(1-PF.smooth(0,.224,x));
    b.p+=clamp(profondeur,-5*c.Tj,5*c.Tj)*(bord(u)-bord(1-u));
   }
   b.z=Math.max(0,b.z0+b.vz*b.t-b.g*b.t*b.t/2);b.a+=b.da*dt;
   // Pour un contrôle vers le dos, la balle contourne l'épaule.
   // Le déplacement transversal est nul aux deux contacts.
   const effet=b.courbe||b.degage*.24||b.effet;
   if(effet){
    const r=4*f*(1-f)*effet*c.Tj;
    b.x-=Math.sin(b.cap)*r;b.y+=Math.cos(b.cap)*r*PLAT;b.p+=Math.cos(b.cap)*r;
   }
   if(b.t>=b.T){
    b.z=b.z1;
    if(!j.sort&&j.role==='rond'&&c.mode==='cercle')c.touche(j);else c.relance(j)
   }else if(j.sort)c.relance(j)}
  else if(b.m==='tenu'){ /* posé sur la nuque ou sur le pied : il tremble un peu, sans tomber */
   const j=b.chez,e=b.e,G=TOUCHES[e.n],r=PF.appui(e,t),v=c.pres(j,G.u+r.avance,(G.v+r.cote)*e.g);
   b.x=v[0];b.y=v[1];b.p=(b.y-j.y)/PLAT;b.z=(G.z+r.h)*c.Tj*j.gr;b.a+=r.cote*dt*30;
   if(j.sort||j.role!=='rond'||c.mode!=='cercle')c.relance(j);else if(t>=e.tf)c.enchaine(j)}
  else if(b.m==='perdu'){ /* il rebondit, roule et s'arrête */
   const j=b.chez,l=hyp(b.vx,b.vy);b.v-=PESE*c.Tj*dt;b.z+=b.v*dt;b.x+=b.vx*dt;b.y+=b.vy*dt;b.a+=(.6+l/c.Tj)*dt*3.4;b.p=(b.y-j.y)/PLAT;
   if(b.z<=0){b.z=0;b.v=b.v<-1.5*c.Tj?-b.v*.50:0;if(b.v){b.vx*=.62;b.vy*=.62}}if(!b.z&&!b.v){const f=Math.exp(-3.2*dt);b.vx*=f;b.vy*=f}
   if(j.sort||j.role!=='rond'||c.mode!=='cercle')c.relance(j)}
  else if(b.m==='pris'){ /* ramassé à la main, puis lâché sur le pied ; ou ramené sous la semelle et remonté du pied */
   const j=b.chez,e=b.e,p=clamp((t-e.t0)/e.d),k=PF.smooth(0,.22,p),S=PF.smooth,u=e.n==='main'?lerp(lerp(e.u,.37,k),.30,S(.42,.74,p)):lerp(lerp(e.u,.37,k),.17,S(.30,.62,p)),v=c.pres(j,u,lerp(e.v,.10*e.g,k)*(e.n==='main'?1-S(.42,.74,p)*.1:1));
   b.a+=(e.n==='main'?0:-hyp(v[0]-b.x,v[1]-b.y)/(.14*c.Tj));b.x=v[0];b.y=v[1];b.p=(b.y-j.y)/PLAT;b.z=e.n==='main'?S(.42,.74,p)*.80*c.Tj*j.gr:0;
   if(j.sort||j.role!=='rond'||c.mode!=='cercle')c.relance(j);else if(p>=1){j.suite=null;b.meme=0;if(e.n==='main')c.lance(j,.25,'pied',1,e.g,PESE);else c.lance(j,.60,'pied',1,e.g);j.suite=null}}
  else if(b.m==='va'){const k=Math.min(1,dt*4),d=hyp(b.px-b.x,b.py-b.y);b.dir=Math.atan2(b.py-b.y,b.px-b.x);b.a+=d*dt*3;b.x=lerp(b.x,b.px,k);b.y=lerp(b.y,b.py,k);b.z=lerp(b.z,0,Math.min(1,dt*7));if(d<.08&&b.z<.05){b.m='sol';b.z=0}}
  else if(b.m==='tombe'){const g=PESE*2*c.Tj;b.v-=g*dt;b.z+=b.v*dt;if(b.z<0){b.z=0;b.v=Math.abs(b.v)*.5;if(b.v<.5*c.Tj){b.v=0;c.pose(0,REPOS)}}b.x=lerp(b.x,0,dt*1.4);b.y=lerp(b.y,REPOS,dt*1.4);b.a+=3*dt}},
};
})();
