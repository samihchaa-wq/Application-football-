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
