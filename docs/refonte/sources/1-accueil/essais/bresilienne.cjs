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
 q.x+=2;q.y-=1;
 for(let i=1;i<=9;i++){
  c.t+=T/10;c.volBallon(T/10);
  const u=i/10;
  assert(Math.abs(b.x-PF.lerp(.45,x1,u))<1e-8);
  assert(Math.abs(b.y-y1*u)<1e-8);
  assert(Math.abs(b.z-(PF.lerp(.31,z1,u)+5.2*T*T*u*(1-u)))<1e-8);
 }
 return {T,v:e.sortie,d:e.direction};
}
const court=trajectoire(2,0),long=trajectoire(6,0),cote=trajectoire(1,1.5);
assert(court.T<long.T&&court.v<long.v);
assert(Math.abs(long.d)<.1&&cote.d>1);
