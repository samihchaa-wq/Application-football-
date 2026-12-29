// Géométrie réelle du profil, sans ouvrir de contexte WebGL.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const window={},document={},matchMedia=()=>({matches:false});
for(const f of ['socle','trois','terrain','horloge','scene3d']){
 const code=fs.readFileSync(path.join(__dirname,'../../web/pelouse',f+'.js'),'utf8');
 new Function('window','document','matchMedia','PF',code)(window,document,matchMedia,window.PF);
}
const PF=window.PF,scene=new window.TROIS.Scene(),dessine=PF.trois.portrait(scene);
const [corps,,tete]=scene.children;
const joueur={peau:'#dba278',cf:0,ch:'#3a2417',ba:0,entier:true};
const formes=new Set();
for(let taille=0;taille<5;taille++){
 for(let corpulence=0;corpulence<5;corpulence++){
  let precedente=0;
  for(let epaules=0;epaules<3;epaules++){
   dessine({...joueur,taille,corpulence,epaules},150);
   const rayons=corps.geometry.attributes.iA;
   const motif=corps.geometry.attributes.iB;
   const torse=Array.from({length:corps.count},(_,i)=>i).find(i=>motif.getZ(i)===4);
   assert(torse!==undefined);
   const haut=rayons.getZ(torse),bas=rayons.getY(torse),crane=tete.geometry.attributes.iA.getZ(0);
   assert(haut>precedente,'les épaules s’élargissent');
   precedente=haut;
   assert(Math.abs(crane-.214*PF.silhouette({taille}).gr)<1e-6);
   assert(Math.abs(bas/crane-.170*(1+(corpulence-2)*.145)/.214)<1e-6);
   formes.add([crane,haut,bas].join('/'));
  }
 }
}
assert.equal(formes.size,75);
assert.deepEqual(PF.silhouette({taille:9,corpulence:-1}),{gr:1,corpulence:0,epaules:0});
dessine({...joueur,entier:false,taille:4},200);
assert(Math.abs(tete.geometry.attributes.iA.getZ(0)-.214)<1e-6,'le gros plan reste cadré');
console.log('75 silhouettes distinctes en pied et taille de portrait fixe');

// Les options à zéro reprennent le modèle d’origine. Chaque autre choix
// doit produire une vraie différence dans les pièces envoyées au rendu.
const portrait=traits=>{
 dessine({...joueur,entier:false,traits},200);
 return JSON.stringify([corps,tete].map(m=>[m.count,...[
  m.instanceMatrix,m.instanceColor,m.geometry.attributes.iA,m.geometry.attributes.iB
 ].map(a=>Array.from(a.array.subarray(0,m.count*a.itemSize)))]));
};
const base=portrait(),dessins=new Set([base]),choix=[];
assert.equal(portrait([0,0,0,0,0,0,0]),base);
assert.equal(portrait([5,-1,1.3,'2',null]),base);
for(let trait=0;trait<7;trait++)for(let i=1;i<5;i++){
 const traits=Array(7).fill(0);traits[trait]=i;
 dessins.add(portrait(traits));choix.push(traits);
}
assert.equal(dessins.size,29);
choix.push([4,3,3,4,4,2,1]);

// Même repère, mêmes volumes pour le ballon, quel que soit le visage.
const source=fs.readFileSync(path.join(__dirname,'../../web/pelouse/scene3d.js'),'utf8');
const code=source.split('/* la pelouse qu')[0];
new Function('window','PF',code+'PF.dessine=(r,c,j,o)=>{R=r;posture(c,j,o);corps(o)};})();')(window,PF);
const ten=PF.tenue('#dc1736','#ffffff',0),rendu={G:{seg(){}},H:{seg(){}}};
let essais=0;
for(const [n,A] of Object.entries(PF.touches))for(const g of [-1,1]){
 const e={n,g,tc:0,tf:A.tient||0,T:A.tour?.55:0,renvoi:true};
 const b={x:A.u,y:A.v*g*.5,z:A.z};
 const volumes=traits=>{
  const pieces=[];
  const o={...joueur,t:0,s:1,x:0,z:0,y:0,d:0,id:1,run:0,piv:0,leve:0,ten,fin:true,
   sh:'#ffcf32',ombre(){},traits:PF.traitsVisage(traits),volume(...args){pieces.push(args)}};
  PF.dessine(rendu,{b,t:0,Tj:1},{d:0,x:0,y:0,role:'rond',ge:[e]},o);
  assert(pieces.length>12&&pieces.flat(2).every(Number.isFinite));
  return pieces;
 };
 const reference=volumes();
 for(const traits of choix){
  assert.deepEqual(volumes(traits),reference,n);
  essais++;
 }
}
console.log('28 options distinctes et',essais,'comparaisons de volumes identiques');

// Vérifier la capacité du dessin même quand toute l’équipe cumule les
// accessoires les plus détaillés, une coiffure et une barbe.
const capacite=nom=>Number(source.match(new RegExp('R[.]'+nom+'=pieces[(]([0-9]+)'))[1]);
for(let cf=0;cf<12;cf++)for(let ba=0;ba<5;ba++){
 let corps=0,tetes=0;
 const r={G:{seg(){corps++}},H:{seg(){tetes++}}};
 const o={...joueur,cf,ba,t:0,s:1,x:0,z:0,y:0,d:0,id:1,run:0,piv:0,leve:0,ten,fin:true,
  sh:'#ffcf32',ombre(){},cap:true,traits:[1,3,3,4,4,2,1]};
 PF.dessine(r,{b:{x:1,y:0,z:0},t:0,Tj:1},{d:0,x:0,y:0,role:'rond',ge:[]},o);
 assert(corps*47<capacite('G')&&tetes*47<capacite('H'));
}
