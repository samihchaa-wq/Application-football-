// Le scénario joue les mêmes passes aux trois cadences d'affichage.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const source=fs.readFileSync(path.join(__dirname,'..','terrain.js'),'utf8');
function jouer(hz,n,varie){
 const PF={lerp:(x,y,t)=>x+(y-x)*t,clamp:(x,a=0,b=1)=>Math.max(a,Math.min(x,b)),
  smooth(a,b,x){const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)}};
 let seed=127;
 const hasard=Object.create(Math);
 hasard.random=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/2**32);
 new Function('PF','Math',source)(PF,hasard);
 class Ressort{constructor(x){this.x=this.t=x}step(){return this.x=this.t}}
 const c=Object.assign(PF.terrain,{mode:'cercle',j:[],file:[],places:[],k:0,t:0,evt:[],kit:{},
  b:{x:0,y:0,z:0,a:0,m:'sol',vu:1,hist:[]},balle:1,arc:1,arcT:1,traitS:new Ressort(1),
  V:{pxm:{x:1,t:1}},txt:{n:['','',''],a:'',ha:'',hb:'',p:0},mesure(){},anime3(){}});
 // Les joueurs ont besoin d'un ressort de taille, y compris sans rendu.
 c.rond(n);c.Tj=c.taille();c.tjS=new Ressort(c.Tj);
 for(const p of c.ordre){
  const [x,y]=c.xy(p);
  const j={x,y,d:Math.atan2(-y,-x),s:new Ressort(1),vx:0,vy:0,w:0,arr:1,gr:varie?(p.i%2?.87:1.065):1,
   niv:4,cote:1,ge:[],ph:p.i};
  c.j.push(j);c.prend(j,p);
 }
 c.moi=c.j[0];c.moi.toi=true;PF.still=true;c.faceLocale();PF.still=false;
 for(const j of c.j){[j.x,j.y]=c.xy(j.p);j.d=Math.atan2(-j.y,-j.x)}
 const bilan=[];
 let ancrages=0,appels=0,offres=0;
 for(let i=0;i<36*hz;i++){
  c.step(1/hz);
  const b=c.b,j=b.vers;
  assert([b.x,b.y,b.z,...c.j.flatMap(q=>[q.x,q.y,q.d])].every(Number.isFinite));
  assert(b.z>=0&&Math.sin(c.moi.d)>0);
  for(const q of c.j){
   const offre=q.offre;
   if(!offre)continue;
   assert(q!==b.vers&&q!==b.chez&&q.p===offre.p);
   const p=(c.t-offre.t)/offre.duree;
   if(p>.93&&p<1.10&&!offre.verifie){
    assert(Math.hypot(q.x-offre.x,q.y-offre.y)<.003*c.Tj);
    assert(q.pieds.p.every(pied=>!pied.h));
    if(Math.hypot(q.x-offre.x0,(q.y-offre.y0)*2)>.085*c.Tj)offres++;
    offre.verifie=true;
   }
   if(p>.06&&p<.87)assert(q.pieds.p.some(pied=>!(pied.h>.003)));
  }
  if(j&&j.appel?.entree){
   const a=j.appel,u=(c.t-a.t)/a.duree;
   if(!a.vu){
    a.vu=true;appels++;
    assert(a.cadence>0&&a.cadence<=.772+1e-8);
    assert(a.attente>=0&&Math.abs(a.attente+.73*a.cadence-.73*a.duree)<1e-8);
    if(a.duree>1)assert(a.attente>.16);
   }
   if(u>.75&&u<.98){
    assert(Math.hypot(j.x-a.x,j.y-a.y)<1e-6);
    const pied=j.pieds.p[a.g>0?0:1];
    assert(pied.h<1e-6);
    a.ancre??=[pied.x,pied.y];
    assert.deepEqual([pied.x,pied.y],a.ancre);
    ancrages++;
   }
  }
  if((i+1)%hz===0)bilan.push([b.e?.n,b.x,b.y,b.z,c.moi.d,appels,offres,
   ...c.j.flatMap(q=>[q.x,q.y,q.d])]);
 }
 assert(ancrages>hz&&appels>=4);
 assert(n===2?offres===0:offres>0);
 return bilan;
}
for(const varie of [false,true])for(const n of [2,6,12,22]){
 const reference=jouer(120,n,varie);
 for(const hz of [30,60])assert.deepEqual(jouer(hz,n,varie),reference);
}
console.log('Démarquages, approches et appuis fixes vérifiés à 30, 60 et 120 Hz dans quatre groupes.');
