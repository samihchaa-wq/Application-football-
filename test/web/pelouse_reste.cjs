// Deux choses vues sur un vrai téléphone, le 28 décembre 2026.
// 1. Avant l'ouverture, le traceur avançait à vue d'œil, puis repartait de zéro
//    à chaque minute. Il avance avec la vraie heure, pour finir quand la convocation part.
// 2. Un ralenti au démarrage de l'appli allégeait le dessin, et il restait flou
//    ensuite. Il redevient net dès que l'appareil suit.
// On joue les vrais scripts ; les images arrivent au rythme voulu.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'../..',f),'utf8');

function appareil(){
 const x=()=>new Proxy({},{get:(o,k)=>k in o?o[k]:k==='measureText'?()=>({width:40,actualBoundingBoxAscent:20}):()=>({addColorStop(){}}),set:(o,k,v)=>(o[k]=v,true)});
 const toile=()=>{const c=x();return{style:{},setAttribute(){},addEventListener(){},removeEventListener(){},getContext:t=>t==='2d'?c:null}};
 const element=()=>({style:{},isConnected:true,replaceChildren(){},append(){},setAttribute(){},addEventListener(){},firstChild:{},lastChild:{style:{}},offsetWidth:40});
 const document={hidden:false,currentScript:null,fonts:{add(){}},addEventListener(){},createElement:t=>t==='canvas'?toile():element()};
 let images=[],temps=1000;const window={};
 const noms={window,document,devicePixelRatio:3,matchMedia:()=>({matches:false}),console:{warn(...m){throw new Error(m.join(' '))},error(){},log(){}},
  requestAnimationFrame:f=>images.push(f),cancelAnimationFrame:()=>{images=[]},setTimeout:()=>0,clearTimeout(){},performance:{now:()=>temps},FontFace:class{async load(){return this}}};
 for(const f of['socle','trois','terrain','horloge','scene3d','pont'])
  new Function(...Object.keys(noms),'PF',lire(`web/pelouse/${f}.js`))(...Object.values(noms),window.PF);
 const PF=window.PF,hote=element(),a={PF};
 const monter=PF.trois.monter;PF.trois.monter=c=>{a.c=c;return monter(c)};
 // rythme : la durée d'une image, fixe ou selon la finesse du dessin
 a.joue=(secondes,rythme=17,vu)=>{for(const fin=temps+secondes*1000;temps<fin;){temps+=typeof rythme==='function'?rythme(PF.trois.niveau):rythme;const l=images;images=[];l.forEach(f=>f(temps));if(vu)vu(a.c)}};
 a.etat=e=>window.PFPelouse.etat(hote,JSON.stringify(e));
 a.ouvre=async e=>{window.PFPelouse.monter(hote,JSON.stringify(e),m=>{throw new Error(m)});await new Promise(r=>setImmediate(r));await new Promise(r=>setImmediate(r))};
 return a}

const kit={j:['#d71932','#ffffff',0],g:['#ffc21f','#1d2622',0]};
const avant={scene:'vide',trace:.35,match:'m',ha:'Jeudi\n7 janvier',txt:'20h30',hb:'',trait:1,places:16,joueurs:[],coach:null,kit,marche:false,duree:5400,w:370,h:520,zone:[90,260]};

(async()=>{
 // --- le traceur ---
 let a=appareil();await a.ouvre(avant);a.joue(12);
 assert(Math.abs(a.c.arc-.35)<.001,`il se place où en est la semaine : ${a.c.arc}`);
 a.joue(60);assert(Math.abs(a.c.arc-.35)<.001,`il ne prend pas d'avance sur l'heure : ${a.c.arc}`);
 let bas=1;const suit=c=>{bas=Math.min(bas,c.arc)};
 for(let i=1;i<=5;i++){a.etat({...avant,trace:.35+i/10080});a.joue(60,17,suit)}
 assert(bas>.349,`il ne repart pas de zéro à la minute suivante : ${bas}`);
 assert(Math.abs(a.c.arc-(.35+5/10080))<.001,'il suit la vraie heure');
 // la dernière heure, puis la convocation part : il ferme le cercle et s'en va, sans rien recommencer
 for(const h of[60,30,1])a.etat({...avant,trace:1-h/10080}),a.joue(12);
 assert(a.c.arc>.999,`le cercle est presque fermé : ${a.c.arc}`);bas=1;
 a.etat({...avant,scene:'cercle',trace:undefined});a.joue(1,17,suit);assert.equal(a.c.arc,1,'fermé quand la convocation part');assert(bas>.999,'sans repartir de zéro');
 a.joue(12);assert(!a.c.traceur,'il a quitté le terrain');
 a=appareil();await a.ouvre(avant);a.joue(12);
 // un autre match, dont l'ouverture est plus loin : là, le cercle se retrace
 a.etat({...avant,match:'n',trace:.1});a.joue(12);assert(Math.abs(a.c.arc-.1)<.001,'un autre match : il se retrace');

 // --- la netteté ---
 const cercle={...avant,scene:'cercle',trace:undefined},niv=()=>a.PF.trois.niveau;
 a=appareil();await a.ouvre(cercle);a.joue(6,70);a.joue(12);
 assert.equal(niv(),0,'net après un démarrage lent');
 a=appareil();await a.ouvre(cercle);a.joue(20);a.joue(8,n=>[60,48,38,30][n]);assert(niv()>0,'un appareil qui peine est allégé');
 a.joue(20);assert.equal(niv(),0,'net quand il ne peine plus');
 // un appareil toujours trop lent en grand : allégé, sans aller et retour sans fin
 a=appareil();await a.ouvre(cercle);let n=0,change=0;a.joue(120,n=>[60,34,22,18][n],()=>{if(niv()!==n){n=niv();change++}});
 assert(niv()>0,'il reste allégé');assert(change<=6,`sans hésiter sans fin : ${change}`);
 // l'économie d'énergie limite à 30 images par seconde : alléger ne change rien, donc on reste net
 a=appareil();await a.ouvre(cercle);a.joue(30,33);assert.equal(niv(),0,'net en économie d\'énergie');
 // Un changement dans Profil se voit sans faire sortir et revenir le joueur.
 const joueur={id:'a',nom:'A',peau:'#dba278',ch:'#3a2417',cf:0,ba:0,niv:3,taille:0,corpulence:4,epaules:1};
 a.etat({...cercle,joueurs:[joueur]});a.joue(5);
 const j=a.c.j.find(q=>q.pid==='a');
 assert.deepEqual([j.gr,j.corpulence,j.epaules,j.niv],[.87,2,0,3]);
 a.etat({...cercle,joueurs:[{...joueur,taille:4,corpulence:0,epaules:2,traits:[3,2,1,0,1,2,3]}]});
 assert.equal(j,a.c.j.find(q=>q.pid==='a'));
 assert.deepEqual([j.gr,j.corpulence,j.epaules,j.niv],[1.065,-2,1,3]);
 assert.deepEqual(j.traits,[3,2,1,0,1,2,3]);
 a.etat({...cercle,joueurs:[{...joueur,taille:2}]});
 assert.equal(j.traits,undefined);
 assert.equal(j.gr,.96+((7*31+97)>>>5)%9*.01);
 a.joue(3);
 console.log('Le traceur suit la semaine ; le dessin redevient net');
})().catch(e=>{process.exitCode=1;process.stderr.write(String(e&&e.stack||e)+'\n')});
