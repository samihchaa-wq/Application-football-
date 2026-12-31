// Un faux appareil pour rejouer la vraie pelouse de l'accueil, sans navigateur :
// les scripts que l'appli livre, une horloge qu'on avance à la main, un canevas
// qui note ce qu'on y écrit, et pas de 3D (les joueurs sont des silhouettes,
// avec les mêmes mouvements).
const fs=require('node:fs'),path=require('node:path');
const RACINE=path.join(__dirname,'../..');
const SCRIPTS=['pelouse/trois','avatars/equipe','pelouse/socle','pelouse/terrain','pelouse/horloge','pelouse/scene3d','pelouse/pont'];
const CAPITALE=.6719; // la hauteur d'un chiffre de Sofia Sans, pour une lettre de 1
const kit={j:['#d71932','#ffffff',0],g:['#ffc21f','#1d2622',0]};
const souffle=()=>new Promise(r=>setImmediate(r));

// Un canevas : ce qu'il écrit, où il colle une image, et la dernière échelle.
function canevas(){
 const n={style:{},ecrit:[],colle:[],t:[1,0,0,1,0,0],setAttribute(){},addEventListener(){},removeEventListener(){}};
 const taille=x=>+/([\d.]+)px/.exec(x.font||'10px')[1];
 const x=new Proxy({font:'',globalAlpha:1,
  measureText(t){return{width:t.length*taille(this)*.4,actualBoundingBoxAscent:taille(this)*CAPITALE}},
  fillText(t,X,Y){n.ecrit.push({t,X,Y,h:taille(this)*CAPITALE})},
  setTransform(...m){n.t=m},
  drawImage(i,X,Y,W,H){n.colle.push({X,Y,W,H,t:n.t,a:this.globalAlpha,i})}},
  {get:(o,k)=>k in o?o[k]:()=>({addColorStop(){}}),set:(o,k,v)=>(o[k]=v,true)});
 n.getContext=t=>t==='2d'?x:null;
 return n}

// finesse : les pixels de l'écran par point ; calme : « moins d'animations ».
function appareil({finesse=1,calme=false}={}){
 const window={},toiles=[],a={toiles};let images=[],temps=1000;
 const element=()=>({style:{},isConnected:true,children:[],replaceChildren(){this.children=[]},append(x){this.children.push(x)},setAttribute(){},addEventListener(){},firstChild:{},lastChild:{style:{}},offsetWidth:40});
 const execute=f=>{document.currentScript={src:`essai/${f}.js`};
  // Dans la page, ce qui est posé sur la fenêtre se lit partout.
  new Function(...Object.keys(noms),'PF','PFEquipe',fs.readFileSync(path.join(RACINE,'web',f+'.js'),'utf8'))(...Object.values(noms),window.PF,window.PFEquipe);document.currentScript=null};
 const document={hidden:false,currentScript:null,fonts:{add(){}},addEventListener(){},
  // L'aide qui calcule à part n'existe pas ici : la page lit le même fichier.
  head:{append(s){execute('avatars/'+path.basename(s.src.split('?')[0],'.js'));setImmediate(()=>s.onload())}},
  createElement(t){if(t!=='canvas')return element();const c=canevas();toiles.push(c);return c}};
 const noms={window,document,devicePixelRatio:finesse,matchMedia:()=>({matches:calme}),
  console:{warn(...m){throw new Error(m.join(' '))},error(){},log(){}},
  requestAnimationFrame:f=>images.push(f),cancelAnimationFrame(){images=[]},setTimeout:()=>0,clearTimeout(){},
  performance:{now:()=>temps},FontFace:class{async load(){return this}},
  fetch:async f=>({ok:true,arrayBuffer:async()=>{const o=fs.readFileSync(path.join(RACINE,'web/avatars',path.basename(f.split('?')[0])));return o.buffer.slice(o.byteOffset,o.byteOffset+o.byteLength)}})};
 SCRIPTS.forEach(execute);
 const PF=window.PF,monter=PF.trois.monter;
 Object.assign(a,{PF,PFEquipe:window.PFEquipe,pont:window.PFPelouse,hote:element()});
 PF.trois.monter=c=>{a.c=c;return monter(c)};
 // Une image de plus. Rend combien de calculs attendaient.
 a.image=(ms=16)=>{temps+=ms;const l=images;images=[];l.forEach(f=>f(temps));return l.length};
 // rythme : la durée d'une image, fixe ou selon la finesse du dessin.
 a.joue=(secondes,rythme=17,vu)=>{for(const fin=temps+secondes*1000;temps<fin;){a.image(typeof rythme==='function'?rythme(PF.trois.niveau):rythme);if(vu)vu(a.c)}};
 a.etat=e=>a.pont.etat(a.hote,JSON.stringify(e));
 // Les gestes et le squelette sont là d'avance : la suite ne dépend pas de la
 // vitesse du disque, et une partie se rejoue à l'identique.
 a.ouvre=async e=>{const E=window.PFEquipe;await E.gestes(5);await E.silhouette();
  a.pont.monter(a.hote,JSON.stringify(e),m=>{throw new Error(m)});await souffle();await souffle()};
 a.troupe=()=>PF.trois.R.troupe;
 // Les joueurs et leurs gestes se chargent vraiment : on les attend.
 a.prets=async(niveau=0)=>{for(let i=0;i<600;i++){a.image();
   const T=a.troupe();if(T.A.size&&[...T.A.values()].every(q=>q.f)&&T.niveau>=niveau)return;
   for(let k=0;k<10;k++)await souffle()}
  throw new Error('Les joueurs ne sont pas venus')};
 return a}

const PRENOMS='Adam Basile Colin Driss Eliott Farid Gaby Hugo Ilan Joris Karim Loan Marius Nolan Omar Paul Quentin Rayan Simon Theo'.split(' ');
const joueurs=n=>PRENOMS.slice(0,n).map((nom,i)=>({id:'p'+i,nom,avatar:{peau:i%8,coupe:['rase','court','afro','tresses'][i%4],cotes:'naturels',taille:i%5-2,corpulence:i%5-2,epaules:i%3-1},niv:i%5,gb:i===3,att:false,toi:i===0}));
const cercle={scene:'cercle',match:'m',ha:'Dimanche\n14 juin',txt:'20h30',hb:'',trait:1,places:16,joueurs:[],coach:null,kit,marche:false,duree:5400,w:370,h:520,zone:[90,260]};

module.exports={appareil,cercle,joueurs,souffle,CAPITALE};
