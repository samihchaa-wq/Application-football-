// Exécuter avec Node depuis n'importe quel dossier. Aucun navigateur nécessaire.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'..',f),'utf8');
const PF={lerp:(x,y,t)=>x+(y-x)*t,clamp:(x,a=0,b=1)=>Math.max(a,Math.min(x,b)),
 smooth(a,b,x){const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)}};
let seed=411;
const hasard=Object.create(Math);
hasard.random=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/2**32);
new Function('PF','Math',lire('terrain.js'))(PF,hasard);
const c=PF.terrain,proche=(a,b)=>assert(Math.abs(a-b)<1e-7);
function groupe(n){
 Object.assign(c,{places:[],mode:'cercle',j:[],file:[],moi:null,mes:0});
 c.rond(n);
 for(const p of c.ordre){
  const j={id:p.i,toi:false};
  c.j.push(j);c.prend(j,p);
 }
}
let vues=0;
for(const n of [1,2,3,4,5,8,10,12,16,22,30])for(let i=0;i<n;i++){
 groupe(n);
 const places=c.places.map(p=>p.q.id),ordre=c.ordre.slice();
 const j=c.moi=c.j[i];j.toi=true;
 c.faceLocale();c.faceLocale();
 [j.x,j.y]=c.xy(j.p);
 proche(j.x,0);assert(j.y<0);
 assert.deepEqual(c.places.map(p=>p.q.id),places);
 assert(c.ordre.every((p,k)=>p===ordre[k]));
 for(const p of c.places){
  const a=p.a-j.p.a,b=(p.i-j.p.i)*2*Math.PI/n;
  proche(Math.sin(a),Math.sin(b));proche(Math.cos(a),Math.cos(b));
 }
 for(let k=-64;k<=64;k++){
  const d=c.deFace(j,k/10);assert(Math.sin(d)>.5);
  proche(c.deFace({y:j.y,role:'rond'},k/10),k/10);
 }
 vues++;
}
groupe(12);
const initial=c.places.map(p=>p.a),m=c.moi={toi:true,att:true,role:'file'};
c.file.push(m);c.j.push(m);
c.faceLocale();assert.deepEqual(c.places.map(p=>p.ta),initial);
const partant=c.j[1];partant.p.q=null;partant.p=null;partant.sort=true;
m.att=false;c.entre();assert.equal(m.role,'rond');
c.j[0].arr=1;c.faceLocale();
proche(m.p.ta,-Math.PI/2);
for(const p of c.places){
 proche(Math.cos(p.a),Math.cos(initial[p.i]));
 proche(Math.sin(p.a),Math.sin(initial[p.i]));
 assert(Math.abs(p.ta-p.a)<=Math.PI+1e-8);
}
c.rond(18);c.faceLocale();proche(m.p.ta,-Math.PI/2);
console.log(vues,'vues locales, liste d’attente, promotion et changement de capacité');
// Un changement de point de vue diamétral ne sépare pas les voisins.
for(const n of [2,6,12,16,30]){
 groupe(n);c.j[0].arr=1;
 const moi=c.moi=c.places[0].q;moi.toi=true;c.faceLocale();
 for(const p of c.places)p.a=p.ta;
 moi.toi=false;c.moi=c.places[n/2].q;c.moi.toi=true;c.faceLocale();
 for(const p of c.places)proche(p.ta-p.a,c.moi.p.ta-c.moi.p.a);
}
