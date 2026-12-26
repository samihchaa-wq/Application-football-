/* live.js : l'onglet Live de la fiche. Avant le coup d'envoi, le coach place ses joueurs ; pendant le match, il tient le score et les changements ;
   les autres regardent. Les blocs, leur ordre, les mots et les règles sont ceux de l'appli d'aujourd'hui.
   Rien ne tourne en continu : seul le chrono change, une fois par seconde. */
(function(){
const {$,$$,ico,anime}=PF;
/* K : la situation ; S : le match ; P : l'onglet ouvert ; J : les joueurs ; N : la case de chacun ; sel : ce qui est touché */
let K=null,S=null,P=null,F=null,J={},N={},sel=null,bat=0,reperesDe={};
const stage=()=>$('#stage');

/* ---------- les dessins ------------------------------------------------------------------------------ */
const BALLE='<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="11" fill="#fff" stroke="#0b1210" stroke-width="1.6"/><path d="M12 7.700l4.100 3-1.600 4.800h-5L7.900 10.700zM8 1.500l2 2 2 .5 2-.5 2-2zM20.800 4.900l-1.300 2.600.1 2 1.100 1.700 2.600 1.400zM21.500 18.200l-2.900-.5-1.900.8-1.300 1.500-.5 2.900zM9.100 22.900l-.5-2.900-1.300-1.500-1.900-.8-2.900.5zM.7 12.600l2.600-1.400 1.100-1.700.1-2-1.300-2.600z" fill="#0b1210"/><path d="M12 8V3.700M15.800 10.800l4.100-1.400M14.400 15.200l2.500 3.500M9.600 15.200l-2.500 3.500M8.200 10.800L4.100 9.400" stroke="#0b1210" stroke-width="1.100"/></svg>';
/* la passe décisive : une chaussure de foot, dessinée comme le ballon (blanche, contour noir) pour se lire en tout petit */
const CRAMPON='<svg class="ico sou" viewBox="0 0 52 38" fill="none" aria-hidden="true" stroke-linejoin="round" stroke-linecap="round"><path d="M5.6 9.8C5.5 13.2 6.7 15.2 5.9 18.4C5.3 20.8 5 22.4 5.3 24.4C5.6 26.3 6.9 27.2 8.6 27.2H41C45 27.2 47.7 24 47.5 20.2C47.3 17 45.2 15.4 41.6 14.6C35.8 13.3 31.2 12.2 27.4 7.2C26.3 5.8 24.4 5.5 23.1 6.6C19.4 9.7 13 11.2 8.8 8.3C7.5 7.4 5.7 8.1 5.6 9.8ZM8 28h6.2l-1.2 5.8H9.2zM17.2 28h6.2l-1.2 5.8h-3.8zM27.6 28h6.2l-1.2 5.8h-3.8zM36.6 28h6.2l-1.5 5.8h-3.5z" fill="#0b1210" stroke="#0b1210" stroke-width="5.8"/><path d="M5.6 9.8C5.5 13.2 6.7 15.2 5.9 18.4C5.3 20.8 5.1 22.4 5.4 24.2H40.8C44.6 24.2 47.4 22.8 47.5 20.2C47.3 17 45.2 15.4 41.6 14.6C35.8 13.3 31.2 12.2 27.4 7.2C26.3 5.8 24.4 5.5 23.1 6.6C19.4 9.7 13 11.2 8.8 8.3C7.5 7.4 5.7 8.1 5.6 9.8ZM8 28h6.2l-1.2 5.8H9.2zM17.2 28h6.2l-1.2 5.8h-3.8zM27.6 28h6.2l-1.2 5.8h-3.8zM36.6 28h6.2l-1.5 5.8h-3.5z" fill="#fff"/><path d="M28.6 9L24.2 12.6M32.4 11.4L28.4 15.4M36.4 13L32.8 17.4" stroke="#0b1210" stroke-width="2.1"/></svg>';
/* le terrain, en mètres : 105 sur 68, avec les vraies surfaces, le rond de 9 m 15 et ses arcs */
const demi='M17.240 2.500V19h40.320V2.500M28.240 2.500V8h18.320V2.500M30.090 19a9.150 9.150 0 0 0 14.620 0M3.400 3.500a1 1 0 0 0 1-1M71.400 3.500a1 1 0 0 1-1-1';
const LIGNES=`<svg viewBox="0 0 74.800 110" aria-hidden="true"><g fill="none" stroke="#fff" stroke-width=".5"><path d="M3.400 2.500h68v105h-68zM3.400 55h68M46.550 55a9.150 9.150 0 1 1-18.300 0 9.150 9.150 0 0 1 18.300 0"/><path d="${demi}"/><path d="${demi}" transform="matrix(1 0 0 -1 0 110)"/></g><g fill="#fff"><circle cx="37.400" cy="55" r=".6"/><circle cx="37.400" cy="13.500" r=".6"/><circle cx="37.400" cy="96.500" r=".6"/></g></svg>`;

/* ---------- les mots --------------------------------------------------------------------------------- */
const ORD=n=>n+(n<2?'ʳᵉ':'ᵉ'),PERIODE=()=>S.etat==='pause'?'En pause':S.etat==='mitemps'?'Mi-temps':S.etat==='fini'?'Terminé':S.etat==='avant'?'Pas commencé':S.mi===2?'2ᵉ mi-temps':'1ʳᵉ mi-temps';
const alpha=L=>L.slice().sort((a,b)=>a.localeCompare(b,'fr'));
/* le système : le chiffre, puis ce qui le précise, sur une deuxième ligne */
const sys2=(t,b='<br>')=>t.replace(' ',b);

/* ---------- le match --------------------------------------------------------------------------------- */
const coord=(s,p)=>{const m=PF.systemes[s].split(' ').map(x=>x.split(/[:,]/)).find(x=>x[0]===p);return[+m[1],+m[2]]};
const postes=()=>PF.systemes[S.sys].split(' ').map(x=>x.split(':')[0]);
const poste=id=>Object.keys(S.T).find(p=>S.T[p]===id);
const temps=()=>S.t+(S.etat==='joue'?(performance.now()-S.h0)/1000:0);
const arrete=()=>{S.t=temps();S.h0=performance.now()};
const mmss=s=>{s=Math.floor(s);return String(s/60|0).padStart(2,'0')+':'+String(s%60).padStart(2,'0')};
const minute=()=>Math.floor(temps()/60)+1;
const pilote=()=>S.vue==='pilote',saisie=()=>S.vue==='saisie',place=()=>S.vue==='placer'||saisie()&&PF.rendu.libre(),agit=()=>place()||pilote();
const attend=id=>S.att.some(a=>a.e===id||a.s===id);
const buts=i=>S.ev.filter(e=>e.k===(i?'contre':'but')).length;
/* le score après chaque but, pour le journal */
const suivi=()=>{let a=0,b=0;S.ev.forEach(e=>{if(e.k==='but')a++;else if(e.k==='contre')b++;e.sc=`${a} – ${b}`})};
/* les repères « passage.série » de l'appli : combien de fois le joueur est passé sur le banc, puis le numéro de la série de changements */
const COULEURS=['#42a5f5','#ffa726','#ab47bc','#26a69a','#ef5350','#d4e157','#ec407a','#8d6e63','#5c6bc0','#ffee58','#26c6da','#9ccc65'];
function reperes(){
 const fois={},series={},der={},M={};let c=-1,v=null;
 S.ev.filter(e=>e.k==='change').forEach(e=>{if(e.v!==v){v=e.v;c++}const r=fois[e.s]=(fois[e.s]||0)+1;if(der[r]!==e.v){der[r]=e.v;series[r]=(series[r]||0)+1}
  M[e.s]=e.rp={t:r+'.'+series[r],c:COULEURS[c%12]};if(!fois[e.e])fois[e.e]=1});
 S.dep.forEach(id=>{if(!M[id])M[id]={t:'1.0',c:'#ffb020'}});reperesDe=M}
/* les minutes jouées, pour l'affichage sans portraits */
const jouees=id=>{const d=S.ev.filter(e=>e.k==='change'&&e.e===id).pop();return Math.max(0,Math.floor(temps()/60)-(d?d.min-1:0))};

/* une situation repart toujours de son début, l'accueil compris : ce qu'on y a changé la dernière fois est oublié */
function reprend(k){
 if(k.o0){Object.assign(k,k.o0.k);Object.assign(k.fi,k.o0.f)}else if(k.live)k.o0={k:Object.assign({},k),f:Object.assign({},k.fi)}
 if(k.fi.v0===undefined)k.fi.v0=!!k.fi.verrou;k.fi.verrou=k.fi.v0}
function prepare(k){
 quitte();K=k;sel=null;N={};const l=k.live;if(!l){S=null;return}
 J={};l.joueurs.forEach(([n,i,g])=>J[n]={n,i,g});const T={};(l.onze||'').split('|').filter(Boolean).forEach(x=>{const[p,n]=x.split(':');T[p]=n});
 S={vue:l.vue,etat:l.etat||'avant',mi:l.mi||1,t:l.t||0,h0:performance.now(),duree:l.duree||90,sys:l.sys||'4-2-1-3',T,B:(l.banc||l.joueurs.map(x=>x[0]).filter(n=>!Object.values(T).includes(n))).slice(),ev:(l.ev||[]).map(e=>Object.assign({},e)),att:[],dep:(l.dep||[]).slice(),inconnus:l.inconnus||[],noms:l.noms,r:PF.rendu.etat(l),coupe:l.coupe?{h0:performance.now()-15e3,n:l.coupe}:null};
 S.ev.forEach((e,i)=>e.id=i+1);S.n=S.ev.length;suivi();reperes();(l.att||[]).forEach(([e,s])=>prevoir(e,s))}

/* ---------- ce qui est affiché ------------------------------------------------------------------------ */
const fait=h=>{const t=document.createElement('template');t.innerHTML=h.trim();return t.content.firstElementChild};
/* une liste de blocs [clé, dessin, mise à jour] : ceux qui restent ne sont pas refaits */
function zone(par,L){
 const la=new Map([...par.children].map(n=>[n.dataset.z,n]));
 L.forEach(([z,h,maj],i)=>{let n=la.get(z);la.delete(z);if(!n||n.h!==h){const m=fait(h);m.dataset.z=z;m.h=h;if(n)n.remove();n=m}if(par.children[i]!==n)par.insertBefore(n,par.children[i]||null);if(maj)maj(n)});
 la.forEach(n=>n.remove())}
const rond=(l,i,t,x='')=>`<button class="rd ${x}" data-l="${l}" type="button"><i>${ico(i)}</i><span>${t}</span></button>`;

const REG=()=>`<section class="bloc reg" aria-label="Avant le match"><label class="cs"><span>Durée (min)</span><input id="dur" inputmode="numeric" maxlength="3" value="${S.duree}"></label><button class="cs" data-l="systeme" type="button"><span>Système</span><b></b>${ico('bas')}</button>${rond('ajouter','ajoute','Ajouter')}${rond('retirer','retire','Retirer')}</section>`;
const SCO=()=>{const q=K.dehors?[1,0]:[0,1],p=pilote(),nom=i=>K.eq[K.dehors?1-i:i]; /* i : 0 ton équipe, 1 l'adversaire */
 return`<section class="bloc sco" aria-label="Score"><div class="ho"><b></b><span></span><div class="tp"><i></i><u>${BALLE}</u></div></div>
<div class="eq2">${q.map(i=>`<p>${nom(i)}</p>`).join('')}${q.map(i=>`<div class="lg">${p?`<button class="pm" data-l="moins" data-i="${i}" type="button" aria-label="Retirer un but à ${nom(i)}">${ico('moins')}</button>`:''}<b class="n" data-i="${i}"></b>${p?`<button class="pm" data-l="plus" data-i="${i}" type="button" aria-label="But pour ${nom(i)}">${ico('plus')}</button>`:''}</div>`).join('')}<span class="tr" aria-hidden="true">–</span></div>
${p?`<div class="cm">${rond('mitemps','sifflet','Mi-temps')}${rond('fin','drapeau','Fin','fin')}${rond('pause','pause','Pause')}${rond('journal','journal','Journal')}${rond('systeme','compo','')}${rond('suite','suite','Plus')}</div>`:''}</section>`};
/* le score, le chrono et les six boutons */
function score(n){
 n.classList.toggle('joue',S.etat==='joue');PF.mot($('.ho span',n),PERIODE());heure(n);
 $$('.n',n).forEach(b=>{const v=String(buts(+b.dataset.i)),av=+b.dataset.v;PF.mot(b,v,+v<av?-3:3)});
 if(!pilote())return;$$('.pm[data-l=moins]',n).forEach(b=>b.disabled=!buts(+b.dataset.i));
 const f=S.etat==='fini',at=S.att.length>0,q=l=>$(`.rd[data-l=${l}]`,n);q('mitemps').disabled=f||S.mi===2||S.etat==='mitemps';q('fin').disabled=f;$$('.pm',n).forEach(b=>{if(f)b.disabled=true});
 const p=q('pause'),t=S.etat==='mitemps'?'Reprise':S.etat==='pause'?'Reprendre':'Pause';p.disabled=f;if(p.v!==t){p.v=t;$('i',p).innerHTML=ico(t==='Pause'?'pause':'play');$('span',p).textContent=t}
 const j=$('i',q('journal')),e=$('em',j),nb=S.ev.length;if(!nb){if(e)e.remove()}else if(!e)j.insertAdjacentHTML('beforeend',`<em data-v="${nb}">${nb}</em>`);else PF.mot(e,String(nb));q('journal').setAttribute('aria-label',`Journal, ${nb} événement${nb>1?'s':''}`);
 const y=q('systeme');y.disabled=f||at;PF.mot($('span',y),sys2(S.sys))}
/* le chrono, une fois par seconde, et le ballon sur sa ligne */
function heure(n){
 const t=temps(),p=PF.clamp(t/(S.duree*60));$('.ho b',n).textContent=mmss(t);if(n.p===undefined||Math.abs(p-n.p)>4e-4){$('.tp',n).classList.toggle('saut',n.p!==undefined&&Math.abs(p-n.p)>.01);n.p=p;$('.tp i',n).style.transform=`scaleX(${p})`;$('.tp u',n).style.transform=`translateX(${p*100}%)`}
 if(S.noms)$$('.ter .jt small',P).forEach(x=>{const v=jouees(x.closest('.jt').dataset.j)+'’';if(x.textContent!==v)x.textContent=v})}
function tic(){
 clearTimeout(bat);if(!P||!P.isConnected||!S||S.etat!=='joue')return;const n=$('.sco',P),c=S.coupe&&$('[data-z=net]',P);if(n)heure(n);if(c)coupure(c);bat=setTimeout(tic,1000-(temps()%1)*1000+8)}
function quitte(){clearTimeout(bat);P=null;const m=$('.toast',stage());if(m)m.style.bottom=m.style.width=''}

/* sans réseau : le compte à rebours et les saisies gardées, avec les mots de l'appli */
const saisies=(n,un,des)=>n>1?`${n}\u00a0saisies ${des}`:`${n}\u00a0saisie ${un}`;
function coupure(n){
 const c=S.coupe,r=60-Math.floor((performance.now()-c.h0)/1000),t=c.envoi?saisies(c.n,'en cours d’envoi.','en cours d’envoi.'):`Pas de réseau : ${r>0?`tu restes pilote encore ${r}\u00a0s`:'tu n’es plus pilote, tu reprends la main au retour du réseau si personne ne l’a prise'}.${c.n?'<br>'+saisies(c.n,'gardée, envoyée','gardées, envoyées')+' au retour du réseau.':''}`,q=$('p',n);if(q.v!==t){q.v=t;q.innerHTML=t}}
const garde=()=>{if(S.coupe&&!S.coupe.envoi)S.coupe.n++};
const avis=(i,t,b='',c='')=>`<section class="bloc av2 ${c}">${ico(i)}<p>${t}</p>${b}</section>`;
const message=(a,b,l,t,c='rouge')=>`<section class="bloc seule">${a?`<p>${a}</p>`:''}${b?`<p>${b}</p>`:''}${t?`<button class="${c}" data-l="${l}" type="button">${t}</button>`:''}</section>`;
function hautDe(){
 const v=S.vue,L=[];
 if(v==='personne')return[['m',message('Personne ne pilote le Live','','prendre','Piloter le Live')]];
 if(v==='sanscoach')return[['m',message('Tu ne peux pas lancer le Live','Désigne le coach dans Effectif, ou change « Live : qui le pilote » dans Réglages du club, rubrique « Live : outils du coach ».','designe','Désigner le coach')]];
 if(v==='fini')return[['m','<section class="bloc mot"><p>Le match est terminé. Le compte rendu apparaîtra ici une fois validé.</p></section>']];
 if(v==='saisie')return PF.rendu.haut();
 if(v==='finie')return[];
 if(v==='placer')return[['reg',REG(),n=>PF.mot($('.cs b',n),S.sys.split(' ')[0]+(S.sys.includes(' ')?`<br><em>${S.sys.slice(S.sys.indexOf(' ')+1)}</em>`:''))]];
 if(v==='avantj')return[];
 if(S.coupe)L.push(['net',avis('coupe','','','gr'),coupure]);
 if(v==='autre')L.push(['m',message('Franck pilote déjà le Live','','main','Prendre la main','noir')]);
 if(v==='joueur')L.push(['pil','<p class="pil2">Pilote : Franck</p>']);
 L.push(['sco',SCO(),score]);
 /* un but sans buteur : une ligne par but, comme aujourd'hui */
 if(pilote())S.ev.filter(e=>e.k==='but'&&!e.de&&!e.csc).forEach(e=>L.push(['b'+e.id,avis('ballon',`<span>But à la ${ORD(e.min)} minute</span> <span>buteur à désigner</span>`,`<button class="rouge" data-l="choisir" data-e="${e.id}" type="button">Choisir</button>`)]));
 return L}
/* les faits du match, pour ceux qui regardent : les buts seulement, le dernier en haut */
const fait_=e=>e.k==='contre'?'But adverse':e.csc?'But · CSC adverse':e.de?`But de ${e.de}${e.passe?` · passe ${e.passe}`:''}`:'But · Buteur à désigner';
const LIGNE=(e,x='')=>`<li class="${e.k}">${ico('ballon')}<p>${fait_(e)}<small>${e.sc}</small></p><span class="mi">${e.min}’</span>${x}</li>`;
function basDe(){
 if(saisie()||S.vue==='finie')return PF.rendu.suite();
 if(S.vue!=='joueur'&&S.vue!=='autre')return[];const L=S.ev.filter(e=>e.k!=='change').reverse();
 return[['faits',`<section class="bloc bu fa" aria-label="Faits du match"><button class="tete" data-l="plie" aria-expanded="true" type="button"><h3>Faits du match</h3><span class="nf"></span>${ico('bas')}</button><div class="pli"><ul class="jo2"></ul></div></section>`,n=>{const q=$('.nf',n);PF.mot(q,String(L.length));$('.tete',n).setAttribute('aria-expanded',!S.plie);
  zone($('.jo2',n),L.length?L.map(e=>['e'+e.id,LIGNE(e)]):[['v','<li class="vide">Aucun but pour le moment.</li>']])}]]}

/* un joueur : une seule case pour lui, qui passe du banc au terrain */
function case_(id){
 let n=N[id];const a=agit()||S.vue==='finie';if(n&&n.a!==a)n=null;
 if(!n){n=N[id]=document.createElement(a?'button':'div');n.a=a;n.dataset.j=id;n.className='jt'+(J[id].g?' gb':'');if(a){n.type='button';n.dataset.l='j'}
  n.innerHTML=`<i class="pion" aria-hidden="true">${J[id].i}</i><span class="et">${id}</span>`}
 return n}
function pose(n,id,p){
 const m=S.vue==='pilote'?reperesDe[id]:null;let r=$('.rp',n);
 if(m){if(!r){r=document.createElement('span');r.className='rp';n.append(r)}if(r.v!==m.t){if(r.v!==undefined||n.fini)anime(r,[{transform:'scale(0)'},{transform:'scale(1)'}],{duration:600,easing:getComputedStyle(n).getPropertyValue('--ressort')||'ease'});r.v=m.t;r.textContent=m.t}r.style.setProperty('--cr',m.c)}else if(r)r.remove();
 n.fini=1;n.classList.toggle('prevu',attend(id));
 if(S.noms){const e=$('.et',n);if(!$('small',e))e.insertAdjacentHTML('beforeend',`<small>${jouees(id)}’</small>`)}
 if(agit())n.setAttribute('aria-pressed',!!sel&&sel.j===id);else n.removeAttribute('aria-pressed');n.title='';if(p)n.dataset.p=p;else delete n.dataset.p;if(n.a)n.setAttribute('aria-label',id+(p?', '+p:', banc'));
 /* les buts et les passes ne se voient que chez les joueurs */
 const v=['joueur','autre','finie'].includes(S.vue),nb=S.ev.filter(e=>e.k==='but'&&e.de===id).length,np=S.ev.filter(e=>e.k==='but'&&e.passe===id).length;
 for(const[c,x,d]of[['bt',nb,BALLE],['pd',np,CRAMPON]]){let q=$('.'+c,n);if(!v||!x){if(q)q.remove();continue}if(!q){q=document.createElement('span');q.className=c;n.append(q)}if(q.v!==x){const neuf=q.v===undefined&&!n.vu;q.v=x;q.innerHTML=d+(x>1?`<b>${x}</b>`:'');if(!neuf)rebond(q,S.vague?160*S.vague+++380:0)}}
 PF.rendu.couronne(n,id,p);n.vu=1}
const rebond=(q,delay=0)=>anime(q,[{transform:'translateY(-46px) scale(1.5)',opacity:0},{offset:.3,transform:'translateY(0) scale(1.150,.85)',opacity:1},{offset:.5,transform:'translateY(-13px)'},{offset:.7,transform:'translateY(0) scale(1.080,.92)'},{offset:.84,transform:'translateY(-4px)'},{transform:'none'}],{duration:900,delay,fill:'backwards',easing:'ease-in-out'});
function jeu(){
 const B=$('.lb',P),T=$('.ter',P),Q=$('.places',P),seuls=S.vue==='placer'||S.vue==='sanscoach'||!!S.noms;
 PF.mot($('.nb',P),String(S.B.length));B.replaceChildren(...S.B.map(id=>{const n=case_(id);pose(n,id);n.style.left=n.style.top='';return n}));
 $('.banc',P).classList.toggle('seuls',seuls);T.classList.toggle('seuls',seuls);
 const D=S.vue==='sanscoach'?[]:postes(),ici=[];
 D.forEach(p=>{const[x,y]=coord(S.sys,p),id=S.T[p];let n;if(id){n=case_(id);pose(n,id,p)}else if(S.inconnus.includes(p))n=$(`.inc[data-p=${p}]`,Q)||fait(`<div class="inc" data-p="${p}" role="img" aria-label="${p}, nom inconnu"><i>—</i></div>`);else if(place()){n=$(`.po[data-p=${p}]`,Q)||fait(`<button class="po" data-l="p" data-p="${p}" type="button" aria-label="${p}, poste libre"><i>${ico('plus')}${p}</i></button>`);n.setAttribute('aria-pressed',!!sel&&sel.p===p)}else return;n.style.left=x+'%';n.style.top=y+'%';ici.push(n)});
 [...Q.children].forEach(n=>{if(!ici.includes(n))n.remove()});ici.forEach(n=>{if(n.parentNode!==Q)Q.append(n)});
 const b=$('.pb',P),h=pilote()?'<button class="noir" data-l="ajouter" type="button">Ajouter</button><button class="noir" data-l="retirer" type="button">Retirer</button>':'';if(b.v!==h){b.v=h;b.innerHTML=h}$$('button',b).forEach(x=>x.disabled=S.att.length>0);
 marque();etiquettes()}
/* ce qui est touché passe au rouge, là où il peut aller s'entoure de blanc */
function marque(){
 if(!P||!$('.jeu',P))return;$$('.jt[aria-pressed]',P).forEach(n=>n.setAttribute('aria-pressed',!!sel&&sel.j===n.dataset.j));$$('.po',P).forEach(n=>n.setAttribute('aria-pressed',!!sel&&sel.p===n.dataset.p));
 const surT=!!sel&&(!!sel.p||!!poste(sel.j));$('.ter',P).classList.toggle('vise',!!sel&&!!sel.j);$('.banc',P).classList.toggle('vise',surT)}
/* les noms sur la pelouse : toujours la même taille. Quand un nom en gêne un autre, il s'écarte ou se rapproche de son rond ; si ça ne suffit pas,
   un nom composé prend deux lignes, ou un nom passe au-dessus de son rond. La taille d'un nom n'est mesurée qu'une fois : le reste n'est que du calcul.
   Une façon d'écrire un nom : deux lignes ou une, au-dessus ou dessous, décalé de tant, et ce que ça coûte (la moins chère qui ne gêne personne gagne) */
const TAILLES=new Map(),RONDS=[[0,0,0,0],[0,0,8,3],[1,0,0,5],[1,0,8,8],[0,1,0,30],[1,1,0,34]],SEULS=[0,1].flatMap(l=>[0,12,-12,26,-26].map(s=>[l,0,s,5*l+Math.abs(s)/2+(Math.abs(s)>12?12:0)]));
function etiquettes(){
 const T=$('.ter',P),W=T.clientWidth,H=T.clientHeight,L=$$('.jt',T),seuls=T.classList.contains('seuls'),FORMES=seuls?SEULS:RONDS;if(!W)return;
 /* sur un petit téléphone, le terrain est plus petit : les ronds aussi, un peu */
 const R=PF.clamp(Math.round(17+(W-242)/9),17,20),A=R+2;P.style.setProperty('--p',2*R+'px');
 const cle=n=>(seuls?'s':'r')+$('.et',n).textContent,lit=n=>{const e=$('.et',n);return[e.offsetWidth,e.offsetHeight]},neufs=L.filter(n=>!TAILLES.has(cle(n)));
 if(neufs.length){neufs.forEach(n=>n.classList.remove('deux'));const un=neufs.map(lit);neufs.forEach(n=>n.classList.toggle('deux',/[\s-]/.test(n.dataset.j.trim())));const de2=neufs.map(lit);neufs.forEach((n,i)=>TAILLES.set(cle(n),[un[i],n.classList.contains('deux')?de2[i]:null]))}
 const B=L.map(n=>{const x=parseFloat(n.style.left)/100*W,c=parseFloat(n.style.top)/100*H,rp=!!$('.rp',n),bt=!!$('.bt',n),pd=!!$('.pd',n),co=!!$('.cou',n),
   /* le ballon et la chaussure sont à gauche du rond ; tout au bord du terrain, ils passent à droite pour ne pas être coupés */
   g=co?14:11,lm=(q,l)=>$(q+' b',n)?l+9:l,wb=bt?lm('.bt',21):0,wp=pd?lm('.pd',28):0,dr=x-g-Math.max(wb,wp)<2,cote=l=>dr?[x+g-2,x+g+Math.min(l,30)]:[x-g-l,x-g+2];n.classList.toggle('dr',dr&&(bt||pd));
  /* o : les cases que les autres noms doivent laisser libres : son repère, ses buts, ses passes, sa couronne */
  return{n,t:TAILLES.get(cle(n)),x,c,rp,bt,co,o:seuls?rp?[[0,0,0,0]]:[]:[rp&&[x+4,x+34,c-R-7,c-R+15],bt&&[...cote(wb),c-R-6,c-R+16],pd&&[...cote(wp),c+R-19,c+R+4],co&&[x-14,x+14,c-R-15,c-R+4]].filter(Boolean),f:0,dx:0}});
 const borne=b=>{const m=Math.max(0,b.w/2-5);b.dx=PF.clamp(PF.clamp(b.dx,-m,m),5-b.x+b.w/2,W-5-b.x-b.w/2);b.l=b.x+b.dx-b.w/2;b.r=b.l+b.w;if(seuls&&b.rp){const o=b.o[0],m=b.l+b.w/2;o[0]=m-15;o[1]=m+15;o[2]=b.y+b.h;o[3]=b.y+b.h+21}};
 const forme=b=>{const[l,h,s]=FORMES[b.f];[b.w,b.h]=b.t[l];b.y=PF.clamp(seuls?b.c-b.h/2-s:h?b.c-b.h-R-(b.co?17:b.rp||b.bt?8:3):b.c+R+3-s,3,H-3-b.h-(seuls&&b.rp?19:0));b.dx=0;borne(b)};
 const aire=(a,l,r,t,s)=>{const x=Math.min(a.r,r)-Math.max(a.l,l),y=Math.min(a.y+a.h,s)-Math.max(a.y,t);return x>0&&y>0?x*y:0};
 /* de combien le nom de a mord sur le rond de b */
 const mord=(a,b)=>A-Math.hypot(PF.clamp(b.x,a.l,a.r)-b.x,PF.clamp(b.c,a.y,a.y+a.h)-b.c);
 const gene=(a,b)=>{let s=aire(a,b.l-3,b.r+3,b.y-1,b.y+b.h+1)/2;for(const o of b.o)s+=aire(a,o[0],o[1],o[2],o[3]);if(!seuls){const e=mord(a,b);if(e>0)s+=e*e*3}return s};
 const ecarte=(a,l,r)=>{const u=r-a.l,v=a.r-l;if(u<=.5||v<=.5||Math.min(u,v)>18)return 1;const av=a.dx;a.dx+=u<v?u:-v;borne(a);return Math.abs(a.dx-av)<=.5};
 const pousse=()=>{for(let k=0,ok=0;k<12&&!ok;k++){ok=1;
  for(let i=0;i<B.length;i++)for(let j=i+1;j<B.length;j++){const a=B[i],b=B[j];if(a.y>=b.y+b.h+1||b.y>=a.y+a.h+1)continue;const t=Math.min(a.r,b.r)-Math.max(a.l,b.l)+3;if(t>.5){const s=a.x<=b.x?1:-1;a.dx-=s*t/2;b.dx+=s*t/2;borne(a);borne(b);ok=0}}
  for(const a of B)for(const b of B)if(a!==b){for(const o of b.o)if(a.y<o[3]&&a.y+a.h>o[2]&&!ecarte(a,o[0],o[1]))ok=0;
   if(!seuls){const y=PF.clamp(b.c,a.y,a.y+a.h)-b.c;if(y<A&&y>-A){const h=Math.sqrt(A*A-y*y);if(!ecarte(a,b.x-h,b.x+h))ok=0}}}}};
 const range=()=>{for(const b of B){forme(b);b.g=0}pousse();let s=0;for(const a of B){s+=FORMES[a.f][3];for(const b of B)if(a!==b){const v=gene(a,b);s+=v;a.g+=v;b.g+=v}}return s};
 const cherche=()=>{let v=range();for(let k=0;k<10&&v>4;k++){const C=B.filter(b=>b.g>4);if(!C.length)break;let q=null,m=v-1,f=0;for(const a of C){const f0=a.f;for(let e=0;e<FORMES.length;e++)if(e!==f0&&(a.t[1]||!FORMES[e][0])){a.f=e;const t=range();if(t<m){m=t;q=a;f=e}}a.f=f0}if(!q){range();break}q.f=f;v=range()}return v};
 /* deuxième essai, en partant des noms composés sur deux lignes : on garde le meilleur */
 const v=cherche();if(B.some(b=>b.g>4)){const f1=B.map(b=>b.f),d=FORMES.findIndex(f=>f[0]);B.forEach(b=>{b.f=b.t[1]?d:0});if(cherche()>=v){B.forEach((b,i)=>{b.f=f1[i]});range()}}
 B.forEach(b=>{const st=b.n.style;b.n.classList.toggle('deux',!!FORMES[b.f][0]);st.setProperty('--dx',Math.round(b.dx)+'px');st.setProperty('--dy',Math.round(seuls?b.y+b.h/2-b.c:b.y-b.c-R-3)+'px');st.setProperty('--dh',Math.round((b.h-24)/2)+'px');st.setProperty('--rx',Math.min(0,Math.floor(W-38-b.x))+'px')})}

function dessine(){
 if(!P||!S)return;zone($('.lh',P),hautDe());const g=$('.jeu',P);if(g){g.hidden=saisie()&&S.r.volet==='faits';if(!g.hidden)jeu()}zone($('.lz',P),basDe());if(!P.classList.contains('net'))PF.fiche.bas()}
/* le contraste d'une couleur écrite sur une autre : les initiales prennent la deuxième couleur du maillot si on les lit bien */
const lum=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255).map(v=>v<=.03928?v/12.920:((v+.055)/1.055)**2.4).reduce((s,v,i)=>s+v*[.2126,.7152,.0722][i],0);
const contraste=(a,b)=>{const x=lum(a),y=lum(b);return(Math.max(x,y)+.05)/(Math.min(x,y)+.05)};
const encre=(c1,c2)=>contraste(c1,c2)>=4.300?c2:contraste(c1,'#ffffff')>contraste(c1,'#0b1210')?'#ffffff':'#0b1210';
function monte(p){
 P=p;F=$('.fi',stage());N={};if(!S){p.innerHTML='';return}
 const sans=['personne','fini'].includes(S.vue),k=PF.maillots()[K.fi.maillot||0],st=p.style;st.setProperty('--c1',k.j.m);st.setProperty('--c2',encre(k.j.m,k.j.f));st.setProperty('--g1',k.g.m);st.setProperty('--g2',encre(k.g.m,k.g.f));
 p.innerHTML=`<div class="lh"></div>${sans?'':`<div class="jeu"><section class="banc" data-l="banc" aria-label="Banc"><h3>Banc <span class="nb"></span></h3><div class="lb"></div><div class="pb"></div></section><section class="ter" aria-label="Terrain">${LIGNES}<div class="places"></div></section></div>`}<div class="lz"></div>`;
 p.classList.add('net');if(!sans)largeur();dessine();void p.offsetWidth;p.classList.remove('net');tic()}
/* le banc est aussi large que son mot le plus long : aucun prénom n'est coupé ni réduit */
function largeur(){
 const s=document.createElement('span');s.style.cssText='position:absolute;visibility:hidden;white-space:nowrap';P.append(s);let w=0;Object.keys(J).forEach(n=>n.split(/(?<=[\s-])/).forEach(m=>{s.textContent=m.trim();w=Math.max(w,s.getBoundingClientRect().width)}));s.remove();P.style.setProperty('--lb',PF.clamp(Math.ceil(w)+22,88,116)+'px')}

/* ---------- le mouvement ------------------------------------------------------------------------------
   On note où est chacun, on change, on regarde où il est arrivé, puis il y va en glissant : de simples déplacements, confiés au téléphone */
const centre=n=>{const q=$('.pion',n),r=(q&&q.offsetWidth?q:$('.et',n)).getBoundingClientRect();return{x:r.left+r.width/2,y:r.top+r.height/2}};
function bouge(change,D=560){
 const n0=S.att.length,suit=()=>{change();if(saisie())S.r.sale=1;dessine();if(S.att.length>n0)cadre(1)};fige();
 if(!P||PF.still||!$('.jeu',P)){suit();return}
 const blocs=()=>[...$$('.fw,.og',F),...$('.lh',P).children,$('.jeu',P),...$('.lz',P).children],E='cubic-bezier(.45,.05,.15,1)',avB=new Map(blocs().filter(n=>n.offsetHeight).map(n=>[n,n.getBoundingClientRect()])),av=new Map(),vu=$('.jeu',P).offsetHeight>0;
 const ban=$('.banc',P),hb=ban.offsetHeight,rouge=sel&&sel.j,seuls=$('.ter',P).classList.contains('seuls'),pere=n=>n.closest('.ter,.lb'),coins=()=>new Map(['.ter','.lb'].map(q=>{const n=$(q,P);return[n,n.getBoundingClientRect()]}));
 let C=coins();if(vu)$$('.jt',P).forEach(n=>{const p=pere(n),c=centre(n),r=C.get(p);av.set(n.dataset.j,{p,x:c.x,y:c.y,rx:c.x-r.left,ry:c.y-r.top})});const po=new Set($$('.po',P).map(n=>n.dataset.p)),vides=new Map($$('.po',P).map(n=>[n.dataset.p,n]));
 suit();C=coins();const ap=new Map($$('.jt',P).map(n=>[n,centre(n)]));
 /* les blocs glissent, les nouveaux apparaissent */
 blocs().forEach(n=>{const a=avB.get(n);if(!n.offsetHeight)return;if(!a){anime(n,[{opacity:0,transform:'translateY(-14px)'},{opacity:1,transform:'none'}],{duration:420});return}const y=a.top-n.getBoundingClientRect().top;if(Math.abs(y)>1)anime(n,[{transform:`translateY(${y}px)`},{transform:'none'}],{duration:D,easing:E})});
 /* un bloc retiré s'efface là où il était, sous les autres */
 const cf=F.getBoundingClientRect();avB.forEach((r,n)=>{if(n.isConnected||!n.classList.contains('bloc'))return;Object.assign(n.style,{position:'absolute',left:r.left-cf.left+'px',top:r.top-cf.top+'px',width:r.width+'px',margin:0,pointerEvents:'none'});F.prepend(n);const a=anime(n,[{opacity:1,transform:'none'},{opacity:0,transform:'scale(.96)'}],{duration:260,easing:'ease-in',fill:'forwards'}),f=()=>n.remove();a.onfinish=a.oncancel=f});
 const h2=ban.offsetHeight;if(hb&&h2&&Math.abs(hb-h2)>1)anime(ban,[{height:hb+'px'},{height:h2+'px'}],{duration:D,easing:E});
 const parait=seuls&&!$('.ter',P).classList.contains('seuls');
 /* une place qui se remplit s'efface sous le nom ; une place qui se libère réapparaît */
 vides.forEach((n,p)=>{if(!n.isConnected&&$('.places',P)&&place()){n.setAttribute('aria-pressed','false');$('.places',P).prepend(n);const a=anime(n,[{opacity:1},{opacity:0,transform:'scale(.6)'}],{duration:D*.72,easing:'ease-in',fill:'forwards'});n.style.pointerEvents='none';const f=()=>n.remove();a.onfinish=a.oncancel=f}});
 if(!vu)return;
 $$('.po',P).forEach(n=>{if(!po.has(n.dataset.p))anime(n,[{opacity:0,transform:'scale(.6)'},{opacity:1,transform:'none'}],{duration:D})});
 const f0=F.getBoundingClientRect(),z=$('.fc',F).getBoundingClientRect(),re=$('.rep',F),vue={haut:z.top,bas:re.hidden?z.bottom:Math.min(z.bottom,re.getBoundingClientRect().top)};let k=0;
 $$('.jt',P).forEach((n,i)=>{const o=av.get(n.dataset.j),p=pere(n),c=ap.get(n)||centre(n),r=C.get(p);if(parait){const q=$('.pion',n);anime(q,[{transform:'scale(0)'},{offset:.6,transform:'scale(1.12)'},{transform:'none'}],{duration:480,delay:D*.5+28*i,easing:'ease-out',fill:'backwards'})}
  if(!o){anime(n,[{opacity:0,transform:'scale(.7)'},{opacity:1,transform:'none'}],{duration:D});return}
  if(o.p===p){const x=o.rx-c.x+r.left,y=o.ry-c.y+r.top;if(Math.abs(x)+Math.abs(y)>1)anime(n,[{transform:`translate(${x}px,${y}px)`},{transform:'none'}],{duration:D,easing:E});return}
  vol(n,o,c,f0,vue,D,E,rouge===n.dataset.j,k++)})}
/* un joueur qui passe du banc au terrain, ou l'inverse, vole au-dessus du reste */
function vol(n,o,c,f0,vue,D,E,rouge,k){
 /* un bout du chemin est hors de l'écran : il part du bord, ou il s'y arrête */
 const bord=u=>PF.clamp(u,vue.haut-10,vue.bas-8),y0=bord(o.y),y1=bord(c.y),loin=y0!==o.y,fuit=y1!==c.y;if(loin&&fuit)return;
 const v=document.createElement('div'),q=$('.pion',n),x=c.x-o.x,y=y1-y0,h=(k%2?1:-1)*Math.min(26,Math.abs(x)*.16+8);v.className='volj'+(q.offsetWidth?'':' seul')+(J[n.dataset.j].g?' gb':'');v.innerHTML=q.outerHTML+`<span class="et">${n.dataset.j}</span>`;v.style.left=o.x-f0.left+'px';v.style.top=y0-f0.top+'px';for(const w of['--c1','--c2','--g1','--g2','--p'])v.style.setProperty(w,P.style.getPropertyValue(w));F.append(v);
 /* le nom seul est écrit plus grand sur le banc que sur la pelouse : il change de taille en route */
 const g=q.offsetWidth?1:1.2,[t0,t1]=n.closest('.ter')?[g,1]:[1,g],a=anime(v,[{transform:`scale(${t0})`,opacity:loin?0:1},{offset:.5,transform:`translate(${x*.5}px,${y*.5+h}px) scale(1.150)`,opacity:1},{transform:`translate(${x}px,${y}px) scale(${t1})`,opacity:fuit?0:1}],{duration:D,easing:E,fill:'forwards'});
 anime($('.et',v),[{backgroundColor:rouge?'#d71932':'#0b0f14'},{offset:.6,backgroundColor:rouge?'#d71932':'#0b0f14'},{backgroundColor:'#0b0f14'}],{duration:D,easing:'linear',fill:'forwards'});
 anime(n,[{opacity:0},{opacity:0}],{duration:D});a.onfinish=a.oncancel=()=>v.remove()}

/* ---------- toucher ----------------------------------------------------------------------------------- */
/* le petit message : toujours au-dessus des boutons du bas, ceux d'une feuille ouverte ou ceux de la bulle, et juste à la taille de son texte */
const dis=t=>{
 PF.toast(t);const m=$('.toast',stage()),v=$('.voile:not([data-fin]) .boite .rouge',stage()),r=v||F&&$('.rep',F),z=v?v.closest('.boite'):stage(),g=document.createRange();m.style.width='';
 m.style.bottom=r&&!r.hidden?z.getBoundingClientRect().bottom-r.getBoundingClientRect().top+10+'px':'';
 g.selectNodeContents(m);m.style.width=Math.ceil(g.getBoundingClientRect().width)+37+'px'};
/* tout le terrain à l'écran : dès qu'un joueur est choisi, ou quand la bulle des changements arrive, la page glisse juste ce qu'il faut.
   Avec net, elle se place sans glisser : le mouvement en cours s'en charge */
let page=[];
const fige=()=>{page.forEach(a=>a.finish());page=[]};
function cadre(net){
 const c=$('.fc',F),t=$('.ter',P),r=$('.rep',F);if(!c||!t||!agit())return;fige();
 let y=-c.scrollTop;for(let n=t;n&&n!==F;n=n.offsetParent)y+=n.offsetTop;
 const z=t.offsetHeight,h=c.offsetTop,b=F.clientHeight-(r.hidden?0:r.offsetHeight+10)-10,d=y+z>b+1?Math.min(y+z-b,y-h):y<h-1&&z<=b-h?y-h-8:0,av=c.scrollTop;
 if(Math.abs(d)<4)return;c.scrollTop=av+d;const e=c.scrollTop-av;if(net||PF.still||!e)return;
 page=[...c.children].map(n=>anime(n,[{transform:`translateY(${e}px)`},{transform:'none'}],{duration:420}))}
/* z : {j: un joueur} ou {p: un poste libre} ou {b: le banc} */
function touche(z){
 const p=z.p||z.j&&poste(z.j);
 if(!sel){if(z.b)return;if(pilote()&&attend(z.j)){dis('Ce joueur fait déjà partie des changements en attente.');return}sel=z;marque();if(z.j)cadre();return}
 const a=sel,pa=a.p||poste(a.j),meme=a.j?a.j===z.j:a.p===z.p;
 if(meme){sel=null;marque();return}
 if(z.b){if(pa&&a.j&&!pilote()){bouge(()=>{sel=null;delete S.T[pa];S.B.push(a.j)});return}sel=null;marque();return}
 /* deux joueurs du banc, ou deux places vides : on change simplement de choix */
 if(!pa&&!p||a.p&&z.p){sel=z;marque();if(z.j)cadre();return}
 if(pilote()){
  if(attend(z.j)){dis('Ce joueur fait déjà partie des changements en attente.');return}
  if(pa&&p){bouge(()=>{sel=null;S.T[pa]=z.j;S.T[p]=a.j});return}
  bouge(()=>{sel=null;prevoir(pa?z.j:a.j,pa?a.j:z.j)},620);return}
 bouge(()=>{sel=null;
  if(pa&&p){const x=S.T[pa],y=S.T[p];delete S.T[pa];delete S.T[p];if(x)S.T[p]=x;if(y)S.T[pa]=y;return}
  const id=pa?z.j:a.j,q=pa||p,v=S.T[q];S.B.splice(S.B.indexOf(id),1);if(v)S.B.push(v);S.T[q]=id})}
/* un changement en attente se voit tout de suite, en pointillés, et ne compte qu'une fois validé.
   Comme dans l'appli, celui qui sort se met à la fin du banc : le premier de la liste attend depuis le plus longtemps */
const banc=()=>S.B=[...S.B0.filter(n=>!S.att.some(a=>a.e===n)),...S.att.map(a=>a.s)];
function prevoir(e,s){const p=poste(s);if(!S.att.length)S.B0=S.B.slice();S.T[p]=e;S.att.push({e,s});banc()}
const annule=a=>{S.T[poste(a.e)]=a.s;S.att=S.att.filter(x=>x!==a);banc()};
function valide(){bouge(()=>{garde();const v=++S.n+1e3,min=minute();S.att.forEach(a=>S.ev.push({id:++S.n,k:'change',min,mi:S.mi,e:a.e,s:a.s,v}));S.att=[];reperes()})}

/* le bas de l'écran : démarrer, ou valider les changements */
const DEM='<div class="dem"><p><span class="tn"></span> <span class="tm"></span> sur 11</p><button class="rouge" data-l="demarre" type="button">Démarrer le match</button></div>',CHG='<div class="chg"><h3></h3><ul></ul><div class="choix"><button class="noir" data-l="annule" type="button">Annuler</button><button class="rouge" data-l="valide" type="button"></button></div></div>';
const bas=()=>!S?'':saisie()?PF.rendu.bas():S.vue==='placer'?DEM:pilote()&&S.att.length?CHG:'';
function basMaj(r){
 const n=Object.keys(S.T).length;if($('.dem',r)){PF.mot($('.tn',r),String(n));$('.tm',r).textContent=n>1?'titulaires':'titulaire'}
 else if($('.chg',r)&&S.att.length){const L=S.att;PF.mot($('h3',r),L.length>1?`${L.length} changements en attente`:'Changement en attente');PF.mot($('.rouge',r),L.length>1?`Valider (${L.length})`:'Valider');
  zone($('ul',r),L.map(a=>[a.e+a.s,`<li>${ico('monte','monte')}<span>${a.e}</span>${ico('descend','descend')}<span>${a.s}</span><button class="noir" data-l="defaire" data-e="${a.e}" type="button" aria-label="Annuler ce changement">${ico('defaire')}</button></li>`]));const u=$('ul',r);u.scrollTop=u.scrollHeight}}

/* ---------- les feuilles et les questions -------------------------------------------------------------- */
const feuille=(t,h,b='')=>PF.fiche.ouvre(`<div class="tt"><h2>${t}</h2>${b||`<button class="cr" data-f="non" type="button" aria-label="Fermer">${ico('close')}</button>`}</div><div class="dl">${h}</div>`,1,'long'),ferme=()=>PF.fiche.ferme(),question=(...a)=>PF.fiche.question(...a);
const ANNULE='<button data-f="non" type="button">Annuler</button>';
function systeme(){
 if(S.att.length){dis('Valide ou annule les remplacements en attente avant de changer de dispositif.');return}
 feuille(S.vue==='placer'?'Système':'Dispositif',`<div class="gr2">${Object.keys(PF.systemes).map(s=>`<button class="noir" data-l="sys" data-s="${s}" aria-pressed="${s===S.sys}" type="button">${s}</button>`).join('')}</div>`);const b=$('.gr2 [aria-pressed=true]',stage()),d=$('.dl',stage());if(b)d.scrollTop=b.offsetTop-d.offsetTop-d.clientHeight/2+25}
/* un nouveau système : chacun va au poste le plus proche du sien, comme dans l'appli */
function change(s){
 const de=S.sys;if(s===de)return;const A=Object.keys(S.T).map(p=>({id:S.T[p],c:coord(de,p),g:J[S.T[p]].g})),Q=PF.systemes[s].split(' ').map(x=>x.split(':')[0]),R=Q.map(p=>coord(s,p));
 const cout=(a,j)=>((a.c[0]-R[j][0])**2+(a.c[1]-R[j][1])**2)/1e4+(a.g&&Q[j]!=='GB'?100:0),memo=new Map();
 const f=(i,m)=>{if(i===A.length)return[0,[]];const k=i*4096+m;if(memo.has(k))return memo.get(k);let b=[1e9,[]];for(let j=0;j<Q.length;j++)if(!(m>>j&1)){const r=f(i+1,m|1<<j),v=cout(A[i],j)+r[0];if(v<b[0])b=[v,[j,...r[1]]]}memo.set(k,b);return b};
 const L=f(0,0)[1];bouge(()=>{sel=null;S.sys=s;S.T={};L.forEach((j,i)=>S.T[Q[j]]=A[i].id)},700);if(pilote())dis(`Dispositif ${s} appliqué.`)}

const noms=(L,l,e)=>L.map(n=>`<button class="noir" data-l="${l}" data-e="${e.id}" data-n="${n}" type="button">${n}</button>`).join(''),tous=()=>alpha([...Object.values(S.T),...S.B]);
const de=id=>S.ev.find(e=>e.id===+id);
const buteur=e=>feuille(`Qui a marqué à la ${ORD(e.min)} minute ?`,`<div class="gr3"><button class="noir tout" data-l="csc" data-e="${e.id}" type="button">${ico('bouclier')}CSC adverse</button>${e.de||e.csc?`<button class="noir tout" data-l="efface" data-e="${e.id}" type="button">Effacer · buteur à désigner plus tard</button>`:''}${noms(tous(),'marque',e)}</div>`,ANNULE);
const passeur=e=>feuille(`Passe décisive sur le but de la ${ORD(e.min)} minute ?`,`<div class="gr3"><button class="noir tout" data-l="passe" data-e="${e.id}" data-n="" type="button">Aucune passe décisive</button>${noms(tous().filter(n=>n!==e.de),'passe',e)}</div>`,ANNULE);
function journal(){
 const trois=e=>`<button class="plus3" data-l="menu" data-e="${e.id}" type="button" aria-label="Corriger">${ico('menu')}</button>`,G=[];
 S.ev.slice().reverse().forEach(e=>{const d=G[G.length-1];if(e.k==='change'&&d&&d[0].v===e.v)d.push(e);else G.push([e])});
 const h=G.map(([e,...r])=>e.k!=='change'?LIGNE(e,trois(e)):`<li class="salve" style="--cr:${e.rp.c}"><ul>${[e,...r].map(x=>`<li class="change"><span class="rp">${x.rp.t}</span><p><span>${ico('monte','monte')}${x.e}</span> <span>${ico('descend','descend')}${x.s}</span></p><span class="mi">${x.min}’</span>${trois(x)}</li>`).join('')}</ul></li>`).join('');
 feuille('Journal du match',h?`<ul class="jo2">${h}</ul>`:'<p class="vide">Aucun événement pour le moment.</p>')}
const menu=e=>feuille('Corriger',`<div class="gr2 un">${e.k==='but'?`<button class="noir" data-l="choisir" data-e="${e.id}" type="button">${e.de||e.csc?'Corriger':'Choisir'} le buteur</button>${e.de?`<button class="noir" data-l="passeur" data-e="${e.id}" type="button">${e.passe?'Corriger':'Ajouter'} la passe décisive</button>`:''}`:''}<button class="noir" data-l="ote" data-e="${e.id}" type="button">Retirer</button></div>`);
/* ajouter, retirer un joueur */
let aj=[];
const RESTE=[['Moussa','MO'],['Élodie','EL'],['Quentin','QU']];
function ajouter(inv){
 const R=RESTE.filter(([n])=>!J[n]);aj=[];
 feuille('Ajouter un joueur',`<p>Tout joueur ajouté ici arrive directement sur le banc.</p><div class="seg"><button data-l="ajouter" data-i="0" aria-pressed="${!inv}" type="button">Effectif</button><button data-l="ajouter" data-i="1" aria-pressed="${!!inv}" type="button">Invité</button></div>${inv?`<label class="champ">Prénom<input id="ip" autocomplete="off" maxlength="24"></label><label class="champ">Nom (optionnel)<input id="in" autocomplete="off" maxlength="30"></label><button class="gard" data-f="gardien" role="switch" aria-checked="false" type="button"><span>Gardien</span><i></i></button>`:R.length?R.map(([n])=>`<button class="coche" data-l="coche" data-n="${n}" role="checkbox" aria-checked="false" type="button"><span>${n}</span><i>${ico('check')}</i></button>`).join(''):'<p>Tous les joueurs disponibles sont déjà dans la composition.</p>'}<div class="choix un"><button class="rouge" data-l="surbanc" data-i="${inv?1:0}" type="button">Ajouter au banc</button></div>`)}
function surBanc(inv){
 if(inv){const v=s=>$(s,stage()).value.replace(/[<>&"|:]/g,'').trim(),n=v('#ip'),o=v('#in');if(!n){dis('Sélectionne un invité ou renseigne son prénom.');return}let id=n;while(J[id])id+=' ';J[id]={n:id,i:(n[0]+(o?o[0]:n[1]||'')).toUpperCase(),g:$('.gard',stage()).getAttribute('aria-checked')==='true'};aj=[id]}
 if(!aj.length){dis('Sélectionne au moins un joueur de l’effectif.');return}const L=aj;ferme();L.forEach(n=>{if(!J[n])J[n]={n,i:RESTE.find(r=>r[0]===n)[1]}});
 bouge(()=>{S.B.push(...L);if(pilote()){S.dep=[...S.dep,...L];reperes()}largeur()});dis(L.length>1?`${L.length} joueurs ajoutés directement sur le banc.`:'Joueur ajouté directement sur le banc.')}
function retirer(){
 const p=pilote(),g=(t,L)=>L.length?`<p class="st">${t}</p><div class="gr2">${alpha(L).map(n=>`<button class="noir" data-l="sort" data-n="${n}" type="button">${n}</button>`).join('')}</div>`:'';
 feuille('Retirer un joueur',(p?'<p>Pendant le match, seuls les joueurs du banc peuvent être retirés. Un joueur du terrain sort par un remplacement.</p>':'')+((p?'':g('Terrain',Object.values(S.T)))+g('Banc',S.B)||'<p>Aucun joueur à retirer.</p>'))}

/* le coup d'envoi : les noms prennent leur rond, le ballon part sur sa ligne */
function demarre(){
 const n=Object.keys(S.T).length;if(!n){PF.fiche.ouvre('<h2>Aucun titulaire sur le terrain</h2><p>Place au moins un joueur sur le terrain avant de démarrer : sans titulaire, le compte rendu serait refusé.</p><div class="choix un"><button class="rouge" data-f="non" type="button">Corriger</button></div>');return}
 question('Démarrer le match ?',n>1?'':'Il n’y a qu’un seul titulaire sur le terrain. Démarrer quand même ?','Démarrer',()=>{
  sel=null;K.fi.verrou=1;S.dep=S.B.slice();S.ev=[];S.t=0;S.h0=performance.now();bouge(()=>{S.vue='pilote';S.etat='joue';S.mi=1;reperes()},700);const c=$('.fc',F);if(c.scrollTop>60&&!PF.still)c.scrollTo({top:0,behavior:'smooth'});tic()},'Corriger')}
function etat(e){arrete();if(e==='mitemps')S.etat=e;else{if(e==='reprise'){S.mi=2;S.t=S.duree*30;e='joue'}S.etat=e}S.h0=performance.now();bouge(()=>{});tic()}

const L={
 j:b=>S.vue==='finie'?PF.rendu.joueur(b.dataset.j):touche({j:b.dataset.j}),p:b=>touche({p:b.dataset.p}),banc:()=>touche({b:1}),systeme,ajouter:b=>ajouter(b&&b.dataset.i==='1'),retirer,demarre,journal,
 sys(b){ferme();change(b.dataset.s)},
 plus(b){const i=+b.dataset.i;bouge(()=>{garde();S.ev.push({id:++S.n,k:i?'contre':'but',min:minute(),mi:S.mi});suivi()})},
 moins(b){const k=+b.dataset.i?'contre':'but',e=S.ev.filter(x=>x.k===k).pop();if(e)bouge(()=>{garde();S.ev=S.ev.filter(x=>x!==e);suivi()})},
 mitemps:()=>question('Mi-temps ?','','Mi-temps',()=>etat('mitemps')),pause:()=>etat(S.etat==='mitemps'?'reprise':S.etat==='pause'?'joue':'pause'),
 fin:()=>question('Fin du match ?','Le chrono s’arrête et le score final est enregistré.','Terminer le match',()=>{arrete();S.etat='fini';S.vue='saisie';S.att.slice().forEach(annule);monte(P);PF.fiche.bas();anime(P,[{opacity:0},{opacity:1}],{duration:300})}),
 plie(b){S.plie=b.getAttribute('aria-expanded')==='true';b.setAttribute('aria-expanded',!S.plie)},
 suite:()=>feuille('Plus','<div class="gr2 un"><button class="noir" data-l="zero" type="button">Remise à 0</button></div><p>Efface le chrono, les buts et les changements.</p>'),
 zero:()=>question('Recommencer le match ?','Le chrono revient à zéro, et les buts et changements de ce Live sont effacés.','Tout effacer',()=>bouge(()=>{S.att.slice().forEach(annule);S.ev=[];S.t=0;S.h0=performance.now();S.mi=1;S.etat='joue';S.dep=S.B.slice();reperes()})),
 choisir:b=>buteur(de(b.dataset.e)),passeur:b=>passeur(de(b.dataset.e)),menu:b=>menu(de(b.dataset.e)),
 marque(b){const e=de(b.dataset.e);bouge(()=>{garde();e.de=b.dataset.n;e.csc=0;if(e.passe===e.de)e.passe=''});passeur(e)},
 passe(b){const e=de(b.dataset.e);e.passe=b.dataset.n;ferme()},csc(b){const e=de(b.dataset.e);ferme();bouge(()=>{e.csc=1;e.de=e.passe=''})},efface(b){const e=de(b.dataset.e);ferme();bouge(()=>{e.csc=0;e.de=e.passe=''})},
 ote(b){const e=de(b.dataset.e);question(e.k==='change'?'Retirer ce remplacement ?':'Retirer ce but ?','','Retirer',()=>bouge(()=>{S.ev=S.ev.filter(x=>x!==e);if(e.k==='change'){const A=S.att.slice();A.forEach(annule);const p=poste(e.e),i=S.B.indexOf(e.s);if(p&&i>=0){S.T[p]=e.s;S.B.splice(i,1);S.B.push(e.e)}A.forEach(a=>{if(poste(a.s)&&S.B.includes(a.e))prevoir(a.e,a.s)})}suivi();reperes()}))},
 coche(b){const n=b.dataset.n,on=!aj.includes(n);aj=on?[...aj,n]:aj.filter(x=>x!==n);b.setAttribute('aria-checked',on);$('.rouge',b.closest('.boite')).textContent=aj.length>1?`Ajouter ${aj.length} joueurs au banc`:'Ajouter au banc'},
 surbanc:b=>surBanc(b.dataset.i==='1'),
 sort(b){const n=b.dataset.n;question(`Retirer ${n} ?`,'','Retirer',()=>{bouge(()=>{const p=poste(n);if(p)delete S.T[p];S.B=S.B.filter(x=>x!==n);delete J[n];delete N[n]});dis(`${n} retiré du match.`)})},
 defaire(b){const a=S.att.find(x=>x.e===b.dataset.e);if(a)bouge(()=>annule(a))},annule:()=>bouge(()=>S.att.slice().reverse().forEach(annule)),valide,
 prendre(){S.vue='placer';monte(P);entree()},main:()=>question('Prendre la main ?','','Prendre la main',()=>{S.vue='pilote';monte(P);entree()}),designe:()=>PF.fiche.montre('effectif')};
const entree=()=>{PF.fiche.bas();[...P.children].forEach((n,i)=>anime(n,[{opacity:0,transform:'translateY(16px)'},{opacity:1,transform:'none'}],{duration:420,delay:50*i,fill:'backwards'}))};
function clic(e){const b=e.target.closest('[data-l]');if(!b||!S||b.disabled)return false;const f=L[b.dataset.l]||PF.rendu.L[b.dataset.l];if(!f)return false;if(gliss.fin&&performance.now()-gliss.fin<350)return true;f(b);return true}
function duree(v){const n=Math.round(+v);if(!(n>=10&&n<=130)){dis('Entre un temps de jeu valide.');const i=$('#dur',P);if(i)i.value=S.duree;return}S.duree=n;const r=$('.reg',P);if(r)r.h=REG()}

/* ---------- glisser un joueur : appui long, comme dans l'appli -------------------------------------------- */
const gliss={};
function lache(){clearTimeout(gliss.t);if(gliss.v){gliss.v.remove();gliss.v=null;$$('.jt',P||F).forEach(n=>n.style.opacity='')}gliss.n=null}
function prend(e){
 lache();if(!P||!S||!agit()||e.button)return;const n=e.target.closest('.jt');if(!n||!P.contains(n)||n.disabled)return;Object.assign(gliss,{n,x:e.clientX,y:e.clientY,souris:e.pointerType==='mouse'});if(!gliss.souris)gliss.t=setTimeout(()=>leve(),280)}
function leve(){
 const n=gliss.n,id=n&&n.dataset.j;if(!n||gliss.v||pilote()&&attend(id)){gliss.n=null;return}sel={j:id};marque();cadre();
 const v=gliss.v=document.createElement('div'),q=$('.pion',n);v.className='volj pris'+(q.offsetWidth?'':' seul')+(J[id].g?' gb':'');v.innerHTML=q.outerHTML+`<span class="et">${id}</span>`;for(const w of['--c1','--c2','--g1','--g2','--p'])v.style.setProperty(w,P.style.getPropertyValue(w));F.append(v);n.style.opacity='.25';suitDoigt(gliss.x,gliss.y)}
function suitDoigt(x,y){const f=F.getBoundingClientRect();gliss.v.style.left=x-f.left+'px';gliss.v.style.top=y-f.top-(gliss.souris?0:34)+'px'}
function traine(e){if(!gliss.n)return;const d=Math.hypot(e.clientX-gliss.x,e.clientY-gliss.y);if(!gliss.v){if(gliss.souris&&d>6)leve();else if(!gliss.souris&&d>9)lache();if(!gliss.v)return}suitDoigt(e.clientX,e.clientY)}
function depose(e){
 if(!gliss.v){lache();return}const y=e.clientY-(gliss.souris?0:34),b=document.elementFromPoint(e.clientX,y),z=b&&b.closest('.jt,.po,.banc');lache();gliss.fin=performance.now();
 if(!z||!P.contains(z)||z.dataset.j&&sel&&z.dataset.j===sel.j){sel=null;marque();return}const av=sel;touche(z.classList.contains('jt')?{j:z.dataset.j}:z.classList.contains('po')?{p:z.dataset.p}:{b:1});if(sel&&sel!==av||z.classList.contains('banc')){sel=null;marque()}}
addEventListener('pointerdown',prend);addEventListener('pointermove',traine);addEventListener('pointerup',depose);addEventListener('pointercancel',lache);
document.addEventListener('touchmove',e=>{if(gliss.v&&e.cancelable)e.preventDefault()},{passive:false});
document.addEventListener('contextmenu',e=>{if(e.target.closest&&e.target.closest('.jeu'))e.preventDefault()});
addEventListener('change',e=>{if(e.target.id==='dur')duree(e.target.value)});addEventListener('focusin',e=>{if(e.target.id==='dur')e.target.select()});addEventListener('keydown',e=>{if(e.key==='Enter'&&e.target.id==='dur')e.target.blur()});

/* ---------- essayer, depuis la page : ce qui arrive pendant qu'on regarde --------------------------------- */
const hasard=T=>T[Math.random()*T.length|0];
const GESTES={
 onze(){const Q=postes().filter(p=>!S.T[p]);if(!Q.length)return;const G=S.B.find(n=>J[n].g),ordre=Q.map(p=>[p,(K.live.modele||{})[p]]).map(([p,n])=>[p,n&&S.B.includes(n)?n:p==='GB'&&G||null]);const suite=()=>{const x=ordre.shift();if(!x||!P||S.vue!=='placer')return;const n=x[1]&&S.B.includes(x[1])?x[1]:S.B.find(m=>!J[m].g)||S.B[0];if(!n||S.T[x[0]])return;bouge(()=>{sel=null;S.B.splice(S.B.indexOf(n),1);S.T[x[0]]=n},430);if(PF.still)suite();else setTimeout(suite,260)};suite()},
 but(){const T=Object.keys(S.T).filter(p=>p!=='GB'&&p[0]!=='D').map(p=>S.T[p]),d=hasard(T),p=hasard(T.filter(x=>x!==d));bouge(()=>{S.ev.push({id:++S.n,k:'but',min:minute(),mi:S.mi,de:d,passe:p});suivi()})},
 contre(){bouge(()=>{S.ev.push({id:++S.n,k:'contre',min:minute(),mi:S.mi});suivi()})},
 change(){const p=hasard(Object.keys(S.T).filter(x=>x!=='GB')),i=Math.random()*S.B.length|0,e=S.B[i],s=S.T[p];if(e)bouge(()=>{S.T[p]=e;S.B.splice(i,1);S.B.push(s);S.ev.push({id:++S.n,k:'change',min:minute(),mi:S.mi,e,s,v:S.n+1e3})},640)},
 revient(){const c=S.coupe;if(!c||c.envoi)return;const fin=()=>{if(S&&S.coupe===c&&P)bouge(()=>{S.coupe=null})};if(!c.n){fin();return}c.envoi=1;dessine();setTimeout(fin,1500)}};

/* ---------- l'accueil suit le live : même score, même chrono ----------------------------------------------- */
function rend(){
 if(!S||!K||!['pilote','joueur','autre','placer'].includes(S.vue))return;const e=S.etat;
 if(e==='avant'){Object.assign(K,K.o0.k);return}
 Object.assign(K,{titre:'En direct',live:K.live,court:e==='joue'?1:0,txt:'score',ha:PERIODE(),hb:'chrono',min:[buts(0),buts(1)],mt:S.mi,chrono:undefined});PF.etat(K.id,1);const x=PF.current();if(x){x.sc=[buts(0),buts(1)];x.chrono=temps();x.mt=S.mi;PF.textes();[x.txt.a,x.txt.ha,x.txt.hb]=x.txt.n}}

PF.live={reprend,prepare,monte,quitte,bas,basMaj,clic,rend,get etat(){return S},get actif(){return!!S},geste(g){if(!S||!P||!GESTES[g])return;GESTES[g]();return true},recale(){if(P&&$('.jeu',P))etiquettes()},
 /* ce dont le compte rendu (rendu.js) se sert */
 atelier:{get K(){return K},get S(){return S},get P(){return P},get F(){return F},get J(){return J},get N(){return N},get sel(){return sel},lache(){sel=null},
  zone,fait,rond,avis,bouge,dessine,monte,largeur,cadre,dis,poste,buts,suivi,alpha,rebond,feuille,question,ferme,ANNULE,BALLE,CRAMPON}};
})();
