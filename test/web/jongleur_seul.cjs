// « Mon avatar » : le joueur seul, sur le même dessin que l'accueil.
// Il change sans disparaître, sort parfois chercher son ballon, revient
// toujours, et l'accueil retrouve sa pelouse après.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'../..',f),'utf8');
const x=()=>new Proxy({},{get:(o,k)=>k in o?o[k]:k==='measureText'?()=>({width:40,actualBoundingBoxAscent:20}):()=>({addColorStop(){}}),set:(o,k,v)=>(o[k]=v,true)});
const toile=()=>{const c=x();return{style:{},setAttribute(){},addEventListener(){},removeEventListener(){},getContext:t=>t==='2d'?c:null}};
const element=()=>({style:{},isConnected:true,replaceChildren(){},append(){},setAttribute(){},addEventListener(){},firstChild:{},lastChild:{style:{}},offsetWidth:40});
const document={hidden:false,currentScript:null,fonts:{add(){}},addEventListener(){},createElement:t=>t==='canvas'?toile():element()},window={};
const noms={window,document,devicePixelRatio:3,matchMedia:()=>({matches:false}),console:{warn(...m){throw new Error(m.join(' '))},error(){},log(){}},requestAnimationFrame(){},cancelAnimationFrame(){},setTimeout:()=>0,clearTimeout(){},performance:{now:()=>1000},FontFace:class{async load(){return this}}};
for(const f of['socle','trois','terrain','horloge','scene3d','pont'])new Function(...Object.keys(noms),'PF',lire(`web/pelouse/${f}.js`))(...Object.values(noms),window.PF);
const PF=window.PF,P=window.PFPelouse;let c;const m=PF.trois.monter;PF.trois.monter=q=>{c=q;return m(q)};
const attend=async()=>{for(let i=0;i<4;i++)await new Promise(r=>setImmediate(r))},panne=m=>{throw new Error(m)};
const kit={j:['#d71932','#ffffff',0],g:['#ffc21f','#1d2622',0]},J=(id,niv,o)=>({id,nom:'',peau:'#dba278',ch:'#3a2417',cf:0,ba:0,taille:2,corpulence:2,epaules:1,niv,gb:false,att:false,toi:false,...o});
const accueil=n=>JSON.stringify({scene:'cercle',match:'m',ha:'Jeudi\n7 janvier',txt:'20h30',hb:'',trait:1,places:16,joueurs:Array.from({length:n},(_,i)=>J('a'+i,1)),kit,duree:5400,w:390,h:420,zone:[60,350]});
const solo=(niv,o)=>JSON.stringify({scene:'cercle',solo:1,match:'',ha:'',txt:'',hb:'',trait:0,places:1,joueurs:[J('moi',niv,{toi:true,...o})],kit,duree:5400,w:370,h:240,zone:[0,240]});
(async()=>{
 const A=element(),B=element();
 P.monter(A,accueil(3),panne);await attend();assert.equal(c.j.length,3);
 P.monter(B,solo(0),panne);await attend();
 const moi=c.moi;assert(moi&&c.j.length===1,'il est seul');
 const ou=()=>c.S(moi.x,moi.y)[0];assert(Math.abs(ou()-185)<20,'déjà au milieu');
 let sorties=0,dehors=0,pire=0,perdus=0,mode='';
 for(let i=0;i<60*600;i++){c.step(1/60);const o=ou()<0||ou()>370;if(o){if(!dehors)sorties++;pire=Math.max(pire,++dehors)}else dehors=0;if(c.b.m==='perdu'&&mode!=='perdu')perdus++;mode=c.b.m}
 assert(perdus>20,'au départ, il perd le ballon');assert(sorties>0,'il sort parfois le chercher');assert(pire<60*8,`il revient toujours : ${pire/60} s`);
 for(const niv of[1,2,3,4])for(const taille of[0,4]){
  P.etat(B,solo(niv,{taille}));assert.equal(c.moi,moi,'le même joueur, sans sortir ni revenir');assert.equal(moi.niv,niv);
  for(let i=0;i<60*15;i++)c.step(1/60);
  for(let i=0;i<60*120;i++){c.step(1/60);assert.notEqual(c.b.m,'perdu');const[X,Y]=c.S(c.b.x,c.b.y,c.b.z);assert(X>0&&X<370&&Y>0&&Y<240,`ballon dans le cadre : ${niv} ${X} ${Y}`)}}
 // l'accueil change pendant qu'il attend, puis reprend sa pelouse
 P.etat(A,accueil(4));assert.equal(c.moi,moi,'l\'accueil ne dérange pas');
 P.fin(B);await attend();assert.equal(c.W,390);assert.equal(c.j.length,4,'l\'accueil revient, à jour');assert(c.vue===PF.terrain.vue);
 // l'accueil fermé pendant l'attente ne revient pas
 P.monter(B,solo(0),panne);await attend();P.fin(A);const seul=c;P.fin(B);await attend();assert.equal(c,seul);
 console.log('Il jongle seul, sort, revient, et rend la pelouse à l\'accueil');
})().catch(e=>{process.exitCode=1;process.stderr.write(String(e&&e.stack||e)+'\n')});
