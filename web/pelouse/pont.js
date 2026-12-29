/* Entre l'appli et la pelouse. L'appli dit ce qu'il y a à montrer (PFPelouse.etat) ; ce fichier fait bouger le terrain.
   Le dessin n'existe qu'une fois : ouvrir l'accueil une deuxième fois le retrouve tout de suite. */
(function(){
const PF=window.PF;if(!PF)return;
let c=null,hote=null,E=null,surPanne=null,raf=0,garde=0,last=0,visible=true,oeil=null,qui=null,nomme=null,enBut=0;
const {clamp}=PF;

/* --- images : par le navigateur, ou par une minuterie s'il ne répond pas --- */
/* pendant la tonte, rien ne va vite : trente images par seconde suffisent */
const lent=()=>c.tond&&!c.tond.vite&&c.tondS===1&&Math.abs(c.V.ya.x-c.V.ya.t)<.002&&Math.abs(c.V.pxm.x-c.V.pxm.t)<.01;
const montre=()=>visible&&hote&&hote.isConnected&&!document.hidden;
function loop(t){raf=0;if(!c||!montre())return;if(lent()&&t-last<28){mesurer(t);suite();return}
  const dt=Math.min(.034,Math.max(.001,(t-last)/1000));last=t;try{c.step(dt);c.draw()}catch(e){panne(e);return}mesurer(t);suite()}
/* si l'appareil peine, on allège le dessin d'un cran ; si ça ne change rien, on revient au cran d'avant.
   Un ralenti passager (l'appli qui démarre) ne doit pas le laisser flou : dès que tout va bien quelques secondes, on remonte d'un cran.
   Si la gêne revient, on redescend et on n'essaie plus */
let me={};
const mesure0=()=>{me={t:0,n:0,l:0,av:0,fini:0,bien:0,essai:0,bute:0,deb:performance.now()}};mesure0();
const cran=n=>{PF.trois.finesse(n,c);try{c.draw()}catch(e){panne(e)}};
function mesurer(t){
  const d=t-me.l;me.l=t;if(d>250||d<=0||t-me.deb<2500){me.t=me.n=0;return}me.t+=d;if(++me.n<50)return;const m=me.t/me.n,n=PF.trois.niveau;me.t=me.n=0;
  if(me.essai){const pire=m>24&&m>me.essai*1.15;me.essai=0;if(pire){me.bute=1;cran(n+1);return}}
  if(me.av&&m>me.av*.86&&m<45){me.av=0;me.fini=1;cran(n-1);return}
  if(m>24&&n<3&&!me.fini){me.av=m;me.bien=0;cran(n+1);return}
  me.av=0;if(n&&!me.bute&&m<36){if(++me.bien>3){me.bien=0;me.essai=m;cran(n-1)}}else me.bien=0}
function suite(){if(PF.still)return;clearTimeout(garde);raf=requestAnimationFrame(loop);garde=setTimeout(()=>{cancelAnimationFrame(raf);raf=0;if(c&&montre())loop(performance.now())},400)}
/* pendant le passage vers la fiche du match : une seule image, sans la date quand c'est elle qui voyage */
let gele=0;
function image(){const p=c.txt.p;if(gele>1)c.txt.p=0;try{c.draw()}catch(e){panne(e);return}c.txt.p=p}
function run(){if(!c)return;if(gele){image();return}if(PF.still){pose();return}if(!raf&&montre()){last=performance.now();suite()}}
/* l'appareil demande moins d'animations : on montre directement la fin de chaque mouvement */
function pose(){if(!c)return;try{for(let i=0;i<420;i++)c.step(1/60);c.draw()}catch(e){panne(e)}}
function arret(){cancelAnimationFrame(raf);clearTimeout(garde);raf=0}
function panne(e){console.warn('pelouse',e);arret();c=null;if(hote)hote.replaceChildren();if(surPanne)surPanne(String(e&&e.message||e))}
function revient(){if(c&&montre()){c.recale();run()}}
document.addEventListener('visibilitychange',()=>{if(!document.hidden)revient()});

/* --- le prénom d'un joueur touché, au-dessus de sa tête, le temps de le lire --- */
function bulle(){qui=document.createElement('div');qui.setAttribute('aria-hidden','true');
  qui.style.cssText='position:absolute;left:0;top:0;opacity:0;transition:opacity .18s;font:600 15px/20px "Sofia Sans Condensed",sans-serif;color:#fff;white-space:nowrap;padding:3px 10px;border-radius:13px;background:#0b0f14;pointer-events:none';
  qui.innerHTML='<span></span><i style="position:absolute;top:100%;margin:-1px 0 0 -6px;border:6px solid transparent;border-top-color:#0b0f14;border-bottom:0"></i>';hote.append(qui)}
function vise(x,y){
  let m=null,d=1e9;for(const j of[...c.j,c.co]){if(!j||j.sort||j.w&&c.t<j.w)continue;const h=1.5*c.Tj*(j.gr||1),[a,b]=c.S(j.x,j.y,h*.5),k=c.V.pxm.x,l=Math.max(0,Math.abs(y-b)-h*.30*k),q=Math.hypot(x-a,l);if(q<Math.max(22,.36*c.Tj*k)&&q<d){d=q;m=j}}
  return m}
function nommer(j){
  const la=j&&!(nomme&&nomme.j===j);nomme=null;if(!qui)return;if(!la){qui.style.opacity=0;return}
  nomme={j,fin:performance.now()+2600};qui.firstChild.textContent=j===c.co?(E.coach||'Coach'):j.nom;if(!PF.still&&j.s.step)j.s.x=.8;suit();qui.style.opacity=1;
  if(PF.still){c.draw();setTimeout(()=>{if(nomme&&nomme.j===j)nommer(null)},2600)}}
function suit(){
  if(!nomme)return;const{j,fin}=nomme;if(j.sort||j===c.co&&!c.cp||performance.now()>fin){nommer(null);return}
  const[x,y]=c.S(j.x,j.y,1.86*c.Tj*(j.gr||1)),w=qui.offsetWidth/2+8,X=clamp(x,w,c.W-w);
  qui.style.translate=`calc(${X}px - 50%) calc(${Math.max(y,36)}px - 100% - 3px)`;qui.lastChild.style.left=`calc(50% + ${clamp(x-X,22-w,w-22)}px)`}

/* --- les joueurs : une place par convoqué, les autres au bord, en chasuble --- */
const T=PF.terrain;
/* seul un joueur qui n'est pas sur la liste d'attente prend une place qui se libère */
T.entre=function(){for(;;){const p=this.ordre.find(q=>!q.q),i=this.file.findIndex(j=>!j.att);if(!p||i<0)return;this.prend(this.file.splice(i,1)[0],p)}};
const hache=s=>{let h=7;for(const x of s)h=(h*31+x.charCodeAt(0))>>>0;return h};
const kits={},tenue=k=>{const q=JSON.stringify(k);return kits[q]||(kits[q]={j:PF.tenue(k.j[0],k.j[1],k.j[2]||0),g:PF.tenue(k.g[0],k.g[1],k.g[2]||0,1)})};
const PIEDS=['#ffd23c','#ffffff','#ff7a2e','#5cc8ff','#1d2622'];
const traits=(q,i)=>{const h=hache(q.id);return{pid:q.id,nom:q.nom,peau:q.peau,ch:q.ch,cf:q.cf,ba:q.ba,niv:q.niv||0,num:q.gb?1:(h%29)+2,gb:!!q.gb,cap:false,...PF.silhouette(q,.96+(h>>>5)%9*.01),traits:PF.traitsVisage(q.traits),sh:PIEDS[(h>>>9)%5],att:!!q.att,toi:q.toi?1:0,ten:q.gb?c.kit.g:c.kit.j}};
function joueurs(L,vite){
  const la=new Map(c.nous().filter(j=>j.pid).map(j=>[j.pid,j])),veut=new Set(L.map(q=>q.id));
  for(const j of c.nous())if(!j.pid||!veut.has(j.pid)){if(c.moi===j)c.moi=null;c.sortir(j)}
  let n=0;
  for(const q of L){
    const j=la.get(q.id),t=traits(q);
    if(!j){
      const o=c.ordre;if(t.att)c.ordre=[];const w=vite?.15+.05*n:.05*n,x=c.arrive(w,null,t);c.ordre=o;x.ten=t.ten;if(t.toi)c.moi=x;n++;continue}
    const avant=j.att;if(j.gb===t.gb)delete t.ten;Object.assign(j,t);if(t.toi)c.moi=j;
    if(t.att&&!avant&&j.role==='rond'){if(j.p){j.p.q=null;j.p=null}c.auBord(j);if(c.b.chez===j||c.b.vers===j)c.relance(j)}
  }
  c.entre()}

/* --- ce que montre l'écran --- */
const chrono=()=>E.chrono===undefined?0:E.chrono+(E.marche?(performance.now()-E.recu)/1000:0);
const mm=()=>{const s=Math.max(0,Math.floor(chrono()));return String(s/60|0).padStart(2,'0')+':'+String(s%60).padStart(2,'0')};
function textes(){if(!E)return;c.txt.n=[E.txt||'',(E.ha||'').replace(/\n/g,'<br>'),E.hb||''];c.trouT=E.txt||E.ha?1:0}
function cadre(e){PF.zone={x:0,y:e.zone[0],w:e.w,h:e.zone[1]}}
function applique(e,doux){
  const was=E;e.recu=performance.now();E=e;cadre(e);
  c.kit=c.kit||tenue(e.kit);c.habille(tenue(e.kit),!doux);
  const cle=JSON.stringify([e.scene,e.trace,e.tond,e.large,e.trait,e.eau,e.places,e.match]);
  c.mesure();
  if(c.cle!==cle){
    const memeMatch=was&&was.match===e.match;
    if(doux&&memeMatch&&e.scene==='cercle'&&was.scene==='vide'&&was.trace&&c.traceur){c.traceur.vite=1;c.arcT=1}
    const n=c.mode==='cercle'?c.nous().filter(j=>!j.toi).length:0;
    c.cle=cle;c.scene(e.scene,{trait:e.trait===undefined?1:e.trait,trace:e.trace,tond:e.tond,large:e.large,eau:e.eau,places:e.places,coach:!!e.coach,n,plus:c.moi?1:0,balle:e.scene==='vide'?0:1});
  }
  if(e.scene==='cercle'){c.cp=!!e.coach;joueurs(e.joueurs||[],!doux)}
  /* un but pendant qu'on regarde : le ballon quitte le cercle et frappe le score */
  const s=e.sc,a=was&&was.match===e.match&&was.sc;
  if(doux&&a&&s&&e.scene==='horloge'&&!c.coupB&&!PF.still&&montre()&&s[0]+s[1]===a[0]+a[1]+1){enBut=1;c.frappe(s[0]>a[0])}
  else if(!(enBut&&c.coupB))textes();
  /* le match suivant prend la pelouse : le score s'en va avec le sien, l'appli le fait tomber dans « Dernier match » */
  if(doux&&was&&was.sc&&was.match!==e.match){c.txt.p=0;[c.txt.a,c.txt.ha,c.txt.hb]=c.txt.n}
  if(e.charge){const boucle=()=>{if(!E||!E.charge)return;c.traitS.set(0);c.traitS.t=1;c.dans(2.6,boucle)};if(!was||!was.charge)boucle()}
  c.mes=.9}

/* « Mon avatar » : lui seul, vu comme sur l'accueil. La vue ne suit pas sa taille : on la voit changer */
const vueSolo=c=>{const z=c.zone,t=c.taille(),p=z.h/(2.65*t);return{x:0,z:-9.15,pxm:p,ya:0,f:2400*c.W/390,cy:z.y+z.h-.42*t*p}};
/* une fois sur trois, le ballon perdu file hors du cadre (demandé par Samih) : il sort le chercher, puis revient à sa place en jonglant, un peu à chaque touche */
function cadrer(){
  c.vue=()=>vueSolo(c);
  c.perd=function(j){T.perd.call(this,j);if(Math.random()<.34)this.b.vx*=2.3};
  c.lance=function(j,d,n,meme,...o){T.lance.call(this,j,d,n,meme,...o);if(!meme)return;
    const b=this.b,a=j.appel,[x,y]=this.xy(j.p),dx=x-a.x,dy=y-a.y,l=Math.hypot(dx,dy);if(l<.01)return;
    const k=Math.min(1,Math.max(.25,.16*this.Tj/l));a.x+=dx*k;a.y+=dy*k;b.x1+=dx*k;b.y1+=dy*k;j.ox=j.oy=0}}
/* il est déjà là, le ballon devant lui : ni entrée en courant, ni caméra qui descend */
function seul(){const j=c.moi;for(const k in c.V)c.V[k].set(c.V[k].t);if(!j)return;
  c.faceLocale();[j.x,j.y]=c.xy(j.p);j.w=0;j.arr=1;j.d=Math.PI/2;Object.assign(c.b,{x:j.x,y:j.y+1.7,z:0,m:'sol',pret:c.t+.3})}

function monter(){
  arret();mesure0();nomme=null;
  hote.replaceChildren();const e=E;E=null;
  c=Object.create(T);c.W=e.w;c.H=e.h;c.kit=tenue(e.kit);cadre(e);
  c.cv=PF.trois.monter(c);c.cv.style.cssText=`position:absolute;left:0;top:0;width:100%;height:${c.H}px;display:block;pointer-events:none`;hote.append(c.cv);bulle();
  if(e.solo)cadrer();
  c.mount();
  c.surBut=n=>{const q=E,b=q&&q.but||{};c.txt.n=[n?'But !':'But adverse','',b.dit||''];c.dans(n?2.9:2.2,()=>{enBut=0;textes()});if(n)c.confettis(110)};
  c.apres=()=>{suit();c.tourT=E.scene==='horloge'?Math.min(1,Math.floor(chrono()/60)*60/(E.duree||5400)):0;c.chronoTxt=E.hb==='chrono'?mm():''};
  applique(e,false);c.monteCam();c.tjS.set(c.taille());
  /* les lignes se tracent à l'ouverture, sauf pendant un match : elles sont déjà peintes */
  if(E.solo)seul();
  else if(E.scene!=='horloge'){const t=c.traitS.t;c.traitS.set(0);c.traitS.t=t}
  c.step(1/60);c.draw();run()}
PF.rejouer=()=>{if(hote&&E)try{monter()}catch(e){panne(e)}};

/* la date et les numéros sont peints avec cette écriture : on l'attend un instant */
let ecriture=null;
const polices=()=>ecriture||(ecriture=Promise.race([(async()=>{const f=new FontFace('Sofia Sans Condensed',`url(${PF.ici}sofia.woff2)`,{weight:'1 1000'});document.fonts.add(await f.load())})().catch(()=>{}),new Promise(r=>setTimeout(r,1200))]));

/* un seul dessin pour toute l'appli : quand un autre écran le prend, celui d'avant attend et le retrouve après */
const attente=[];
function ouvrir(el,e,prevenu){hote=el;gele=0;enBut=0;c=null;surPanne=prevenu;E=e;hote.style.cssText+='position:relative;overflow:hidden;pointer-events:none;background:#277539';
  if(oeil)oeil.disconnect();visible=true;let vu=false;
  if('IntersectionObserver' in window){oeil=new IntersectionObserver(l=>{const i=l[l.length-1].isIntersecting;if(i)vu=true;visible=i||!vu;revient()});oeil.observe(el)}
  polices().then(()=>{if(hote!==el||c)return;try{monter()}catch(x){panne(x)}})}

window.PFPelouse={
  monter(el,json,prevenu){if(hote&&hote!==el&&E){arret();attente.push({el:hote,E,surPanne})}ouvrir(el,JSON.parse(json),prevenu)},
  etat(el,json){const e=JSON.parse(json);if(hote!==el){const q=attente.find(q=>q.el===el);if(q)q.E=e;return}if(!c){E=e;return}
    if(e.w!==c.W||Math.abs(e.h-c.H)>1){E=e;PF.rejouer();return}
    try{applique(e,true)}catch(x){panne(x);return}run();if(PF.still)pose()},
  /* où est peint chaque mot de la date : son milieu, et la taille de ses lettres. Rien s'il n'y a pas de date */
  date(el){if(hote!==el||!c||!c.txt)return null;const T1=c.txt,l=(T1.ha||'').split('<br>');if(!T1.a||l.length<2||T1.p<.5)return null;
    const m=c.V.pxm.x,t=c.lettre(m),y=c.V.cy.x+(c.dz||0)*m;return JSON.stringify([...l,T1.a].map((mot,i)=>({mot,x:c.W/2,y:y+(i-1)*t*1.0213,t})))},
  /* le passage : figée, puis rendue au mouvement */
  fige(el,oui,sansDate){if(hote!==el||!c)return;arret();gele=oui?sansDate?2:1:0;c.recale();image();if(!gele)run()},
  /* vrai si un joueur a été touché, ou si un prénom était affiché */
  touche(el,x,y){if(hote!==el||!c||!E||E.scene!=='cercle')return false;const j=vise(x,y);if(j){nommer(j);return true}if(nomme){nommer(null);return true}return false},
  fin(el){if(hote!==el){const i=attente.findIndex(q=>q.el===el);if(i>=0)attente.splice(i,1);return}
    arret();if(oeil)oeil.disconnect();hote=null;c=null;E=null;nomme=null;
    const q=attente.pop();if(q)ouvrir(q.el,q.E,q.surPanne)}};
})();
