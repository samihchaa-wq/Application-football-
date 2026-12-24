/* app.js : l'écran autour du terrain.
   Il n'y a qu'une pelouse : ce fichier change ce qui est écrit autour et dit au terrain (terrain.js) ce que font les joueurs. */
(function(){
const PF=window.PF={list:[],reg(e){this.list.push(e)}};
const $=(s,r=document)=>r.querySelector(s),$$=(s,r=document)=>[...r.querySelectorAll(s)];PF.$=$;PF.$$=$$;
const ico=PF.ico=(n,c='')=>`<svg class="ico ${c}" viewBox="0 -960 960 960" aria-hidden="true"><path d="${ICO[n]}"/></svg>`;
PF.still=matchMedia('(prefers-reduced-motion:reduce)').matches;document.documentElement.classList.toggle('calme',PF.still);
PF.Spring=class{constructor(x=0,k=170,c=18){this.x=x;this.v=0;this.t=x;this.k=k;this.c=c}set(x){this.x=this.t=x;this.v=0}
  step(dt){const n=Math.max(1,Math.ceil(dt/.008)),h=dt/n;for(let i=0;i<n;i++){this.v+=((this.t-this.x)*this.k-this.v*this.c)*h;this.x+=this.v*h}return this.x}};
PF.lerp=(a,b,t)=>a+(b-a)*t;PF.clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x));PF.smooth=(a,b,x)=>{const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)};
/* la pastille rouge du menu : elle s'étire en route */
PF.Blob=class{constructor(root,w,h,y){this.n=$('.nav',root);this.b=$('.blob',root);this.w=w;this.y=y;this.s=new PF.Spring(this.cx('accueil'),260,21);this.b.style.width=w+'px';this.b.style.height=h+'px';this.pose()}
  cx(t){const b=$(`[data-tab=${t}]`,this.n);return b.offsetLeft+b.offsetWidth/2}go(t){this.s.t=this.cx(t)}
  pose(){const e=PF.clamp(Math.abs(this.s.v)/2600,0,.7);this.b.style.transform=`translate(${this.s.x-this.w/2}px,${this.y}px) scale(${1+e},${1-e*.4})`}step(dt){this.s.step(dt);this.pose()}};

/* --- le dessin de l'écran ------------------------------------------------ */
const ecu=PF.ecu=()=>`<svg class="ecu" viewBox="0 0 40 48" aria-hidden="true"><path d="M2 3 Q12 7 20 1 Q28 7 38 3 L38 24 Q37 38 20 47 Q3 38 2 24 Z" fill="#fff"/><path d="M8 13h8l4 15 4-15h8L23 40h-6Z" fill="#d71932"/></svg>`;
/* une icône seule : son nom est dit par le lecteur d'écran, et s'affiche au survol sur un ordinateur */
const act=(i,t,va,n='')=>`<button class="act" data-va="${va}" type="button" title="${t}" aria-label="${t}${n&&', plus de 9 non lues'}">${ico(i)}${n&&`<i>${n}</i>`}</button>`;
/* les écrans du match, posés sur la pelouse : les mêmes mots, dans le même ordre que dans l'appli */
const RACS=[['info','Info'],['effectif','Effectif'],['compo','Compo'],['live','Live'],['prono','Prono']];
const ETAPES=['Logo et couleurs du club','Créer la saison','Ajouter le prochain match','Inviter les joueurs'];
const ecran=()=>`
<header class="hd"><h1>Accueil</h1><div class="acts">${act('trophy','Cérémonie','la cérémonie')}${act('workspace_premium','Badges','les badges')}${act('notifications','Notifications','les notifications','9+')}${act('settings','Paramètres','les paramètres')}</div></header>
<div class="corps">
<button class="abo bloc" data-va="l’abonnement" type="button"><b>Abonnement</b><span>Essai gratuit : encore 5 jours.</span>${ico('suiv')}</button>
<section class="pro bloc" aria-label="Prochain match">
<div class="tete"><h2 class="titre"></h2><span class="comp"></span></div><div class="eqs"></div><p class="rien">Pas de match programmé</p><div class="rond"></div>
<p class="vh lu" aria-live="polite"></p>
${RACS.map(([k,t])=>`<button class="rac sans" data-k="${k}" data-va="${t}" type="button"><i>${ico(k)}</i><span>${t}</span></button>`).join('')}
<div class="feuille">
<div class="bas"><button class="lieu" data-va="l’adresse" type="button">${ico('location_on')}<span class="adr"></span></button><span class="quand"></span></div>
<p class="attente" role="status"></p>
<div class="pa" role="group" aria-label="Ta réponse"><button class="p oui" data-rep="present" aria-pressed="false" type="button">${ico('check')}<span class="m">Présent</span></button><button class="p non" data-rep="absent" aria-pressed="false" type="button">${ico('close')}<span class="m">Absent</span></button></div>
<p class="ouv">${ico('hourglass')}<span></span></p>
<p class="indispo"><b>Tu es déclaré indisponible du 8 au 14 janvier</b>Modifie ou annule ta période dans Paramètres.</p>
<button class="rouge retry" type="button">Réessayer</button>
</div>
</section>
<section class="guide bloc" aria-label="Bien démarrer"><div class="gt"><h2>Bien démarrer</h2><span class="gn">0/4</span></div><p>Quatre étapes pour lancer ton club, dans cet ordre.</p><ol>${ETAPES.map(t=>`<li><button data-va="cette étape" type="button"><i>${ico('check')}</i><span>${t}</span></button></li>`).join('')}</ol><button class="masquer" type="button">Masquer le guide</button></section>
<section class="der bloc" aria-label="Dernier match"><button class="t" data-va="le dernier match" type="button"><span class="dt">Dernier match</span><span class="dd"></span><span class="dc"></span></button><p class="r"><span class="da nom"></span><strong></strong><span class="db nom"></span></p><button class="ad" data-va="l’adresse" type="button">${ico('location_on')}<span></span></button><button class="rouge voter" type="button">Voter pour l’HDM</button></section>
</div>
<div class="qui" aria-hidden="true"></div>
<nav class="nav" aria-label="Écrans"><span class="blob"></span><button data-tab="accueil" aria-current="page" type="button">${ico('home')}<span>Accueil</span></button><button data-tab="calendrier" type="button">${ico('calendar_month')}<span>Calendrier</span></button><button data-tab="stats" type="button">${ico('bar_chart')}<span>Stats</span></button></nav>
<div class="toast" role="status"></div>`;

let c=null,stage,last=0,raf=0,visible=true,toastT=0,E=null,vie=null;
/* où se trouve un élément, compté depuis le coin de la pelouse, c'est-à-dire du bloc « Prochain match » */
PF.rect=s=>{const a=$('.pro',stage).getBoundingClientRect(),r=$(s,stage).getBoundingClientRect();return{x:r.left-a.left,y:r.top-a.top,w:r.width,h:r.height}};
PF.current=()=>c;PF.etatCourant=()=>E;

/* --- boucle d'images : par le navigateur, ou par une minuterie s'il ne répond pas --- */
let garde=0;
/* pendant la tonte, rien ne va vite : trente images par seconde suffisent, et le téléphone travaille deux fois moins */
const lent=()=>c.tond&&!c.tond.vite&&c.tondS===1&&Math.abs(c.V.ya.x-c.V.ya.t)<.002&&Math.abs(c.V.pxm.x-c.V.pxm.t)<.01;
function loop(t){raf=0;if(!c||!visible)return;if(lent()&&t-last<28){mesurer(t);if(!PF.still)suite();return}const dt=Math.min(.034,Math.max(.001,(t-last)/1000));last=t;try{c.step(dt);c.draw()}catch(e){panne(e);return}mesurer(t);if(!PF.still)suite()}
/* si l'appareil peine, on allège le dessin d'un cran ; si ça ne change rien, on revient au cran d'avant */
let me={t:0,n:0,l:0,av:0,fini:0};
function mesurer(t){
  const d=t-me.l;me.l=t;if(me.fini||d>250||d<=0){me.t=me.n=0;return}me.t+=d;if(++me.n<50)return;const m=me.t/me.n,Q=PF.trois;me.t=me.n=0;
  if(me.av&&m>me.av*.86&&m<45){Q.finesse(Q.niveau-1,c);me.fini=1;return}
  if(m>24&&Q.niveau<3){me.av=m;Q.finesse(Q.niveau+1,c)}else me.av=0}
function suite(){clearTimeout(garde);raf=requestAnimationFrame(loop);garde=setTimeout(()=>{cancelAnimationFrame(raf);if(!document.hidden)loop(performance.now());else raf=0},400)}
function run(){if(PF.still){settle();return}if(!raf&&visible&&c){last=performance.now();suite()}}
function settle(){if(!c)return;for(let i=0;i<420;i++)c.step(1/60);c.draw()}
PF.settle=settle;
PF.toast=m=>{const t=$('.toast',stage);t.textContent=m;t.classList.add('la');clearTimeout(toastT);toastT=setTimeout(()=>t.classList.remove('la'),1700)};
/* rien ne s'affiche : on garde le premier message, le seul qui dit la cause, et l'endroit du code. Choisir une situation relance tout */
function panne(e){
  c=null;if($('.panne',stage))return;const x=e.error||e.reason||e,ou=[...String(x.stack||'').matchAll(/(?:at (?:Object\.|new )?([\w$]+) |^([\w$]+)@)/gm)].slice(0,3).map(m=>m[1]||m[2]).join(' < ');
  const b=document.createElement('p');b.className='panne';b.setAttribute('role','alert');b.textContent=`Cette animation ne démarre pas ici. Message à me copier : ${x.message||e.message||x}${ou&&` (${ou})`}`;stage.append(b)}
/* une erreur venue d'ailleurs ne cache pas un accueil qui marche */
addEventListener('error',e=>{if(stage&&!c&&e.message)panne(e)});addEventListener('unhandledrejection',e=>{if(stage&&!c)panne(e)});

/* --- petits mouvements de l'écran ---------------------------------------- */
const DOUX='cubic-bezier(.2,.9,.25,1)';
const anime=PF.anime=(el,k,o)=>{if(!PF.still&&el.animate)return el.animate(k,Object.assign({duration:420,easing:DOUX},o))};
/* un texte qui change : le nouveau arrive de bas en haut */
const mot=PF.mot=(sel,h,sens=1)=>{const el=typeof sel==='string'?$(sel,stage):sel;if(el.dataset.v===h)return el;const neuf=el.dataset.v===undefined;el.dataset.v=h;el.innerHTML=h;if(!neuf)anime(el,[{opacity:0,translate:`0 ${8*sens}px`},{opacity:1,translate:'0 0'}]);return el};
const voir=PF.voir=(sel,on)=>{const el=typeof sel==='string'?$(sel,stage):sel;if(el.hidden===!on)return;el.hidden=!on;if(on)anime(el,[{opacity:0,translate:'0 10px'},{opacity:1,translate:'0 0'}],{duration:460})};
/* ce qui est sous la pelouse grandit, rétrécit, arrive ou s'en va : on part de l'ancienne hauteur et on glisse jusqu'à la nouvelle.
   La pelouse prend la place qui reste : elle s'étire ou se serre en même temps */
const place=el=>{const h=el.offsetHeight,s=h&&getComputedStyle(el);return h&&h+parseFloat(s.marginTop)+parseFloat(s.marginBottom)};
const blocs=(change,sec)=>{
  const B=['.feuille','.guide','.der'].map(s=>{const el=$(s,stage),a=place(el);if(el.va){el.va.cancel();el.va=null}if(el.fuit){el.fuit=0;el.hidden=true}return[el,a]});
  change();if(sec||PF.still)return;
  for(const [el,a] of B){const b=place(el);if(Math.abs(a-b)<2)continue;if(!b){el.fuit=1;el.hidden=false}
    el.va=anime(el,[{marginBottom:(b?a-b:0)+'px'},{marginBottom:(b?0:-a)+'px'}],{duration:560});if(!b)el.va.onfinish=()=>{if(el.fuit){el.fuit=0;el.hidden=true}}}};
/* des éléments changent de place : ils y vont en glissant */
PF.glisse=(els,change)=>{const a=els.map(e=>e.getBoundingClientRect());change();els.forEach((e,i)=>{const b=e.getBoundingClientRect(),x=a[i].left-b.left,y=a[i].top-b.top;if((x||y)&&a[i].width&&b.width)anime(e,[{transform:`translate(${x}px,${y}px)`},{transform:'none'}],{duration:560})})};

const nous=e=>e.dehors?1:0;
const scoreTxt=PF.scoreTxt=()=>E.dehors?`${c.sc[1]} – ${c.sc[0]}`:`${c.sc[0]} – ${c.sc[1]}`;

/* les noms d'équipe : en grand sur une ligne s'ils tiennent, sinon à la taille du texte, sur trois lignes au plus, sans jamais couper un mot.
   Au-delà, les derniers mots deviennent « … » : plus de trois lignes rendraient le rond trop petit */
const GRAND=24,TEXTE=18,PETIT=15; /* les trois tailles de l'écran, comme dans ecran.css */
function tenir(boite,cases,mots,reste,paliers,milieu){
  const W=boite.clientWidth-reste,[a,b]=cases,ecus=cases.map(e=>e.querySelector('.ecu')?30:0),lib=W-ecus[0]-ecus[1],textes=cases.map(e=>e.querySelector('.nom')||e);
  const plis=n=>{boite.classList.toggle('plis',n>1);boite.style.setProperty('--n',n);if(n<2)a.style.width=b.style.width=''},entier=n=>n.scrollHeight<=n.clientHeight+2&&n.scrollWidth<=n.clientWidth+1;
  textes.forEach((n,i)=>{n.textContent=mots[i];n.style.overflowWrap=''});
  for(const [n,tailles] of paliers)for(const t of tailles){
    boite.style.fontSize=t+'px';plis(1);const x=a.offsetWidth+1,y=b.offsetWidth+1;if(n<2){if(x+y>W)continue;if(milieu&&Math.max(x,y)<=W/2)a.style.width=b.style.width=Math.floor(W/2)+'px';return}
    /* un nom court garde sa largeur ; deux noms longs se partagent la place selon leur longueur */
    const p=Math.floor(y<=W/2?W-y:x<=W/2?x:ecus[0]+lib*PF.clamp((x-ecus[0])/(x-ecus[0]+y-ecus[1]),.36,.64));
    /* ce qui les sépare, un tiret ou un score, reste au milieu tant que c'est possible */
    plis(n);for(const q of milieu?[Math.floor(W/2),p]:[p]){a.style.width=q+'px';b.style.width=W-q+'px';if(textes.every(entier))return}}
  textes.forEach((n,i)=>{const m=mots[i].match(/[^\s-]+[\s-]*/g);while(m.length>1&&!entier(n)){m.pop();n.textContent=m.join('').replace(/[\s-]+$/,'')+'…'}if(!entier(n))n.style.overflowWrap='anywhere'})
}
/* une adresse prend toute la largeur, sur trois lignes au plus. Trop longue, elle se resserre un peu ; en dernier recours elle finit
   par « … », entre deux mots : la toucher montre l'adresse entière, comme aujourd'hui */
function adresse(n,t,tailles){
  const tient=()=>n.offsetHeight<=3*parseFloat(getComputedStyle(n).lineHeight)+2;
  n.textContent=t;for(const s of tailles){n.style.fontSize=s+'px';if(tient())return}
  const m=t.split(' ');while(m.length>1&&!tient()){m.pop();n.textContent=m.join(' ').replace(/[\s,;–-]+$/,'')+'…'}
}
function noms(){
  $('.eqs',stage).style.fontSize='';
  if(E.eq)tenir($('.eqs',stage),$$('.eqs p',stage),E.eq,$('.tiret',stage).offsetWidth+48,[[1,[GRAND,TEXTE]],[2,[TEXTE]],[3,[TEXTE,PETIT]]],1);
  if(E.adr)adresse($('.adr',stage),E.adr,[TEXTE,PETIT]);
  if(E.der)tenir($('.der .r',stage),[$('.da',stage),$('.db',stage)],[E.der.a,E.der.b],$('.der strong',stage).offsetWidth+24,[[1,[TEXTE]],[2,[TEXTE]],[3,[TEXTE,PETIT]]],1);
  if(E.der)adresse($('.ad span',stage),E.der.ad,[PETIT]);
  /* la date du dernier match reste au milieu du bandeau tant qu'il y a 8 px entre elle et ses voisins */
  if(E.der){const t=$('.der .t',stage),[titre,date,type]=[...t.children].map(n=>n.offsetWidth);t.classList.toggle('deux',(t.clientWidth-28-date)/2-Math.max(titre,type)<8)}
}

/* --- l'écran suit la situation ------------------------------------------- */
function etat(id,doux){
  const e=PF.tous.find(x=>x.id===id)||PF.list[0],was=E;E=e;
  stage.dataset.etat=e.id;
  const suiteLive=doux&&was&&was.live&&e.live,fini=c.sc;
  if(!suiteLive){c.sc=(e.min||[0,0]).slice();c.chrono=e.id==='direct'&&doux?0:23*60+50;c.mt=e.mt||0}
  if(e.chrono!==undefined){c.chrono=e.chrono;if(e.chrono===5400)c.mt=2}
  mot('.titre',e.titre);mot('.comp',e.comp);voir('.tete',!!e.titre);stage.classList.toggle('direct',e.titre==='En direct');
  const eq=mot('.eqs',e.eq?e.eq.map((n,i)=>`<p>${i===nous(e)?ecu():''}<span class="nom">${n}</span></p>`).join('<span class="tiret" aria-hidden="true">–</span>'):'');eq.hidden=!e.eq;voir('.rien',!!e.rien);
  voir('.abo',!!e.abo);
  blocs(()=>{
    voir('.lieu',!!e.adr);voir('.quand',!!e.info);if(e.info)mot('.quand',e.info);
    $('.bas',stage).hidden=!e.adr&&!e.info;$('.feuille',stage).hidden=!e.eq&&e.zone!=='retry';
    for(const z of['pa','ouv','indispo','retry'])voir('.'+z,e.zone===z);
    const gu=$('.guide',stage);gu.hidden=e.zone!=='guide'&&!e.guide;if(!gu.hidden)gu.classList.toggle('court',!!e.guide);
    if(e.zone==='ouv')$('.ouv span',stage).textContent=e.ouv||'Ouverture le 4 janvier à 12h00';
    $('.der',stage).hidden=!e.der;if(e.der){const v=doux&&was&&was.id==='fin',[p,q]=fini;mot('.dd',e.der.d);mot('.dc',e.der.comp);mot('.da',e.der.a);const s=mot('.der strong',v?`${p} – ${q}`:e.der.s,-3);s.dataset.r=v?(p>q?'gagne':p<q?'perdu':'nul'):e.der.r;mot('.db',e.der.b);mot('.ad span',e.der.ad);voir('.voter',!!e.der.vote)}
    noms();raccourcis();
  },!doux);
  /* ta réponse : gardée quand on suit la vie du match, effacée quand on choisit une autre situation */
  if(e.zone!=='pa'||!doux){c.rep=null;stage.dataset.rep='';$$('.p',stage).forEach(p=>p.setAttribute('aria-pressed',false))}
  if(e.moi&&!c.rep){c.rep=stage.dataset.rep='present';$('.p.oui',stage).setAttribute('aria-pressed',true)}
  /* le terrain : on mesure d'abord la place libre, les joueurs entrent par ses bords */
  c.mesure();c.habille(PF.maillots()[e.maillot||0],!doux);scene();
  if(e.charge){const boucle=()=>{if(E!==e)return;c.traitS.set(0);c.traitS.t=1;c.dans(2.6,boucle)};boucle()}
  if(e.pas!==undefined){c.pas=e.pas;guide()}
  if(e.id==='fin'&&!PF.still)c.dans(doux?6.5:8,()=>{if(E===e){const r=PF.rect('.rond');etat('vote',1);chute(r)}});
  textes();avis();c.mesure();c.mes=.9;outils();notes();
}
/* ce que montre le terrain */
function scene(){
  const e=E;c.scene(e.scene,Object.assign({trait:1},e.o,{balle:e.balle===undefined?1:e.balle,plus:e.zone==='pa'&&c.rep==='present'?1:0}));
  if(e.scene==='horloge')aiguille();
}
/* les raccourcis, dans les quatre coins laissés libres par le cercle. Avant l'ouverture des réponses, l'appli n'a que Info ;
   pendant le match, Live remplace Prono. Le rouge veut dire « à faire maintenant » */
/* leur place : la distance du milieu d'un bouton au bord, sa demi-hauteur, et où est son mot sous ce milieu */
const RAC=PF.rac={x:36,y:32,mot:23};
const pages=e=>e.scene==='cercle'?['info','effectif','compo','prono']:e.scene==='horloge'?['info','effectif','compo','live']:e.eq?['info']:[];
let pose=0;
function raccourcis(){
  const L=pages(E),z=PF.rect('.rond');if(!pose)stage.classList.add('net');
  $$('.rac',stage).forEach(b=>{const k=b.dataset.k,i=L.indexOf(k);b.classList.toggle('sans',i<0);b.classList.toggle('afaire',k==='live'||k==='prono');b.classList.toggle('bat',k==='live'&&!!E.live&&E.id!=='fin');
    const n=i<0?3:i;b.style.transform=`translate(${n%2?c.W-RAC.x:RAC.x}px,${n<2?z.y+RAC.y:z.y+z.h-RAC.y}px)`});
  if(!pose){void stage.offsetWidth;stage.classList.remove('net');pose=1}
}
/* un écran du match s'ouvre : la maquette ne redessine que l'accueil, elle dit seulement lequel */
const ouvre=q=>PF.toast(`Ouvre ${/^(les? |la |l’|cette )/.test(q)?q:'l’écran '+q}, comme aujourd’hui`);
/* le score quitte la pelouse et tombe dans « Dernier match » */
function chute(r){c.txt.p=0;[c.txt.a,c.txt.ha,c.txt.hb]=c.txt.n;const el=$('.der strong',stage),q=PF.rect('.der strong'),x=r.x+r.w/2-q.x-q.w/2,y=r.y+r.h/2-q.y-q.h/2;
  anime(el,[{translate:`${x}px ${y}px`,scale:3,color:'#fff'},{offset:.34,translate:`${x*.62}px ${y*.62}px`,scale:2.3,color:'#fff'},{offset:.46,color:getComputedStyle(el).color},{translate:'0 0',scale:1}],{duration:950,easing:'cubic-bezier(.45,0,.2,1)'})}
function textes(){
  const t=E.txt==='score'?scoreTxt():E.txt,ha=E.live&&E.ha==='1ʳᵉ mi-temps'&&c.mt===2?'2ᵉ mi-temps':E.ha;
  c.txt.n=[t,ha,E.hb];c.trouT=t||E.ha?1:0;
  /* pour le lecteur d'écran. Le nombre de joueurs n'est pas écrit : il se voit aux places vides du cercle. Ici, il est dit */
  $('.lu',stage).textContent=[ha.replace('<br>',' '),t?(E.txt==='score'?'Score : ':'Heure du match : ')+t:'',E.hb==='chrono'?'':E.hb,joueurs()].filter(Boolean).map(x=>x.replace(/\.$/,'')).join('. ');
}
function joueurs(){if(E.scene!=='cercle')return'';const N=E.o.places||16,n=c.nous().filter(j=>j.role==='rond'||j.role==='file').length;return`${n} ${n>1?'joueurs':'joueur'} ${n>N?'pour':'sur'} ${N} places${c.cp?', et le coach':''}`}
/* la place du ballon sur le cercle : un tour dure le temps de match choisi par le club.
   Il avance d'un cran à chaque minute ; pendant la visite, il roule sans s'arrêter */
const DUREE=90*60;
function aiguille(){c.tourT=Math.min(1,(vie&&E.court?c.chrono:Math.floor(c.chrono/60)*60)/DUREE)}
const mm=()=>{const s=Math.floor(c.chrono);return String(s/60|0).padStart(2,'0')+':'+String(s%60).padStart(2,'0')};
function avis(){
  const el=$('.attente',stage),on=!!(c.moi&&c.moi.role==='file'&&!c.moi.sort);if(on===!!c.enAtt)return;c.enAtt=on;
  blocs(()=>{el.innerHTML=on?`${ico('hourglass')}<span>Liste d’attente : tu n’es pas encore convoqué. Tu seras prévenu si une place se libère.</span>`:'';el.classList.toggle('la',on);raccourcis()});c.mesure();c.mes=.9}
function guide(){const n=c.pas;$('.gn',stage).textContent=n+'/4';$$('.guide li',stage).forEach((l,i)=>{l.className=i<n?'fait':i===n?'ici':'';const b=$('button',l);b.disabled=i<n});if(n<3){c.traitS.t=[0,.25,1][n];c.vueLarge=1}}

/* --- gestes de démonstration, hors du téléphone --------------------------- */
const BUTEURS=['Théo','Yanis','Moussa','Hugo','Rayan'];
/* le chrono : la vraie seconde, sauf pendant la visite */
function temps(dt){c.chrono=vie?Math.min(c.mt===2?5400:2700,c.chrono+dt*(c.mt===2?246:159)):c.chrono+dt}
const GESTES={
 ouvrir(){if(c.arcT===1)return;c.arcT=1;const ici=E;c.traceur&&(c.traceur.vite=1);c.dans(1.6,()=>E===ici&&etat('ouvert',1))},
 plus(){c.arrive(0);textes();avis()},
 moins(){const o=c.nous().filter(j=>j.role==='rond'&&!j.toi);if(!o.length)return;c.sortir(o[Math.random()*o.length|0]);c.entre();textes();avis()},
 coach(){c.cp=!c.cp;textes();outils()},
 /* si l'appareil demande moins d'animations, chaque appui montre le terrain dix minutes plus tard */
 vite(){const q=c.tond;if(PF.still)q.d=PF.tonte.heure(Date.now()/1000+600*(q.n=(q.n||0)+1));else q.vite=!q.vite;outils()},
 maillot(){const k=PF.maillots();c.habille(k[(k.indexOf(c.kit)+1)%k.length])},
 coup(){etat('direct',1)},
 pour(){c.frappe(true)},contre(){c.frappe(false)},
 siffler(){if(!c.coupB)etat(c.mt===2?'fin':'mitemps',1)},
 reprendre(){c.mt=2;c.chrono=45*60;etat('direct',1);textes()},
 etape(){const n=c.pas>3?0:c.pas+1;if(n>0&&n<3){c.pas=n;guide()}else etat(n?'neuf'+n:'neuf',1)},
 longueur(){const l=E.noms,k=(l.findIndex(n=>n[0]===E.eq[0])+1)%l.length;E.eq=l[k].slice(0,2);E.adr=E.adrs[k];E.der=Object.assign({},E.der,{a:l[k][0],b:l[k][2],ad:E.adrs[k]});etat(E.id,1)},
};
function outils(){$('#outils').innerHTML=E.outils.map(([k,t])=>`<button type="button" data-o="${k}">${k==='siffler'&&c.mt===2?'Fin du match':k==='coach'&&!c.cp?'Le coach arrive':k==='vite'&&c.tond&&c.tond.vite?'Vraie vitesse':t}</button>`).join('')}
function notes(){
  const id=E.mere||E.id;$$('.liste button').forEach(q=>q.setAttribute('aria-current',q.dataset.id===id));$('#sel').value=id;
  $('#notes').innerHTML=`<h2>${E.nom}</h2>${E.dit.map(x=>`<p>${x.replace(/'/g,'’')}</p>`).join('')}`;
}

/* --- la visite : toute la vie d'un match, sans rien toucher ---------------- */
const FILM=[[0,()=>etat('attente')],[5.5,()=>GESTES.ouvrir()],[11,()=>repondre('present')],[15.5,()=>etat('veille',1)],[20,()=>etat('jour',1)],[25,()=>etat('rang',1)],[31,()=>etat('direct',1)],[34.5,()=>GESTES.pour()],[41.5,()=>GESTES.contre()],[48,()=>etat('mitemps',1)],[53,()=>GESTES.reprendre()],[56.5,()=>GESTES.pour()],[64,()=>etat('fin',1)],[79,()=>arret()]];
function jouer(){if(!c)return;if(vie){arret();return}vie={t:0,i:0};bouton()}
function arret(){if(!vie)return;vie=null;bouton()}
function bouton(){$$('.vie').forEach(b=>{const t=vie?'Arrêter':'Voir la vie du match';b.classList.toggle('en',!!vie);b.setAttribute('aria-label',t);b.innerHTML=`${ico(vie?'pause':'play')}<span>${t}</span><i></i>`})}
/* toucher un avatar : son prénom s'affiche au-dessus de sa tête et le suit, le temps de le lire. Le toucher encore le retire.
   On prend le plus proche du doigt, dans un rond de 44 px au moins, tant que ce n'est pas un bouton */
let nomme=null;
function vise(x,y){
  let m=null,d=1e9;for(const j of[...c.j,c.co]){if(!j||j.sort||j.w&&c.t<j.w)continue;const h=1.5*c.Tj*(j.gr||1),[a,b]=c.S(j.x,j.y,h*.5),k=c.V.pxm.x,l=Math.max(0,Math.abs(y-b)-h*.30*k),q=Math.hypot(x-a,l);if(q<Math.max(22,.36*c.Tj*k)&&q<d){d=q;m=j}}
  return m}
function nommer(j){
  const q=$('.qui',stage),la=j&&!(nomme&&nomme.j===j);nomme=null;if(!la){q.classList.remove('la');return}
  nomme={j,fin:performance.now()+2600};q.textContent=j===c.co?'Coach':j.nom;if(!PF.still&&j.s.step)j.s.x=.8;$('.lu',stage).textContent=q.textContent;suit();q.classList.add('la');anime(q,[{scale:.7,opacity:0},{scale:1,opacity:1}],{duration:260});
  if(PF.still)setTimeout(()=>{if(nomme&&nomme.j===j)nommer(null)},2600)}
/* le prénom suit son joueur, sans jamais sortir de l'écran */
function suit(){
  if(!nomme)return;const{j,fin}=nomme,q=$('.qui',stage);if(j.sort||j===c.co&&!c.cp||performance.now()>fin){nommer(null);return}
  const a=$('.pro',stage).getBoundingClientRect(),s=stage.getBoundingClientRect(),[x,y]=c.S(j.x,j.y,1.86*c.Tj*(j.gr||1)),X=a.left-s.left+x,w=q.offsetWidth/2+8;
  q.style.translate=`calc(${(q.style.setProperty('--d',PF.clamp(X-PF.clamp(X,w,stage.clientWidth-w),22-w,w-22)+'px'),PF.clamp(X,w,stage.clientWidth-w))}px - 50%) calc(${Math.max(a.top-s.top+y,40)}px - 100% - 3px)`}
function film(dt){if(!vie)return;vie.t+=dt;while(vie&&vie.i<FILM.length&&vie.t>=FILM[vie.i][0])FILM[vie.i++][1]();if(vie)$$('.vie i').forEach(i=>i.style.transform=`scaleX(${Math.min(1,vie.t/FILM[FILM.length-1][0])})`)}

function repondre(r){if(E.zone!=='pa'||c.rep===r)return;c.rep=r;stage.dataset.rep=r;$$('.p',stage).forEach(p=>p.setAttribute('aria-pressed',p.dataset.rep===r));if(r==='present')c.venir();else c.partir();textes();avis()}
/* le vote s'ouvre, comme aujourd'hui. Une fois enregistré, le bouton s'en va et la pelouse reprend la place */
function voter(){ouvre('le vote');const ici=E;c.dans(1.9,()=>{if(E!==ici||$('.voter',stage).hidden)return;blocs(()=>{voir('.voter',false);raccourcis()});c.mesure();c.mes=.9;PF.toast('Vote enregistré.')})}
/* le menu : la pastille glisse jusqu'à l'écran demandé, puis revient, puisque la maquette ne redessine que l'accueil */
let retour=0;
function onglet(t){const va=q=>{$$('.nav button',stage).forEach(n=>n.dataset.tab===q?n.setAttribute('aria-current','page'):n.removeAttribute('aria-current'));c.blob.go(q)};clearTimeout(retour);va(t);if(t!=='accueil'){ouvre(t==='stats'?'les stats':'le calendrier');retour=setTimeout(()=>va('accueil'),1500)}}
/* un titre long se resserre au lieu de pousser les boutons */
function titreH(){const h=$('.hd h1',stage);h.style.fontSize='';h.style.width='max-content';h.style.flex='none';const w=h.offsetWidth;h.style.width=h.style.flex='';const libre=stage.clientWidth-8-$('.acts',stage).offsetWidth;if(w>libre)h.style.fontSize=parseFloat(getComputedStyle(h).fontSize)*libre/w+'px'}

function monter(id){
  cancelAnimationFrame(raf);clearTimeout(garde);raf=0;stage.className='stage c-bres';stage.innerHTML=ecran();pose=0;nomme=null;
  c=Object.create(PF.terrain);c.ecran=[stage.clientWidth,stage.clientHeight];c.W=$('.pro',stage).clientWidth;c.H=c.ecran[1]-$('.hd',stage).offsetHeight-$('.nav',stage).offsetHeight;c.sc=[0,0];c.chrono=0;E=null;c.blob=new PF.Blob(stage,60,32,7);
  titreH();
  try{
    c.cv=PF.trois.monter(c);c.cv.style.height=c.H+'px';$('.pro',stage).prepend(c.cv);c.mount();
    /* un but : le mot est peint à la place du score, puis le nouveau score */
    c.surBut=n=>{c.sc[n?0:1]++;const m=Math.min(c.mt===2?90:45,Math.floor(c.chrono/60)+1),dit=m+(m<2?'ʳᵉ':'ᵉ')+' minute',q=E,qui=n?BUTEURS[(c.sc[0]-1)%BUTEURS.length]:null;
      c.txt.n=[n?'But !':'But adverse','',n?`${qui}, ${dit}`:dit];$('.lu',stage).textContent=`${c.txt.n[0]} ${c.txt.n[2]}. Score : ${scoreTxt()}`;c.dans(n?2.9:2.2,()=>{if(E===q)textes()});if(n)c.confettis(110)};
    c.apres=dt=>{suit();c.blob.step(dt);film(dt);if(E.court)temps(dt);if(E.scene==='horloge')aiguille();c.chronoTxt=E.hb==='chrono'?mm():''};
    etat(id);c.monteCam();c.tjS.set(c.taille());/* les lignes se tracent à l'ouverture, sauf pendant un match : elles sont déjà peintes */if(E.scene!=='horloge'){const t=c.traitS.t;c.traitS.set(0);c.traitS.t=t}c.step(1/60);c.draw()}catch(e){panne(e);return}
  const q=$('#simple'),m=PF.trois.secours&&PF.trois.R.raison;q.hidden=!PF.trois.secours;q.querySelector('span').textContent=m?` Message à me copier : ${m}`:'';run();
}

PF.etat=(id,d)=>{etat(id,d);if(PF.still)settle()};PF.geste=k=>GESTES[k]();PF.repondre=repondre;PF.jouer=jouer;PF.rejouer=()=>{arret();monter(E?E.id:'ouvert')};
PF.start=()=>{
  PF.tous=PF.list;PF.list=PF.groupes.flatMap((_,g)=>PF.list.filter(e=>e.g===g));
  stage=$('#stage');bouton();
  const G=PF.groupes.map((g,i)=>[g,PF.list.filter(e=>e.g===i)]);
  $('.liste').innerHTML=G.map(([g,l])=>`<h2>${g}</h2>${l.map(e=>`<button type="button" data-id="${e.id}">${e.nom}</button>`).join('')}`).join('');
  $('#sel').innerHTML=G.map(([g,l])=>`<optgroup label="${g}">${l.map(e=>`<option value="${e.id}">${e.nom}</option>`).join('')}</optgroup>`).join('');
  const va=id=>{arret();if(!c){monter(id);return}etat(id);if(PF.still)settle();try{history.replaceState(null,'','#'+id)}catch(_){}};
  $('.liste').addEventListener('click',e=>{const b=e.target.closest('button');if(b)va(b.dataset.id)});$('#sel').addEventListener('change',e=>va(e.target.value));
  $$('.pas').forEach(b=>{b.innerHTML=ico(+b.dataset.p>0?'suiv':'prec');b.addEventListener('click',()=>va(PF.list[(PF.list.findIndex(e=>E&&e.id===(E.mere||E.id))+ +b.dataset.p+PF.list.length)%PF.list.length].id))});
  $('#outils').addEventListener('click',e=>{const b=e.target.closest('[data-o]');if(b){arret();GESTES[b.dataset.o]();if(PF.still)settle()}});
  $$('.vie').forEach(b=>b.addEventListener('click',()=>jouer()));
  stage.addEventListener('pointerdown',e=>{const b=e.target.closest('.p');if(b){const r=b.getBoundingClientRect();b.style.setProperty('--px',(e.clientX-r.left)+'px');b.style.setProperty('--py',(e.clientY-r.top)+'px')}});
  stage.addEventListener('click',e=>{
    if(!c)return;const b=e.target.closest('button');
    /* toucher le bloc n'importe où ouvre le match, comme aujourd'hui */
    if(!b){const r=$('.pro',stage).getBoundingClientRect(),j=e.target.closest('.pro')&&E.scene==='cercle'&&vise(e.clientX-r.left,e.clientY-r.top);if(j){nommer(j);return}if(nomme){nommer(null);return}
      const L=pages(E);if(L.length&&e.target.closest('.pro'))ouvre(L.includes('live')?'Live':'Info')}
    else if(b.dataset.va)ouvre(b.dataset.va);
    else if(b.dataset.rep)repondre(b.dataset.rep);else if(b.dataset.tab)onglet(b.dataset.tab);
    else if(b.classList.contains('voter'))voter();else if(b.classList.contains('retry')){etat('charge');c.dans(1.9,()=>etat('ouvert'))}
    else if(b.classList.contains('masquer'))PF.toast('Masque le guide, comme aujourd’hui');if(PF.still)settle()});
  const revient=()=>{if(c&&visible)c.recale();run()};document.addEventListener('visibilitychange',()=>{if(!document.hidden)revient()});
  let vu=false;if('IntersectionObserver' in window)new IntersectionObserver(l=>{const i=l[l.length-1].isIntersecting;if(i)vu=true;visible=i||!vu;revient()}).observe(stage);
  if(PF.still){const b=$('#bouger');b.hidden=false;b.querySelector('button').addEventListener('click',()=>{PF.still=false;document.documentElement.classList.remove('calme');b.hidden=true;monter(E.id)})}
  let rt=0;addEventListener('resize',()=>{clearTimeout(rt);rt=setTimeout(()=>{if(c&&(stage.clientWidth!==c.ecran[0]||Math.abs(stage.clientHeight-c.ecran[1])>1))monter(E.id)},180)});
  const fonts=['600 40px "Sofia Sans Condensed"','400 17px "Sofia Sans Condensed"','400 17px "Barlow Semi Condensed"','500 17px "Barlow Semi Condensed"'];
  Promise.race([Promise.all(fonts.map(f=>document.fonts.load(f,'10h00'))),new Promise(r=>setTimeout(r,1200))]).catch(()=>{}).then(()=>monter((location.hash||'').slice(1)||'present'));
};
})();
