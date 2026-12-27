// Vers la fiche du match, la date peinte dans l'herbe s'envole vers le haut.
// L'appli demande donc à la pelouse où est chaque mot, puis la fige sur une
// seule image, sans cette date. On joue les vrais scripts, sur un canevas qui
// note ce qui est écrit.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'../..',f),'utf8');
const CAPITALE=.6719; // la hauteur d'un chiffre de Sofia Sans, pour une lettre de 1

// Un canevas : ce qu'il écrit, où il colle une image, et la dernière échelle.
const canevas=()=>{
 const n={style:{},ecrit:[],colle:[],t:[1,0,0,1,0,0],setAttribute(){},addEventListener(){},removeEventListener(){}};
 const x=new Proxy({font:'',globalAlpha:1,
  fillRect(){},
  measureText(t){const s=+/([\d.]+)px/.exec(this.font)[1];return{width:t.length*s*.4,actualBoundingBoxAscent:s*CAPITALE}},
  fillText(t,X,Y){n.ecrit.push({t,X,Y,h:+/([\d.]+)px/.exec(this.font)[1]*CAPITALE})},
  setTransform(...m){n.t=m},
  drawImage(i,X,Y,W,H){n.colle.push({X,Y,W,H,t:n.t,a:this.globalAlpha,i})}},
  {get:(o,k)=>k in o?o[k]:()=>({addColorStop(){}}),set:(o,k,v)=>(o[k]=v,true)});
 n.getContext=t=>t==='2d'?x:null;
 return n};
const toiles=[];
const element=()=>({style:{},isConnected:true,children:[],replaceChildren(){this.children=[]},append(x){this.children.push(x)},setAttribute(){},addEventListener(){},firstChild:{},lastChild:{style:{}},offsetWidth:40});
const document={hidden:false,currentScript:null,fonts:{add(){}},addEventListener(){},createElement:t=>{if(t!=='canvas')return element();const c=canevas();toiles.push(c);return c}};
const images=[];
const requestAnimationFrame=f=>images.push(f),cancelAnimationFrame=()=>{images.length=0};
const window={};
let temps=1000;
const noms={window,document,devicePixelRatio:1,matchMedia:()=>({matches:false}),console:{warn(...m){throw new Error(m.join(' '))},error(){},log(){}},
 requestAnimationFrame,cancelAnimationFrame,setTimeout:()=>0,clearTimeout(){},performance:{now:()=>temps},FontFace:class{async load(){return this}}};
// Un fichier par balise, comme dans la page : « PF » est posé sur la fenêtre.
for(const f of['socle','trois','terrain','horloge','scene3d','pont'])
 new Function(...Object.keys(noms),'PF',lire(`web/pelouse/${f}.js`))(...Object.values(noms),window.PF);

const hote=element(),etat={scene:'cercle',match:'m',ha:'Dimanche\n14 juin',txt:'20h30',hb:'',trait:1,places:16,joueurs:[],coach:null,kit:{j:['#d71932','#ffffff',0],g:['#ffc21f','#1d2622',0]},marche:false,duree:5400,w:370,h:520,zone:[90,260]};
const pont=window.PFPelouse;
const image=()=>{temps+=16;const l=images.splice(0);l.forEach(f=>f(temps));return l.length};

(async()=>{
 pont.monter(hote,JSON.stringify(etat),e=>{throw new Error(e)});
 for(let i=0;i<5;i++)await Promise.resolve();
 await new Promise(r=>setImmediate(r));
 for(let i=0;i<240;i++)image();
 // Où la date est vraiment peinte : le texte est écrit sur une toile, collée
 // ensuite sur l'herbe.
 const ecran=toiles.find(t=>t.colle.length),texte=toiles.find(t=>t.ecrit.length);
 const colle=ecran.colle.at(-1),[a,,,d,ex,ey]=colle.t;
 assert.equal(colle.a,1,'la date est peinte');
 const vrai=texte.ecrit.slice(-3).map(({t,X,Y,h})=>({mot:t,x:ex+a*(colle.X+X/1024*colle.W),y:ey+d*(colle.Y+(Y-h/2)/1024*colle.H)}));
 const dite=JSON.parse(pont.date(hote));
 assert.deepEqual(dite.map(l=>l.mot),['Dimanche','14 juin','20h30']);
 dite.forEach((l,i)=>{
  assert(Math.abs(l.x-vrai[i].x)<.5&&Math.abs(l.y-vrai[i].y)<.5,`${l.mot} : dit en ${l.x},${l.y}, peint en ${vrai[i].x},${vrai[i].y}`);
  const h=texte.ecrit.at(-3+i).h/1024*colle.H*d;
  assert(Math.abs(l.t*CAPITALE-h)<.5,'la taille des lettres');
 });
 // Figée sans la date : une image, l'herbe nue au milieu, et plus rien ne tourne.
 const avant=ecran.colle.length;
 pont.fige(hote,true,true);
 assert.equal(ecran.colle.length,avant+1,'une seule image');
 assert.equal(ecran.colle.at(-1).a,0,'sans la date');
 assert.equal(image(),0,'plus aucun calcul');
 pont.etat(hote,JSON.stringify({...etat,txt:'21h00'}));
 assert.equal(image(),0,'une nouvelle donnée ne relance pas le mouvement');
 // Au retour : les joueurs repartent, et l'heure changée entre-temps est peinte.
 const libre=ecran.colle.length;
 pont.fige(hote,false,false);
 assert.equal(ecran.colle.length,libre+1,'une image tout de suite');
 assert.equal(ecran.colle.at(-1).a,1,'avec la date : elle ne clignote pas');
 assert(image()>0,'les joueurs jouent');
 for(let i=0;i<120;i++)image();
 assert.equal(ecran.colle.at(-1).a,1,'la date est revenue');
 assert.equal(JSON.parse(pont.date(hote))[2].mot,'21h00');
 // Pas de date peinte (un direct, un message) : rien à faire voyager.
 pont.etat(hote,JSON.stringify({...etat,scene:'vide',ha:'Impossible de\ncharger les matchs.',txt:''}));
 for(let i=0;i<240;i++)image();
 assert.equal(pont.date(hote),null);
 // Le match fini quitte la pelouse, et son score tombe dans « Dernier match » :
 // l'herbe ne le montre plus, même un instant.
 const vu=()=>ecran.colle.filter(c=>c.i===texte).at(-1).a;
 const fini={...etat,scene:'horloge',ha:'Terminé',txt:'2 – 1',sc:[2,1],chrono:5400};
 pont.etat(hote,JSON.stringify(fini));
 for(let i=0;i<240;i++)image();
 assert.equal(vu(),1,'le score est peint');
 pont.etat(hote,JSON.stringify({...etat,match:'suivant',ha:'Dimanche\n21 juin',txt:'15h00'}));
 image();
 assert.equal(vu(),0,'le score est parti avec son match');
 for(let i=0;i<240;i++)image();
 assert.equal(vu(),1,'la date du match suivant est peinte');
 assert.equal(JSON.parse(pont.date(hote))[1].mot,'21 juin');
 console.log('Passage : la date dite est la date peinte, le score s’en va avec son match');
})().catch(e=>{process.exitCode=1;process.stderr.write(String(e&&e.stack||e)+'\n')});
