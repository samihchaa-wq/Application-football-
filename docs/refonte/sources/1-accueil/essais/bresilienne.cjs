// Exécuter avec Node depuis n'importe quel dossier. Aucun navigateur nécessaire.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'..',f),'utf8');
const PF={lerp:(x,y,t)=>x+(y-x)*t,clamp:(x,a=0,b=1)=>Math.max(a,Math.min(x,b)),
 smooth(a,b,x){const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)}};
let seed=411;
const hasard=Object.create(Math);
hasard.random=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/2**32);
new Function('PF','Math',lire('terrain.js'))(PF,hasard);
const c=PF.terrain,types=['reception','place','renvoi'],vus=types.map(()=>new Set());
// La règle de Samih, mot pour mot dans docs/refonte/ETAT.md. Du pied seulement
// aux deux premiers niveaux, puis la tête et la cuisse, puis le talon et
// l'épaule. Le reste, qu'il ne cite pas ou réserve au dernier niveau (« poser
// sur la nuque, ce que tu veux »), attend 100 jours.
const REGLE=[
 ['pied','interieur','exterieur','croise','suspension','droit','gauche','pichenette','volee','aveugle','foulard','pivot'],
 [],
 ['tete','teteSautee','cuisse'],
 ['talon','talonSaute','pigeon','epaule','opposee']
];
const permis=(g,niv)=>{const i=REGLE.findIndex(p=>p.includes(g));return niv>=(i<0?4:i)};
for(const [niv,N] of PF.niveaux.entries())
 assert.deepEqual(N.g.filter(g=>!permis(g,niv)),[],'niveau '+(niv+1)+' : gestes trop tôt');
for(const [niv,N] of PF.niveaux.entries()){
 const j={niv},tailles=new Set();
 for(let i=0;i<5000;i++){
  const gestes=[c.accueil(j),...j.suite];
  tailles.add(gestes.length);
  gestes.forEach((g,k)=>{
   const indice=k===gestes.length-1?2:k===0?0:1;
   assert(N[types[indice]].includes(g)&&PF.touches[g],g);
   vus[indice].add(g);
  });
 }
 assert.deepEqual([...tailles].sort(),Array.from({length:niv+1},(_,i)=>i+1));
}
assert.deepEqual(vus.map(x=>x.size),[11,17,17]);
const j=PF.niveaux.map((N,niv)=>({x:niv*4,y:0,d:0,gr:1,cote:1,ge:[],role:'rond',arr:1,niv}));
Object.assign(c,{j,t:1,Tj:2,mode:'cercle',balle:true,b:{m:'sol',x:0,y:0,z:0,vu:1,a:0,hist:[]}});
let passes=0,total=0;
for(let i=0;i<60000;i++){
 const b=c.b,acteur=b.vers||b.chez;
 if(acteur)acteur.d=acteur.ver??acteur.d;
 c.t+=1/60;c.volBallon(1/60);
 assert([b.x,b.y,b.z].every(Number.isFinite)&&b.z>=0);
 if(b.m==='air'&&b.t===0){
  if(!b.meme){if(acteur){assert(total+1<=acteur.niv+1);passes++}total=0}
  else total++;
  if(PF.touches[b.e.n].arriere)assert.equal(b.vers.ver,b.vers.d);
 }
}
assert(passes>200);
console.log('25 000 séquences, 45 gestes,',passes,'passes simulées');

// Seul, il jongle sans s'arrêter et montre tout ce que son niveau a de
// nouveau. Le ballon ne tombe qu'au départ.
const perd=c.perd;
for(const niv of PF.niveaux.keys()){
 const seul={x:0,y:0,d:0,gr:1,cote:1,ge:[],role:'rond',arr:1,niv},joues=new Set();
 let pertes=0;
 const sol=()=>Object.assign(c.b,{m:'sol',x:0,y:0,z:0,vers:null,chez:null,e:null});
 Object.assign(c,{j:[seul],perd(){pertes++;seul.serie=0;sol()}});sol();
 for(let i=0;i<60000;i++){
  seul.d=seul.ver??seul.d;c.t+=1/60;c.volBallon(1/60);
  assert([c.b.x,c.b.y,c.b.z].every(Number.isFinite));
  if(c.b.m==='air'&&c.b.t===0)joues.add(c.b.e.n);
 }
 assert.deepEqual([...joues].filter(g=>!permis(g,niv)),[],'seul, niveau '+(niv+1)+' : gestes trop tôt');
 const promis=[[],[],['tete','cuisse'],['talon','epaule'],['nuque','tour']].slice(0,niv+1).flat();
 assert.deepEqual(promis.filter(g=>!joues.has(g)),[],'seul, niveau '+(niv+1)+' : gestes jamais montrés');
 assert.equal(pertes>0,niv===0,'seul, niveau '+(niv+1)+' : '+pertes+' pertes');
}
c.perd=perd;

// Comparer trois passes à hauteur de pied identique. Un déplacement du
// receveur après le départ ne doit pas dévier le ballon en vol.
function trajectoire(x,y){
 const acteur={...j[0],x:0,y:0,d:0,ge:[]};
 const q={...j[1],x,y,d:Math.atan2(-y*2,-x),suite:['pied'],ge:[]};
 const e={n:'pied',tc:0,tf:0};
 const b=c.b={x:.45,y:0,z:.31,a:0,vu:1,m:'air',chez:acteur,e,hist:[]};
 c.j=[acteur,q];c.Tj=1;c.t=0;
 c.lance(q,1,'pied');
 const {T,x1,y1,z1}=b;
 const frein=.032*Math.hypot(x1-.45,y1);
 let couvert=0,pas=Infinity;
 q.x+=2;q.y-=1;
 for(let i=1;i<=9;i++){
  c.t+=T/10;c.volBallon(T/10);
  const u=i/10;
  const f=Math.min(.169,frein),part=Math.expm1(-f*u)/Math.expm1(-f);
  assert(Math.abs(b.x-PF.lerp(.45,x1,part))<1e-8);
  assert(Math.abs(b.y-y1*part)<1e-8);
  const actuel=Math.hypot(b.x-.45,b.y);
  assert(actuel>couvert&&actuel-couvert<pas);
  pas=actuel-couvert;couvert=actuel;
  assert(Math.abs(b.z-(PF.lerp(.31,z1,u)+5.2*T*T*u*(1-u)))<1e-8);
 }
 return {T,v:e.sortie,d:e.direction};
}
const court=trajectoire(2,0),long=trajectoire(6,0),cote=trajectoire(1,1.5);
assert(court.T<long.T&&court.v<long.v);
assert(Math.abs(long.d)<.1&&cote.d>1);

// Renvois en cloche. La durée dépend des partenaires, la gravité reste
// la même. En présence d'un obstacle, le dégagement est prioritaire.
function echange(distance,depart,arrivee,local=false){
 const acteur={...j[0],x:0,y:0,d:0,ge:[],suite:[]};
 const q={...j[1],x:distance,y:0,d:Math.PI,suite:['pied'],ge:[]};
 const a=PF.touches[depart],b=c.b={x:a.u,y:a.v*.5,z:a.z,a:0,vu:1,m:'air',
  chez:acteur,e:{n:depart,g:1,tc:0,tf:0},hist:[]};
 c.j=[acteur,q];c.Tj=1;c.t=0;
 c.lance(local?acteur:q,.55,arrivee,local?1:0);
 assert.equal(b.g,10.4);
 const sommet=b.z0+b.vz**2/(2*b.g);
 assert(b.vz>0&&b.vz-b.g*b.T<0);
 assert(Math.abs(b.z0+b.vz*b.T-.5*b.g*b.T**2-b.z1)<1e-8);
 return {T:b.T,sommet};
}
const proche=echange(1.6,'pied','pied'),milieu=echange(3.2,'pied','pied'),loin=echange(6,'pied','pied');
assert(proche.T>=.6&&proche.T<=.9);
assert(milieu.T>=.9&&milieu.T<=1.3);
assert(loin.T>=1.2&&loin.T<=1.6);
assert(proche.sommet<milieu.sommet&&milieu.sommet<loin.sommet);
assert(echange(2.5,'volee','pied').T>=.9);
assert(echange(1.6,'talon','pied').sommet>=2.04-1e-8);
assert.equal(echange(0,'tour','pied',true).T,.55);
for(const geste of ['bicyclette','scorpion','ciseau','pivot','talonSaute']){
 for(const distance of [1.6,3.2,6]){
  const vol=echange(distance,geste,'poitrine');
  assert(vol.T>=.8&&vol.T<=1.2,geste);
 }
}
console.log('Passes courtes, moyennes et longues, dégagement du talon et rythme des tours vérifiés');

// L'effet s'inverse avec le pied. Il est perpendiculaire au trajet
// dans le plan du terrain et disparaît au point de réception prévu.
function deviation(g,n){
 const a=PF.touches[n],acteur={...j[0],x:0,y:0,d:0,ge:[],suite:[]};
 const q={...j[1],x:4,y:1.04,d:Math.PI,suite:['pied'],ge:[]};
 const b=c.b={x:a.u,y:a.v*g*.5,z:a.z,a:0,vu:1,m:'air',
  chez:acteur,e:{n,g,tc:0,tf:0},hist:[]};
 c.j=[acteur,q];c.Tj=1;c.t=0;
 c.lance(q,1,'pied');
 const {x0,y0,x1,y1,T,effet}=b;
 const dx=x1-x0,dy=2*(y1-y0);
 const touche=c.touche;
 let arrive=0;
 c.touche=qui=>{assert.equal(qui,q);arrive++};
 try{
  for(const u of [.25,.5,.75,1]){
   c.t+=T/4;c.volBallon(T/4);
   const d=Math.min(.169,.032*Math.hypot(dx,dy*.5));
   const part=Math.expm1(-d*u)/Math.expm1(-d);
   const x=b.x-PF.lerp(x0,x1,part),y=2*(b.y-PF.lerp(y0,y1,part));
   assert(Math.abs(x*dx+y*dy)<1e-8);
   assert(Math.abs(Math.hypot(x,y)-4*u*(1-u)*Math.abs(effet))<1e-8);
  }
  assert.equal(arrive,1);assert.equal(b.z,b.z1);
 }finally{c.touche=touche}
 return effet;
}
assert(deviation(1,'exterieur')>0&&deviation(-1,'exterieur')<0);
assert(deviation(1,'foulard')<0&&deviation(-1,'pivot')<0);
assert.equal(deviation(1,'pied'),0);
console.log('Effet des deux pieds, montée et retour au point visé vérifiés');

// De trois quarts, des deux côtés, le pied du ciseau doit rester
// lisible en dehors de la silhouette de la tête.
for(const d of [-.57,.57,Math.PI-.57,Math.PI+.57]){
 const a={...j[1],x:0,y:0,d,ver:d,ge:[],suite:['pied'],serie:0};
 c.j=[a];c.t=0;
 const b=c.b={x:.4,y:.03,z:.45,m:'air',chez:a,e:{n:'pied',g:1},hist:[]};
 c.lance(a,.65,'ciseau',1,Math.sign(Math.cos(d)*Math.sin(d)));
 assert(Math.abs(b.x1)>.35);
}


// Tirages en jeu libre. Une figure est un blocage, un tour, un
// retour derrière la jambe ou une acrobatie du répertoire avancé.
{
 const essai=Object.create(PF.terrain),N=20000;
 essai.rythme=null;
 const groupe=Array.from({length:6},(_,i)=>({niv:4,num:i+1,cote:i%2?1:-1}));
 const spectaculaire=n=>{
  const g=PF.touches[n];
  return g.tient||g.tour||g.arriere||['pivot','foulard','bicyclette','ciseau'].includes(n);
 };
 let simple=0,longue=0,poses=0,identiques=0,acro=0;
 let repos=false,dernier='',derniereAcrobatie=-10;
 for(let i=0;i<N;i++){
  const j=groupe[i%groupe.length],bloc=[essai.accueil(j),...j.suite],fin=bloc.at(-1);
  const figures=bloc.filter(spectaculaire);
  assert(figures.length<=1);
  assert(!(repos&&figures.length));
  repos=!!figures.length;
  if(bloc.length===1)simple++;
  if(bloc.length===5)longue++;
  if(bloc.some(n=>PF.touches[n].tient))poses++;
  if(['ciseau','bicyclette','scorpion'].includes(fin)){
   assert(i-derniereAcrobatie>4);
   derniereAcrobatie=i;acro++;
  }
  if(fin===dernier)identiques++;
  dernier=fin;
 }
 assert(simple/N>.19&&simple/N<.35);
 assert(longue/N>.01&&longue/N<.085);
 assert(poses/N>.03&&poses/N<.13);
 assert(acro/N>.012&&acro/N<.065);
 assert(identiques/N<.10);
 console.log('Niveau 5 sur',N,'possessions',{simple,longue,poses,acro,identiques});
}
