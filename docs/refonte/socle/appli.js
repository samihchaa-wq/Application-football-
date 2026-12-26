/* appli.js : ce que toutes les pages de l'appli ont en commun. Rien ne se calcule tant que rien ne bouge.
   Un écran = une fonction qui rend { titre, retour, actions, corps, bas, menu, centre, apres } ; PF.page(écran) la montre. Voir LISEZ-MOI. */
(function(){
const $=(s,r=document)=>r.querySelector(s),$$=(s,r=document)=>[...r.querySelectorAll(s)];
const PF=window.PF={$,$$,liste:[],gestes:{},situation(s){this.liste.push(s)},geste(n,f){this.gestes[n]=f}};
const R=document.documentElement,stage=()=>$('#stage');
const ico=PF.ico=(n,c='')=>{if(!ICO[n])throw Error(`l'icône « ${n} » manque : python3 outils/icones.py <écran> ${n}`);return`<svg class="ico ${c}" viewBox="0 -960 960 960" aria-hidden="true"><path d="${ICO[n]}"/></svg>`};
/* un texte écrit par la personne, avant de le montrer */
PF.net=t=>t.replace(/[<>&"]/g,'').trim();

/* --- bouger --------------------------------------------------------------------------------------------
   Le téléphone fait glisser lui-même (transform, opacity) : le code ne dessine jamais image par image. */
PF.still=matchMedia('(prefers-reduced-motion:reduce)').matches;R.classList.toggle('calme',PF.still);
const DOUX='cubic-bezier(.2,.9,.25,1)';
const anime=PF.anime=(el,k,o)=>{if(!PF.still&&el&&el.animate)return el.animate(k,Object.assign({duration:420,easing:DOUX},o))};
/* un texte qui change : le nouveau arrive de bas en haut (sens 1) ou de haut en bas (-1) */
PF.mot=(el,h,sens=1)=>{if(typeof el==='string')el=$(el,stage());if(el.dataset.v===h)return el;const neuf=el.dataset.v===undefined;el.dataset.v=h;el.innerHTML=h;if(!neuf)anime(el,[{opacity:0,translate:`0 ${8*sens}px`},{opacity:1,translate:'0 0'}]);return el};
/* des éléments changent de place, arrivent ou s'en vont : ceux qui restent glissent jusqu'à leur nouvelle place */
PF.glisse=(els,change)=>{const a=els.map(e=>e.getBoundingClientRect());change();els.forEach((e,i)=>{if(!e.isConnected)return;const b=e.getBoundingClientRect(),x=a[i].left-b.left,y=a[i].top-b.top;if((x||y)&&a[i].width&&b.width)anime(e,[{transform:`translate(${x}px,${y}px)`},{transform:'none'}],{duration:480})})};
/* la pastille rouge d'un choix (.og, .seg, .nav) va sous le bouton choisi. En route elle s'étire, puis se pose */
const pose=(p,x,w,sec)=>{const a=p.x0;if(w)p.style.width=w+'px';p.style.transform=`translateX(${x}px)`;p.x0=x;
 if(!sec&&a!==undefined&&a!==x)anime(p,[{transform:`translateX(${a}px)`},{offset:.38,transform:`translateX(${a+(x-a)*.62}px) scale(1.16,.86)`},{offset:.7,transform:`translateX(${x+(x>a?3:-3)}px) scale(.99,1.02)`},{transform:`translateX(${x}px)`}],{duration:430,easing:'cubic-bezier(.3,.7,.3,1)'})};
const pastilles=(r,sec)=>{$$('.og,.seg',r).forEach(o=>{const p=$('.pil',o),b=$('[aria-selected=true]',o);if(!p)return;p.hidden=!b;if(b)pose(p,b.offsetLeft,b.offsetWidth,sec);else p.x0=undefined})};
PF.pastilles=pastilles;

/* --- les morceaux qui reviennent -------------------------------------------------------------------- */
/* PF.onglets([['moi','Moi'],['club','Le club']],'moi') : clic -> geste « onglet » avec b.dataset.v. classe « og » (page) ou « seg » (dans une bulle) */
PF.onglets=(L,v,geste='onglet',cl='og',nom='')=>`<div class="${cl}" role="tablist"${nom&&` aria-label="${nom}"`}><i class="pil"></i>${L.map(([k,t])=>`<button type="button" role="tab" data-f="${geste}" data-v="${k}" aria-selected="${k===v}">${t}</button>`).join('')}</div>`;
PF.choisit=b=>{$$('[role=tab]',b.parentNode).forEach(n=>n.setAttribute('aria-selected',n===b));pastilles(stage())};
/* PF.ligne({ico,nom,dit,etat,f}) : une ligne de liste. Avec f elle se touche et porte un chevron */
PF.ligne=({ico:i,nom,dit='',etat='',f='',v=''})=>{const h=`${i?ico(i):''}<span>${nom}${dit&&`<small>${dit}</small>`}</span>${etat&&`<em>${etat}</em>`}`;return`<li>${f?`<button class="ligne" data-f="${f}"${v&&` data-v="${v}"`} type="button">${h}${ico('suiv','va')}</button>`:`<div class="ligne">${h}</div>`}</li>`};
PF.bulle=(titre,h,couleur='')=>`<section class="bloc bu ${couleur}"${titre?` aria-label="${titre}"`:''}>${titre?`<div class="tete"><h3>${titre}</h3></div>`:''}${h}</section>`;
/* PF.champ({id,nom,type,valeur,aide,remplir}) : remplir = ce que le téléphone peut proposer tout seul (username, current-password, new-password, email, given-name…) */
PF.champ=({id,nom,type='text',valeur='',aide='',exemple='',remplir='off',clavier=''})=>`<div class="champ" data-c="${id}"><label for="c-${id}"><span>${nom}</span></label>${aide&&`<small>${aide}</small>`}<div class="z"><input id="c-${id}" type="${type}" value="${valeur}" placeholder="${exemple}" autocomplete="${remplir}"${clavier&&` inputmode="${clavier}"`} autocapitalize="${type==='text'?'sentences':'none'}" spellcheck="false">${type==='password'?`<button class="oeil" data-f="oeil" type="button" aria-label="Afficher le mot de passe">${ico('oeil')}</button>`:''}</div></div>`;
/* ce qui ne va pas s'écrit sous le champ, et s'en va dès qu'on corrige. Sans texte : tout va bien */
PF.faute=(id,t='')=>{const c=$(`[data-c=${id}]`,stage());if(!c)return;const i=$('input,textarea',c),v=$('.faute',c);if(!t){if(v){c.classList.remove('ko');i.removeAttribute('aria-invalid');v.remove()}return}
 if(v)v.textContent=t;else{c.classList.add('ko');i.setAttribute('aria-invalid','true');const n=document.createElement('p');n.className='faute';n.setAttribute('role','alert');n.textContent=t;c.append(n);anime(n,[{opacity:0,translate:'0 -6px'},{opacity:1,translate:'0 0'}],{duration:260})}i.focus({preventScroll:true});c.scrollIntoView({block:'nearest'})};
PF.valeur=id=>{const i=$(`#c-${id}`,stage());return i?i.value:''};

/* --- une page ------------------------------------------------------------------------------------------- */
const MENU=[['accueil','home','Accueil'],['calendrier','calendar_month','Calendrier'],['stats','bar_chart','Stats']];
let P=null,F=null;
const act=a=>`<button class="act" data-f="${a.f}" type="button" title="${a.nom}" aria-label="${a.nom}">${ico(a.ico)}${a.n?`<i>${a.n}</i>`:''}</button>`;
function monte(){stage().innerHTML=`<div class="ecr"></div><nav class="nav" aria-label="Écrans"><span class="blob"></span>${MENU.map(([k,i,t])=>`<button data-f="menu" data-v="${k}" type="button">${ico(i)}<span>${t}</span></button>`).join('')}</nav><div class="toast" role="status"></div>`}
/* le menu du bas : menu:'accueil' | 'calendrier' | 'stats', ou '' s'il est là sans onglet allumé, ou null s'il n'y est pas (avant la connexion) */
function menu(q,sec){const n=$('.nav',stage()),b=$('.blob',n);n.hidden=q===null;if(q===null)return;$$('button',n).forEach(e=>e.dataset.v===q?e.setAttribute('aria-current','page'):e.removeAttribute('aria-current'));
 const o=$(`[data-v="${q}"]`,n);b.hidden=!o;if(o)pose(b,o.offsetLeft+o.offsetWidth/2-30,0,sec);else b.x0=undefined}
function dessine(p){
 F=$('.ecr',stage());const {titre,retour,actions=[],corps='',bas='',centre}=p;
 F.innerHTML=(retour?`<header class="fh"><button class="retour" data-f="retour" type="button" aria-label="Retour" title="Retour">${ico('retour')}</button><h1>${titre||''}</h1>${actions.map(act).join('')}</header>`
  :titre?`<header class="hd"><h1>${titre}</h1><div class="acts">${actions.map(act).join('')}</div></header>`:'')+`<div class="fc${centre?' centre':''}">${corps}</div>${bas?`<section class="bloc rep">${bas}</section>`:''}`;
 $('.fc',F).addEventListener('scroll',e=>F.classList.toggle('defile',e.target.scrollTop>3),{passive:true});F.classList.remove('defile');
 menu(p.menu===undefined?'accueil':p.menu,!P);pastilles(F,1);
 stage().style.setProperty('--bas',(p.menu===null?0:62)+(bas?$('.rep',F).offsetHeight:0)+'px')}
/* sens 1 : on avance, la page arrive de la droite ; -1 : on revient ; 0 : elle est là, sans mouvement */
PF.page=(ecran,sens=0)=>{
 PF.ferme(1);const p=ecran();dessine(p);P={ecran,p};if(p.apres)p.apres(F);
 if(sens)for(const n of $$('.fh h1,.hd h1,.fc>*,.rep',F))anime(n,[{opacity:0,transform:`translateX(${36*sens}px)`},{opacity:1,transform:'none'}],{duration:400});
 PF.change&&PF.change(p)};
/* la même page, après un changement : elle garde sa place. Ce qui porte data-cle glisse, ce qui est nouveau apparaît */
PF.redessine=()=>{
 const y=$('.fc',F).scrollTop,av=new Map($$('[data-cle]',F).map(n=>[n.dataset.cle,n.getBoundingClientRect()])),pil=$$('.pil',F).map(n=>n.x0);const p=P.ecran();dessine(p);P.p=p;$('.fc',F).scrollTop=y;if(p.apres)p.apres(F);
 $$('.pil',F).forEach((n,i)=>{const x=n.x0;n.x0=pil[i];pose(n,x,0)});
 $$('[data-cle]',F).forEach(n=>{const a=av.get(n.dataset.cle),b=n.getBoundingClientRect();if(!a)anime(n,[{opacity:0,transform:'translateY(10px)'},{opacity:1,transform:'none'}]);else if(a.left!==b.left||a.top!==b.top)anime(n,[{transform:`translate(${a.left-b.left}px,${a.top-b.top}px)`},{transform:'none'}],{duration:480})})};

/* --- un mot en bas, une question, une feuille ------------------------------------------------------- */
let tt=0;
PF.toast=m=>{const t=$('.toast',stage());t.textContent=m;t.classList.add('la');clearTimeout(tt);tt=setTimeout(()=>t.classList.remove('la'),Math.max(1700,m.length*62))};
let suite=null,avant=null;
/* PF.ouvre(html) : une boîte au milieu ; PF.ouvre(html,1) : une feuille qui monte du bas */
PF.ouvre=(h,bas)=>{
 PF.ferme(1);avant=document.activeElement;const v=document.createElement('div');v.className='voile'+(bas?' bas-f':'');v.innerHTML=`<div class="boite" role="dialog" aria-modal="true">${h}</div>`;stage().append(v);const b=$('.boite',v);
 anime(v,[{opacity:0},{opacity:1}],{duration:180,easing:'ease-out'});anime(b,bas?[{transform:'translateY(100%)'},{transform:'none'}]:[{transform:'scale(.92)'},{transform:'none'}]);
 pastilles(v,1);const f=$('input,.rouge',b)||$('button',b);f&&f.focus({preventScroll:true});return v};
PF.ferme=net=>{
 $$('.voile',stage()).forEach(v=>{if(v.dataset.fin)return;v.dataset.fin=1;const f=()=>v.remove(),a=net!==1&&anime(v,[{opacity:1},{opacity:0}],{duration:170,easing:'ease-in',fill:'forwards'});if(!a){f();return}
  if(v.classList.contains('bas-f'))anime($('.boite',v),[{transform:'none'},{transform:'translateY(60%)'}],{duration:170,easing:'ease-in',fill:'forwards'});a.onfinish=f;setTimeout(f,400)});
 if(net!==1){suite=null;if(avant&&avant.isConnected)avant.focus({preventScroll:true})}};
/* le bouton rouge dit ce qui va se passer (« Supprimer la période »), jamais « OK » ni « Oui » */
PF.question=(titre,texte,oui,fait,non='Annuler')=>{PF.ouvre(`<h2>${titre}</h2>${texte?`<p>${texte}</p>`:''}<div class="choix"><button class="noir" data-f="non" type="button">${non}</button><button class="rouge" data-f="oui" type="button">${oui}</button></div>`);suite=fait};

/* --- les gestes : un bouton porte data-f="nom", et PF.geste('nom',(bouton,évènement)=>…) dit quoi faire ---------- */
Object.assign(PF.gestes,{
 non:()=>PF.ferme(),oui(){const f=suite;PF.ferme();f&&f()},
 retour(){const r=P.p.retour;if(typeof r==='function')r();else PF.toast('Revient en arrière, comme aujourd’hui.')},
 menu:b=>{const q=b.dataset.v;if(q===(P.p.menu===undefined?'accueil':P.p.menu))return;menu(q);PF.toast(`Ouvre ${{accueil:'l’accueil',calendrier:'le calendrier',stats:'les stats'}[q]}, comme aujourd’hui.`);const ici=P;setTimeout(()=>{if(P===ici)menu(P.p.menu===undefined?'accueil':P.p.menu)},1500)},
 /* ce que la maquette ne refait pas : data-f="ailleurs" data-v="le profil" */
 ailleurs:b=>PF.toast(`Ouvre ${b.dataset.v}, comme aujourd’hui.`),
 oeil(b){const i=$('input',b.parentNode),v=i.type==='password';i.type=v?'text':'password';b.innerHTML=ico(v?'oeil_non':'oeil');b.setAttribute('aria-label',v?'Masquer le mot de passe':'Afficher le mot de passe');i.focus({preventScroll:true})},
 deplie:b=>b.setAttribute('aria-expanded',b.getAttribute('aria-expanded')!=='true'),
 coche:b=>b.setAttribute('aria-checked',b.getAttribute('aria-checked')!=='true'),
});
R.classList.add('doigt');addEventListener('pointerdown',()=>R.classList.add('doigt'),true);
addEventListener('keydown',e=>{if(e.key==='Tab'||e.key.startsWith('Arrow'))R.classList.remove('doigt');if(e.key==='Escape')PF.ferme();
 /* Entrée, dans un champ : le bouton rouge */
 if(e.key==='Enter'&&e.target.matches&&e.target.matches('.stage input')){const r=$('.rouge',e.target.closest('.boite')||F);r&&!r.disabled&&r.click()}});
addEventListener('click',e=>{
 if(!e.target.closest||!e.target.closest('#stage'))return;const b=e.target.closest('button,[data-f]');if(e.target.classList.contains('voile')){PF.ferme();return}
 if(!b||b.disabled||!b.dataset.f)return;if(b.classList.contains('p')){const r=b.getBoundingClientRect();b.style.setProperty('--px',(e.clientX?e.clientX-r.left:r.width/2)+'px');b.style.setProperty('--py',(e.clientY?e.clientY-r.top:r.height/2)+'px')}
 const g=PF.gestes[b.dataset.f];if(g)g(b,e);else throw Error(`le geste « ${b.dataset.f} » manque`)});
addEventListener('input',e=>{const c=e.target.closest&&e.target.closest('.champ.ko');if(c)PF.faute(c.dataset.c)});
/* rien ne s'affiche : la cause est écrite dans le téléphone, pour qu'on puisse la copier */
const panne=e=>{const s=stage(),x=e.error||e.reason||e;if(!s||$('.panne',s))return;const p=document.createElement('p');p.className='panne';p.setAttribute('role','alert');p.style.cssText='position:absolute;left:16px;right:16px;top:40%;z-index:9;background:#fff;color:#000;padding:14px 16px;border-radius:8px;font:600 16px/1.35 system-ui,sans-serif;user-select:text;-webkit-user-select:text';p.textContent='Cette maquette ne marche pas ici. Message à me copier : '+(x.message||x);s.append(p)};
addEventListener('error',panne);addEventListener('unhandledrejection',panne);
PF.monte=monte;PF.recadre=()=>{if(P)PF.redessine()};
})();
