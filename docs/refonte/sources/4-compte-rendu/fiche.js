/* fiche.js : la fiche d'un match et ses onglets, posée au-dessus de l'accueil dans le même téléphone.
   L'organisation est celle de l'appli d'aujourd'hui : une fenêtre en haut (quand, qui, où), les onglets, puis le contenu, dans le même ordre.
   À l'ouverture, la bulle « Prochain match » se replie et devient cette fenêtre. Pendant ce temps la pelouse est une image fixe : elle ne calcule rien. */
(function(){
const {$,$$,ico,lerp}=PF;
const NOMS={info:'Info',effectif:'Effectif',compo:'Compo',live:'Live',prono:'Prono'};
const GROUPES={conv:'Convoqués',att:'Liste d’attente',abs:'Absents',sans:'Sans réponse'};
const ISSUE={gagne:'Victoire',nul:'Nul',perdu:'Défaite'};
let F=null,K=null,on='info',la=false,occupe=false; /* F : la fiche ; K : la situation ; on : l'onglet ouvert ; la : elle est à l'écran */
let G={},J={},N={},limite=14,choisi=null; /* les groupes, les joueurs, leurs cases, la limite, le joueur touché */
const stage=()=>$('#stage'),c=()=>PF.current();

/* le maillot du match : le dessin de l'appli, avec le trait noir des joueurs de l'accueil */
const CORPS='M190 28Q260 70 330 28L430 60Q490 85 502 200L418 232L405 152V560Q405 580 385 580H135Q115 580 115 560V152L102 232L18 200Q30 85 90 60Z';
const maillot=k=>{const{m,f,p}=k.j,B=[1,3,5],a='<g clip-path="url(#corps)">'+(p===1?B.map(i=>`<path d="M${115+i*48.300} 28h48.300v552h-48.300z"/>`).join(''):p===2?B.map(i=>`<path d="M115 ${28+i*92}h290v92H115z"/>`).join(''):p===3?'<path d="M115 28h70l220 420v132h-70L115 160z"/>':'')+'<path d="M410 190l86-27 6 37-84 32zM110 190l-86-27-6 37 84 32zM190 28Q260 70 330 28 326 64 260 74 194 64 190 28z"/></g>';
 return`<svg viewBox="0 0 520 600" aria-hidden="true"><clipPath id="corps"><path d="${CORPS}"/></clipPath><path d="${CORPS}" fill="${m}"/><g fill="${f}">${a}</g><path d="M300 580q46-120 40-300 40 120 28 300z" fill="#0b0f14" opacity=".13" clip-path="url(#corps)"/><path d="${CORPS}" fill="none" stroke="#0b1210" stroke-width="16" stroke-linejoin="round"/></svg>`};

/* ---------- ce qui est écrit ------------------------------------------------------------------------- */
/* chaque mot de l'adresse peut voyager seul de l'accueil à la fiche */
const mots=t=>t.replace(/[^\s-]+-?|-/g,m=>`<span class="mt">${m}</span>`);
/* la fenêtre. Sa couleur suit le type de match, comme dans l'appli : championnat, amical, entre nous */
const TYPE=k=>k.entre?'en':k.comp==='Amical'?'am':'ch';
/* le match de la fiche : le prochain, ou celui qui vient d'être joué (fi.m). Terminé, son score prend la place de « VS » */
const M=k=>k.fi.m||k;
const milieu=()=>{const R=PF.rendu.resultat();return R?`<b class="res" data-r="${R.r}"><span>${R.s[0]}</span><i>–</i><span>${R.s[1]}</span></b>`:'<span class="vs">VS</span>'};
function haut(k0){
 const q=k0.fi.quand,k=M(k0),cote=(n,i)=>{const e=i===(k.dehors?1:0)?PF.ecu():'',t=`<span class="nom">${n}</span>`;return`<p class="cote">${i?t+e:e+t}</p>`};
 return`<section class="fw bloc ${TYPE(k)}" aria-label="Le match">
<div class="qd"><p><span><span class="mt" data-l="0">${q.j}</span> <span class="mt" data-l="1">${q.d}</span> <span class="mt an">${q.a}</span></span><span class="mt" data-l="2">${q.h}</span></p>${k.entre?'':`<span class="ty">${k.comp}</span>`}</div>
<div class="qui">${k.entre?'<p class="seul">Match entre nous</p>':`${cote(k.eq[0],0)}${milieu()}${cote(k.eq[1],1)}`}</div>${PF.rendu.vote()}
<button class="ou" data-f="adresse" type="button">${ico('location_on')}<span>${mots(k.adr)}</span>${ico('suiv')}</button></section>`}
const onglets=k=>k.fi.onglets.length<2?'':`<div class="og" role="tablist" aria-label="Le match"><i class="pil"></i>${k.fi.onglets.map(o=>`<button type="button" role="tab" data-o="${o}" aria-selected="${o===on}"><span>${NOMS[o]}</span></button>`).join('')}</div>`;

const bulle=(t,h,k='')=>`<section class="bu${k}" aria-label="${t}"><div class="tete"><h3>${t}</h3></div>${h}</section>`;
function info(k){
 const f=k.fi;if(f.panne)return`<section class="bloc mot"><p>Infos du match indisponibles.</p><button class="rouge" data-f="encore" type="button">Réessayer</button></section>`;
 const T=[],kit=f.maillot!==undefined&&PF.maillots()[f.maillot],m=f.meteo;
 if(f.rdv)T.push(bulle('Rendez-vous',`<p class="val rdv">${f.rdv}</p>`));
 if(kit)T.push(bulle('Maillot',`<p class="val">${maillot(kit)}<span>${kit.nom}</span></p>`));
 return(T.length?`<div class="duo${T.length<2?' un':''}">${T.join('')}</div>`:'')
 +(m?bulle('Météo au coup d’envoi',`<div class="m1"><p>${ico(m.ico)}${m.t}°C</p><p>${m.dit}<span>Ressenti ${m.res}°C</span></p></div>
<dl class="m2">${[['goutte','Pluie',m.pluie+' %'],['vent','Vent',m.vent+' km/h'],['humidite','Humidité',m.hum+' %'],['rafales','Rafales',m.raf+' km/h']].map(([i,a,b])=>`<div>${ico(i)}<dt>${a}</dt><dd>${b}</dd></div>`).join('')}</dl>`,' bloc met'):'')
 +(f.ren?bulle(f.ren.length>1?'Dernières rencontres':'Dernière rencontre',f.ren.length?`<ul class="cs">${f.ren.map(r=>`<li><button class="rc" data-f="rencontre" data-r="${r.r}" type="button"><span>${r.d}</span><b>${r.s}</b><em>${ISSUE[r.r]}</em></button></li>`).join('')}</ul>`:'<p>Aucune rencontre passée contre cet adversaire.</p>',' bloc ren'):'')}
/* ta réponse, en bas de l'onglet Info : les deux boutons de l'accueil, ou le message qui les remplace */
const reponse=k=>k.fi.panne?'':k.zone==='pa'?`<div class="pa" role="group" aria-label="Ta réponse"><button class="p oui" data-dit="present" aria-pressed="${c().rep==='present'}" type="button">${ico('check')}<span class="m">Présent</span></button><button class="p non" data-dit="absent" aria-pressed="${c().rep==='absent'}" type="button">${ico('close')}<span class="m">Absent</span></button></div>`
 :k.zone==='ouv'?`<p class="ouv">${ico('hourglass')}<span>${k.ouv}</span></p>`:k.zone==='indispo'?'<p class="indispo"><b>Tu es déclaré indisponible du 8 au 14 janvier</b>Modifie ou annule ta période dans Paramètres.</p>':'';
const dansBas=()=>on==='info'?reponse(K):on==='live'?PF.live.bas():'';
function bas(sec){
 const r=$('.rep',F);if(!r)return;const h=dansBas(),H=r.offsetHeight+10,lv=on==='live';
 if(h&&r.v!==h){r.v=h;r.classList.toggle('lv',lv);r.setAttribute('aria-label',lv?'Live':'Ta réponse');r.innerHTML='<i class="vap"></i>'+h}
 const cache=r.hidden;if(h)r.hidden=false;if(h&&lv)PF.live.basMaj(r);
 if(h&&cache){if(!sec)PF.anime(r,[{transform:`translateY(${r.offsetHeight+10}px)`},{transform:'none'}])}
 else if(!h&&!cache){const a=!sec&&PF.anime(r,[{transform:'none'},{transform:`translateY(${H}px)`}],{duration:170,easing:'ease-in',fill:'forwards'}),f=()=>{const c=$('.fc',F),y=c.scrollTop;if(!dansBas())r.hidden=true;if(a)a.cancel();
   /* la page s'allonge d'un coup quand le bas s'en va : ce qui est à l'écran glisse au lieu de sauter */
   const d=y-c.scrollTop;if(!sec&&d>1)[...c.children].forEach(n=>PF.anime(n,[{transform:`translateY(${-d}px)`},{transform:'none'}],{duration:320}))};if(a)a.onfinish=f;else f()}}

/* ---------- l'effectif ------------------------------------------------------------------------------- */
const resp=()=>K.fi.resp&&!K.fi.verrou;
/* le coach est toujours à part : il ne prend la place de personne */
const compte=b=>b==='conv'?G.conv.filter(i=>!J[i].coach).length:G[b].length;
function peupler(){
 J={};N={};G={conv:[],att:[],abs:[],sans:[]};choisi=null;limite=K.fi.limite||14;
 for(const b in K.fi.eff)for(const [n,i,o] of K.fi.eff[b]){J[n]=Object.assign({n,i,fois:0},o);G[b].push(n)}}
/* une case : les initiales (ou la photo), le prénom, et le mot « Coach » sous celui du coach */
function case_(id,b){
 const j=J[id];let n=N[id];if(!n){n=N[id]=document.createElement('li');n.dataset.j=id}
 const r=resp(),cl=b==='sans'&&r&&!j.coach,cle=[cl,j.fois,r].join();if(n.cle===cle)return n;n.cle=cle;n.className='jo';
 const d=`<i class="av" aria-hidden="true">${j.i}</i><span class="jn">${j.n}${j.coach?'<em>Coach</em>':''}</span>`;
 n.innerHTML=(!r||j.coach?`<span class="jb">${d}</span>`:j.invite?`<button class="jb" data-f="retire" type="button" aria-label="Retirer ${j.n}">${d}${ico('close')}</button>`:`<button class="jb" data-f="joueur" aria-pressed="false" type="button">${d}</button>`)
  +(cl?`${j.fois?`<span class="fois" aria-hidden="true">${j.fois}</span>`:''}<button class="dis clo" data-f="relance" type="button" aria-label="Relancer ${j.n}${j.fois?` (déjà ${j.fois} fois)`:''}">${ico('cloche')}</button>`:'');
 return n}
/* le panneau du haut : la limite, la liste d'attente et l'invité comme aujourd'hui, et « Relancer tous », qui était caché tout en bas */
function commandes(p){
 let s=$('.cde',p);const e=K.fi.entre,r=resp(),n=compte('conv'),S=G.sans.filter(i=>!J[i].coach).length,trop=!e&&n>limite;
 if(!s){s=document.createElement('section');s.className='bloc cde'+(K.fi.resp?'':' jou');s.setAttribute('aria-label','Effectif');const x=r?'':' disabled';
  s.innerHTML=K.fi.resp?`<div class="cg">${e?'':`<label class="lim"><span>Limite</span><input inputmode="numeric" maxlength="2" value="${limite}"${x}></label><button class="noir" data-f="liste" type="button">Liste d’attente</button>`}<button class="noir inv" data-f="invite" type="button"${x}>Ajouter un invité</button><button class="rouge" data-f="tous" type="button">Relancer tous<i></i></button></div><div class="al"></div>`
   :`<h3>Effectif</h3>${e?'':`<span>Limite indicative : ${limite}</span>`}<div class="al"></div>`;p.prepend(s)}
 const t=$('.rouge',s);if(t){t.hidden=!r||!S;$('.cg',s).classList.toggle('impair',t.hidden!==!!e);if(S)PF.mot($('i',t),String(S))}
 PF.mot($('.al',s),K.fi.verrou&&K.fi.resp?`<p class="averti gr">${ico('cadenas')}<span>Effectif verrouillé au coup d’envoi.</span></p>`:trop?`<p class="averti">${ico('alerte')}<span>${K.fi.resp?`${n} joueurs pour une limite de ${limite}.`:'La limite indicative est dépassée'}</span></p>`:'');
 return s}
/* l'ordre d'aujourd'hui. Un joueur ne voit que les groupes où il y a du monde */
const ordre=()=>['conv','att','abs','sans'].filter(b=>(b!=='att'||!K.fi.entre)&&(K.fi.resp||b==='conv'||G[b].length));
function effectif(){
 const p=$('.pan',F),r=resp();
 if(!p.dataset.eff){p.dataset.eff=1;p.innerHTML=K.fi.resp||K.fi.entre?'':`<button class="voir" data-f="liste" type="button"><span>Voir la liste d’attente</span>${ico('suiv')}</button>`}
 const la=ordre();$$('.ef',p).forEach(s=>{if(!la.includes(s.dataset.b))s.remove()});
 let prec=commandes(p);
 for(const b of la){
  let s=$(`.ef[data-b=${b}]`,p);
  if(!s){s=document.createElement('section');s.className='bloc ef ef-'+b;s.dataset.b=b;s.setAttribute('aria-label',GROUPES[b]);s.innerHTML=`<h3>${GROUPES[b]} <span class="nb"></span></h3><ul class="jg"></ul><p class="vd">Aucun joueur.</p>`}
  prec.after(s);prec=s;PF.mot($('.nb',s),String(compte(b)));$('.vd',s).hidden=!!G[b].length;
  const u=$('.jg',s);u.classList.toggle('x2',b==='sans'&&r); /* une cloche par joueur : deux colonnes, pour que le doigt la trouve */
  u.replaceChildren(...G[b].slice().sort((x,y)=>(J[y].coach?1:0)-(J[x].coach?1:0)).map(id=>case_(id,b)))}
 ajuste();marque()}
/* un prénom plus long que sa case en prend deux : rien n'est coupé, rien ne rapetisse */
function ajuste(){const L=$$('.jo',F);L.forEach(n=>n.classList.remove('large'));const r=document.createRange();L.filter(n=>{const t=$('.jn',n);r.selectNodeContents(t);return r.getBoundingClientRect().width>t.getBoundingClientRect().width+.3}).forEach(n=>n.classList.add('large'))}
/* le joueur touché, et les groupes où il peut aller */
function marque(){$$('.jb[aria-pressed]',F).forEach(b=>b.setAttribute('aria-pressed',b.parentNode.dataset.j===choisi));
 $$('.ef',F).forEach(s=>s.classList.toggle('ici',!!choisi&&s.dataset.b!=='sans'&&!G[s.dataset.b].includes(choisi)))}
const ou=id=>Object.keys(G).find(b=>G[b].includes(id));
/* des joueurs changent de groupe : chaque nom vole jusqu'à sa nouvelle place, les autres se resserrent, le nombre change */
function bouge(change){
 if(!la||on!=='effectif'){change();return}
 const p=$('.pan',F),av=new Map(),H=new Map(),b0=F.getBoundingClientRect(),vue=$('.fc',F).getBoundingClientRect();
 $$('.ef',p).forEach(s=>{const r=s.getBoundingClientRect();H.set(s.dataset.b,r.height);$$('.jo',s).forEach(n=>{const q=n.getBoundingClientRect();av.set(n,{x:q.left,y:q.top,w:q.width,rx:q.left-r.left,ry:q.top-r.top,b:s.dataset.b,c:n.cloneNode(true)})})});
 change();effectif();if(PF.still)return;
 const D=620,E='cubic-bezier(.45,.05,.15,1)',S=$$('.ef',p),fin=S.map(s=>s.getBoundingClientRect()),vols=[];
 S.forEach((s,i)=>$$('.jo',s).forEach(n=>{const o=av.get(n),q=n.getBoundingClientRect(),r=fin[i];if(!o){PF.anime(n,[{opacity:0,transform:'scale(.7)'},{opacity:1,transform:'none'}],{duration:D});return}
  if(o.b===s.dataset.b){const x=o.rx-q.left+r.left,y=o.ry-q.top+r.top;if(x||y)PF.anime(n,Math.abs(x)>30?[{transform:`translate(${x}px,${y}px)`,opacity:1},{offset:.22,opacity:0},{offset:.62,opacity:0},{transform:'none',opacity:1}]:[{transform:`translate(${x}px,${y}px)`},{transform:'none'}],{duration:D,easing:E})}else vols.push([n,o,q])}));
 S.forEach((s,i)=>{const a=H.get(s.dataset.b)||0,b=fin[i].height;if(Math.abs(a-b)>1)PF.anime(s,[{height:a+'px'},{height:b+'px'}],{duration:D,easing:E})});
 /* un nom qui part ou arrive hors de l'écran n'est pas dessiné en vol */
 vols.forEach(([n,o,q],i)=>{if(Math.max(o.y,q.top)<vue.top||Math.min(o.y,q.top)>vue.bottom)return;
  const v=o.c;v.classList.add('vol');Object.assign(v.style,{left:o.x-b0.left+'px',top:o.y-b0.top+'px',width:o.w+'px'});F.append(v);
  const x=q.left-o.x,y=q.top-o.y,a=PF.anime(v,[{transform:'none'},{offset:.45,transform:`translate(${x*.42+(x<0?-10:10)}px,${y*.42}px) scale(1.09)`},{transform:`translate(${x}px,${y}px)`}],{duration:D+60*i,easing:E,fill:'forwards'});
  /* le temps du vol, le prénom est sur une étiquette : noire, ou rouge si c'est toi qui le déplaces. Sa cloche reste au sol */
  const r=$('.jb',v),m=r.getAttribute('aria-pressed')==='true',k=m?'215,25,50':'11,15,20',plein=`rgba(${k},1)`,vide=`rgba(${k},0)`;PF.anime(r,[{backgroundColor:m?plein:vide},{offset:.14,backgroundColor:plein},{offset:.7,backgroundColor:plein},{backgroundColor:vide}],{duration:D+60*i,easing:'linear',fill:'forwards'});
  $$('.dis,.fois',v).forEach(z=>PF.anime(z,[{opacity:1},{opacity:0}],{duration:130,fill:'forwards'}));
  PF.anime(n,[{opacity:0},{opacity:0}],{duration:D+60*i});const f=()=>v.remove();if(a)a.onfinish=a.oncancel=f;else f()})}
const passe=(id,b)=>{for(const k in G)G[k]=G[k].filter(i=>i!==id);G[b].push(id)};
/* une place se libère : le premier de la liste d'attente la prend */
const promeut=()=>{if(G.att.length&&compte('conv')<limite)passe(G.att[0],'conv')};
function place(b){
 const id=choisi,de=ou(id),j=J[id],fait=()=>{choisi=null;bouge(()=>{passe(id,b);if(b!=='conv'&&de==='conv')promeut()})};
 if(de==='att'&&b==='conv')question(`Prévenir ${j.n} ?`,`${j.n} entre dans l’effectif : il reçoit tout de suite la notification « Tu es convoqué ». Elle ne peut pas être rattrapée.`,'Confirmer',fait);
 else if(b==='abs')question(`Noter ${j.n} absent ?`,`${j.n} n’a pas déclaré son absence : elle sera enregistrée à sa place et il sortira de l’effectif.${de==='conv'&&G.att.length&&compte('conv')<=limite?' Le premier joueur de la liste d’attente prend sa place et reçoit tout de suite la notification « Tu es convoqué ».':''}`,'Noter absent',fait);
 else fait()}
/* la relance : les cloches sonnent l'une après l'autre */
function relance(ids){
 ids.forEach(id=>{J[id].fois++});if(on==='effectif'&&la)effectif();
 ids.forEach((id,i)=>{const q=N[id]&&$('.clo .ico',N[id]);if(q)PF.anime(q,[0,24,-20,15,-10,5,0].map(a=>({transform:`rotate(${a}deg)`})),{duration:900,delay:90*i,easing:'ease-in-out'})});
 PF.toast(`Relance lancée pour ${ids.length} joueur${ids.length>1?'s':''}.`)}
function regle(v){const i=$('.lim input',F),n=Math.round(+v);if(!(n>=1&&n<=30)){PF.toast('Entre 1 et 30');i.value=limite;return}limite=n;i.value=n;bouge(()=>{})}

/* ---------- la réponse ------------------------------------------------------------------------------- */
function dis(r){
 const av=c().rep;if(av===r)return;const mot={present:'Présent',absent:'Absent'},fait=()=>{PF.repondre(r);suis(r);PF.toast(`${mot[r]} enregistré.`)};
 /* la première réponse part tout de suite ; en changer demande une confirmation, comme aujourd'hui */
 if(av)question(`Passer de « ${mot[av]} » à « ${mot[r]} » ?`,'','Passer à '+mot[r],fait);else fait()}
/* l'effectif suit la réponse donnée ici ou sur l'accueil */
function suis(r){const m=K.fi.moi;if(!m||!J[m])return;const de=ou(m),b=r==='absent'?'abs':compte('conv')<limite?'conv':'att';if(de===b)return;bouge(()=>{passe(m,b);if(de==='conv')promeut()})}

/* ---------- une question, ou une feuille qui monte du bas -------------------------------------------- */
let suite=null,avantF=null;
function ouvre(h,b_,cl=''){
 ferme(1);avantF=document.activeElement;const v=document.createElement('div');v.className='voile'+(b_?' bas-f':'');v.innerHTML=`<div class="boite ${cl}" role="dialog" aria-modal="true">${h}</div>`;stage().append(v);
 PF.anime(v,[{opacity:0},{opacity:1}],{duration:180,easing:'ease-out'});PF.anime($('.boite',v),b_?[{transform:'translateY(100%)'},{transform:'none'}]:[{transform:'scale(.92)'},{transform:'none'}],{duration:420});
 const b=cl?$('.boite .tt button',v):$('.boite input,.boite .rouge',v)||$('.boite button',v);b&&b.focus({preventScroll:true});return v}
function ferme(net){
 $$('.voile',stage()).forEach(v=>{if(v.dataset.fin)return;v.dataset.fin=1;const f=()=>v.remove(),b_=v.classList.contains('bas-f');
  if(net===1||PF.still){f();return}const a=PF.anime(v,[{opacity:1},{opacity:0}],{duration:170,easing:'ease-in',fill:'forwards'});if(b_)PF.anime($('.boite',v),[{transform:'none'},{transform:'translateY(60%)'}],{duration:170,easing:'ease-in',fill:'forwards'});a.onfinish=f;setTimeout(f,400)});
 if(net!==1&&avantF&&avantF.isConnected)avantF.focus({preventScroll:true})}
function question(t,p,oui,f,non='Annuler'){suite=f;ouvre(`<h2>${t}</h2>${p&&`<p>${p}</p>`}<div class="choix"><button class="noir" data-f="non" type="button">${non}</button><button class="rouge" data-f="oui" type="button">${oui}</button></div>`)}
function adresse(t){ouvre(`<h2>Adresse du match</h2><p>${t}</p><div class="choix un"><button class="rouge" data-f="gps" type="button">${ico('itineraire')}Choisir le GPS</button><button class="noir" data-f="copie" type="button">Copier l’adresse</button><button class="noir" data-f="partage" type="button">${ico('partager')}Partager</button></div>`,1);suite=()=>t}
const gps=()=>{const t=suite;ouvre(`<h2>Choisir le GPS</h2><div class="gps">${['Plans','Google Maps','Waze'].map(n=>`<button data-f="vers" data-n="${n}" type="button"><span>${n}</span>${ico('suiv')}</button>`).join('')}</div>`,1);suite=t};
const invite=()=>ouvre(`<h2>Ajouter un invité</h2><label class="champ">Prénom *<input id="pr" autocomplete="off" maxlength="24"></label><label class="champ">Nom facultatif<input id="no" autocomplete="off" maxlength="30"></label><button class="gard" data-f="gardien" role="switch" aria-checked="false" type="button"><span>Gardien</span><i></i></button><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="ajoute" type="button">Ajouter</button></div>`);
const net=t=>t.replace(/[<>&"]/g,'').trim();
function ajoute(){const n=net($('#pr').value),o=net($('#no').value);if(!n){$('#pr').focus();return}let id=n;while(J[id])id+=' ';ferme();const i=(n[0]+(o?o[0]:n[1]||'')).toUpperCase();J[id]={n,i,fois:0,invite:1};bouge(()=>G.conv.push(id))}

const ACTIONS={
 adresse:()=>adresse(M(K).adr),gps,vers:b=>{ferme();PF.toast(`Ouvre ${b.dataset.n}, comme aujourd’hui`)},copie(){try{navigator.clipboard.writeText(suite()).catch(()=>{})}catch(_){}ferme();PF.toast('Adresse copiée.')},partage(){ferme();PF.toast('Ouvre le partage du téléphone')},
 rencontre:()=>PF.toast('Ouvre ce match, comme aujourd’hui'),encore(){$('.pan',F).innerHTML='<section class="bloc mot"><p>Chargement…</p></section>';setTimeout(()=>{if(K.fi.panne){K=Object.assign({},K,{fi:Object.assign({},K.fi,{panne:0})});if(la&&on==='info')panneau()}},900)},
 oui(){const f=suite;ferme();f&&f()},non:()=>ferme(),gardien:b=>b.setAttribute('aria-checked',b.getAttribute('aria-checked')!=='true'),ajoute,invite,
 joueur(b){const id=b.parentNode.dataset.j;choisi=choisi===id?null:id;marque()},
 relance(b){const id=b.parentNode.dataset.j;question(`Relancer ${J[id].n} ?`,'La relance sera lancée si ce joueur a activé les notifications. Un second envoi est bloqué pendant dix minutes.','Relancer',()=>relance([id]))},
 tous(){const L=G.sans.filter(i=>!J[i].coach),n=L.length,s=n>1;question('Relancer les sans réponse ?',`${n} joueur${s?'s':''} sans réponse ser${s?'ont':'a'} relancé${s?'s':''}. Les joueurs sans notifications activées seront signalés après l’envoi.`,'Relancer',()=>relance(L))},
 retire(b){const id=b.parentNode.dataset.j;question('Retirer l’invité ?',`${J[id].n} sera retiré de ce match.`,'Retirer',()=>bouge(()=>{G.conv=G.conv.filter(i=>i!==id)}))},liste:()=>PF.toast('Ouvre la liste d’attente, comme aujourd’hui')};

/* ---------- changer d'onglet ------------------------------------------------------------------------- */
function pastille(sec){
 const p=$('.pil',F),b=$(`.og [data-o=${on}]`,F);if(!p||!b)return;const x=b.offsetLeft,w=b.offsetWidth,a=p.x0;p.style.width=w+'px';p.style.transform=`translateX(${x}px)`;p.x0=x;
 /* en route elle s'étire, puis se pose, comme celle du menu */
 if(!sec&&a!==undefined)PF.anime(p,[{transform:`translateX(${a}px)`},{offset:.38,transform:`translateX(${lerp(a,x,.62)}px) scale(1.16,.86)`},{offset:.7,transform:`translateX(${x+(x>a?3:-3)}px) scale(.99,1.02)`},{transform:`translateX(${x}px)`}],{duration:430,easing:'cubic-bezier(.3,.7,.3,1)'})}
function panneau(sec){
 const p=$('.pan',F);p.dataset.eff='';choisi=null;PF.live.quitte();
 if(on==='info')p.innerHTML=info(K);else if(on==='effectif')effectif();else if(on==='live'&&PF.live.actif)PF.live.monte(p);else p.innerHTML=`<section class="bloc mot"><p>${K.plus[on]}</p></section>`;bas(sec)}
function montre(o){
 if(o!==on)PF.rendu.quitte(()=>va(o))}
function va(o){
 const L=K.fi.onglets,s=L.indexOf(o)>L.indexOf(on)?1:-1;on=o;$$('.og button',F).forEach(b=>b.setAttribute('aria-selected',b.dataset.o===on));pastille();panneau();
 PF.anime($('.pan',F),[{opacity:0,transform:`translateX(${26*s}px)`},{opacity:1,transform:'none'}],{duration:380});PF.fiche.change&&PF.fiche.change(on)}

/* ---------- de l'accueil à la fiche, et retour --------------------------------------------------------
   La fenêtre a la même place et la même largeur que la bulle « Prochain match » : seul le bas de la bulle remonte, et elle prend la couleur du match.
   La date et l'heure quittent le rond pour le haut de la fenêtre, l'adresse monte avec le bord, tes deux boutons descendent sous le pouce.
   Tout le reste s'efface avant leur passage, ou apparaît après. Ce sont de simples glissements, confiés au téléphone : rien à calculer image par image. */
const TEMPS=560,COURBE='cubic-bezier(.5,0,.1,1)';
const boite=e=>{const r=e.getBoundingClientRect();return{x:r.left+r.width/2,y:r.top+r.height/2,w:r.width,h:r.height,t:r.top}},taille=e=>parseFloat(getComputedStyle(e).fontSize),present=e=>!!e&&e.getBoundingClientRect().width>0;
/* où est chaque mot sur l'accueil */
const ouSont=(n,L)=>{const t=[...n.childNodes].find(x=>x.nodeType===3),R=document.createRange(),fin=n.getBoundingClientRect().bottom+6;let i=0;
 return L.map(m=>{const a=t?t.data.indexOf(m,i):-1;if(a<0)return null;R.setStart(t,a);R.setEnd(t,i=a+m.length);const b=boite(R);return b.w&&b.y<fin?b:null})};
/* à quelle ligne est chaque mot */
const lignes=L=>{let n=0;return L.map((b,i)=>{if(i&&b.y>L[i-1].y+b.h*.5)n++;return n}).join()};
/* la date peinte dans l'herbe : ce qui est écrit sur chaque ligne, où, et en quelle taille */
function peinte(){
 const x=c(),T=x.txt,l=(T.ha||'').split('<br>');if(!T.a||l.length<2||T.p<.5)return[];
 const m=x.V.pxm.x,t=x.lettre(m),P=boite($('.pro',stage())),y=P.t+x.V.cy.x+(x.dz||0)*m;return[...l,T.a].map((mot,i)=>({mot,x:P.x,y:y+(i-1)*t*1.0213+t*.036,t}))}
/* la pelouse, une seule image. Sans la date, quand c'est la date écrite qui voyage */
const image=sans=>{const x=c(),p=x.txt.p;if(sans)x.txt.p=0;x.draw();x.txt.p=p};
function trajet(sens,fini){
 const s=stage(),jeu=[],caches=[],pieces=[],pro=$('.pro',s),fw=$('.fw',F);
 /* un mouvement, entre deux moments du trajet (0 : départ, 1 : arrivée). Au retour il est joué à l'envers, à ses propres moments s'il en a */
 const joue=(n,I,al=[0,1],re=[1-al[1],1-al[0]],droit=0)=>{if(!n)return;const[a,b]=sens>0?al:re;jeu.push(n.animate(sens>0?I:[...I].reverse(),{duration:(b-a)*TEMPS,delay:a*TEMPS,easing:droit?'linear':COURBE,fill:'both'}))};
 const vient=(n,al,re)=>joue(n,[{opacity:0},{opacity:1}],al,re,1),part=(n,al,re)=>{if(present(n))joue(n,[{opacity:1},{opacity:0}],al,re,1)};
 const cache=n=>{caches.push(n);n.style.visibility='hidden'};
 /* une pièce de décor, le temps du trajet */
 const piece=(cl,dans,st)=>{const n=document.createElement('i');n.className=cl;Object.assign(n.style,st);dans.prepend(n);pieces.push(n);return n};

 /* 1. on mesure tout avant de bouger quoi que ce soit. plus : de combien le bas de la bulle remonte */
 const A=boite(pro),B=boite(fw),C=boite($('.corps',s)),cb=boite($('.qd',F)),H=Math.max(A.t,C.t),plus=Math.max(0,A.t+A.h-B.t-B.h),D=peinte(),date=$$('.qd [data-l]',F).map(n=>{const p=D[+n.dataset.l];return{n,q:boite(n),p:p&&p.mot===n.textContent?p:null}});
 const lieu=$('.lieu',s),pied=$('.ou',F),va=[];
 if(present(lieu)){const M=$$('.mt',pied),P=ouSont($('.adr',lieu),M.map(m=>m.textContent)),Q=M.map(boite),i=$('.ico',pied),k=$('.ico',lieu);
  /* l'adresse coupée au même endroit sur les deux écrans : ses mots glissent. Sinon elle s'efface et réapparaît */
  if(P.every(Boolean)&&lignes(P)===lignes(Q)){M.forEach((m,j)=>va.push([m,P[j],Q[j],1]));va.push([i,boite(k),boite(i),boite(k).w/boite(i).w]);cache(lieu)}}
 const rep=$('.rep',F),dit=rep.hidden?[]:['.p.oui','.p.non','.ouv','.indispo'].map(q=>[$('.pro '+q,s),$(q,rep)]).filter(([a,b])=>present(a)&&b).map(([a,b])=>{const m=[b,boite(a),boite(b),getComputedStyle(a).backgroundColor,getComputedStyle(b).backgroundColor];cache(a);return m}),bp=boite(pied);
 F.classList.add('vole');const vole=date.every(d=>d.p);image(vole);

 /* 2. ce qui n'est que sur l'accueil s'efface tout de suite */
 [$('.hd',s),$('.titre',s),$('.comp',s),$('.eqs',s),...$$('.rac',s).filter(r=>!r.classList.contains('sans')),...[...$('.corps',s).children].filter(n=>n!==pro)].forEach(n=>part(n,[0,.27],[.66,1]));
 /* 3. la bulle se replie : un papier de la couleur du match recouvre l'herbe, son bord remonte et entraîne l'adresse, les onglets et la suite.
    Rien n'est découpé ni repeint : sous le bord, un rideau de la couleur du fond grandit, et deux coins arrondis le suivent */
 const monte=(n,i=0)=>joue(n,[{transform:`translateY(${plus+12*i}px)`},{transform:'translateY(0px)'}]);
 const ourlet=piece('ourlet',fw,{top:bp.t-B.t+'px',height:bp.h+'px'}),coins=piece('coins',fw,{top:B.h-26+'px'}),rideau=piece('rideau',fw,{top:B.h-1+'px',height:plus+3+'px'}),pli=piece('pli',fw,{top:H-B.t+'px',height:A.t+A.h-H+'px',background:`linear-gradient(var(--fb) 0 ${cb.t+cb.h-H}px,var(--f) 0)`});
 vient(pli,[.03,.4]);vient(ourlet,[.12,.5]);joue(rideau,[{transform:`scaleY(${2/(plus+3)})`},{transform:'scaleY(1)'}]);
 for(const n of[ourlet,coins,pied])monte(n);
 const og=$('.og',F);if(og){monte(og);vient(og,[.28,.55],[.08,.36])}
 [...$('.pan',F).children].forEach((n,i)=>{i=Math.min(i,4);monte(n,i+1);vient(n,[.4+.04*i,.72+.05*i],[0,.26])});
 for(const[n,p,q,k]of va)joue(n,[{transform:`translate(${p.x-q.x}px,${p.y-q.y-plus}px) scale(${k})`},{transform:'translate(0px,0px) scale(1)'}]);
 if(!va.length)for(const n of[$('.ico',pied),$('span',pied)])vient(n,[.45,.8],[0,.2]);
 vient(pied.lastElementChild,[.5,.85],[0,.2]);
 /* 4. la date et l'heure. Chaque ligne part un peu après la précédente, et se met de côté avant de monter : elles ne se croisent jamais */
 date.forEach(({n,q,p},i)=>{if(!p){vient(n,[.36,.7],[0,.2]);return}
  joue(n,[{translate:`${p.x-q.x}px 0px`},{translate:'0px 0px'}],[0,.62],[.2,1]);
  joue(n,[{transform:`translateY(${p.y-q.y}px) scale(${p.t/taille(n)})`},{transform:'translateY(0px) scale(1)'}],[.03+.055*i,.86+.055*i])});
 /* 5. le reste de la fenêtre arrive une fois la date passée */
 const t=vole?0:-.18;for(const q of['.an','.ty'])vient($(q,F),[.62+t,.94+t],[0,.15]);vient($('.qui',F),[.56+t,.92+t],[0,.17]);vient($('.fh',F),[.4,.8],[0,.36]);
 /* 6. ta réponse descend en bas de l'écran, sous le pouce */
 for(const[n,p,q,f,g]of dit){joue(n,[{transform:`translate(${p.x-q.x}px,${p.y-q.y}px)`},{transform:'translate(0px,0px)'}],[0,.9]);if(f!==g)joue(n,[{backgroundColor:f},{backgroundColor:g}],[0,.4],[.6,1],1)}
 if(dit.length){vient(piece('fond',rep),[.3,.7],[0,.4]);vient($('.vap',rep),[.7,1],[0,.1])}else if(!rep.hidden)vient(rep,[.4,.8],[0,.3]);

 /* arrivé : on retire tout ce qui servait au trajet */
 let bout=0;const fin=()=>{if(bout)return;bout=1;fini();jeu.forEach(a=>a.cancel());pieces.forEach(n=>n.remove());caches.forEach(n=>n.style.visibility='');F.classList.remove('vole')};
 setTimeout(fin,TEMPS+30)}
/* un match déjà joué : sa bulle est en bas de l'accueil. Elle monte, toute la page la suit d'un seul bloc, et elle devient la fenêtre.
   Son score voyage avec elle ; le reste de ce qui est écrit s'efface, puis la fenêtre écrit le sien */
function montee(sens,fini){
 const s=stage(),jeu=[],der=$('.der',s),fw=$('.fw',F),A=boite(der),B=boite(fw),dy=A.t-B.t,T=620;
 const joue=(n,I,a,b,droit)=>{if(!n)return;const[x,y]=sens>0?[a,b]:[1-b,1-a];jeu.push(n.animate(sens>0?I:[...I].reverse(),{duration:(y-x)*T,delay:x*T,easing:droit?'linear':COURBE,fill:'both'}))};
 const vient=(n,a,b)=>joue(n,[{opacity:0},{opacity:1}],a,b,1),part=(n,a,b)=>{if(present(n))joue(n,[{opacity:1},{opacity:0}],a,b,1)};
 const res=$('.res',fw),p=boite($('strong',der)),q=boite(res),v=der.cloneNode(true),k=taille($('strong',der))/taille(res);
 /* ce que dit la bulle de l'accueil, posé sur la fenêtre le temps de s'effacer */
 v.classList.add('ombre');v.setAttribute('aria-hidden','true');v.inert=true;$('strong',v).style.visibility='hidden';fw.append(v);der.style.visibility='hidden';F.classList.add('leve');F.classList.toggle('sans-couronne',sens>0);image();
 part($('.hd',s),0,.4);part($('.pro',s),0,.5);for(const n of $$('.guide,.abo',s))part(n,0,.3);
 joue($('.fc',F),[{transform:`translateY(${dy}px)`},{transform:'translateY(0px)'}],0,1);
 joue(v,[{opacity:1},{opacity:0}],.05,.4,1);for(const n of[$('.qd',fw),...$$('.cote,.vo,.ou',fw)])vient(n,.3,.65);
 joue(res,[{transform:`translate(${p.x-q.x}px,${p.y-A.t-q.y+B.t}px) scale(${k})`},{transform:'none'}],0,.9);vient($('.fh',F),.45,.85);
 let bout=0;const fin=()=>{if(bout)return;bout=1;fini();jeu.forEach(a=>a.cancel());v.remove();der.style.visibility='';F.classList.remove('leve','sans-couronne')};setTimeout(fin,T+30)}
/* le score de la question « Valider le compte rendu ? » : trois copies, posées juste au-dessus, prêtes à partir */
function decolle(){
 if(PF.still)return null;const f0=stage().getBoundingClientRect();
 return $$('.voile:not([data-fin]) .vsc i',stage()).map(n=>{const b=boite(n),v=document.createElement('b');v.className='volsc';v.textContent=n.textContent;Object.assign(v.style,{left:b.x-f0.left+'px',top:b.y-f0.top+'px',fontSize:taille(n)+'px'});stage().append(v);return{v,b,t:taille(n)}})}
/* le compte rendu vient d'être validé : ce score prend la place de « VS », les onglets s'en vont, et le vote s'ouvre une fois le score posé */
function termine(part){
 const fw=$('.fw',F),h0=fw.offsetHeight,f0=F.getBoundingClientRect(),s0=stage().getBoundingClientRect(),og=$('.og',F),D=760,laisse=()=>(part||[]).forEach(o=>o.v.remove());
 if(og){const r=og.getBoundingClientRect();Object.assign(og.style,{position:'absolute',left:r.left-f0.left+'px',top:r.top-f0.top+'px',width:r.width+'px',margin:0,zIndex:-1});F.prepend(og);const a=PF.anime(og,[{opacity:1},{opacity:0}],{duration:220,fill:'forwards'});if(a)a.onfinish=()=>og.remove();else og.remove()}
 $('.fc',F).scrollTop=0;$('.vs',fw).outerHTML=milieu();const pied=$('.ou',fw);pied.insertAdjacentHTML('beforebegin',PF.rendu.vote());
 const plus=fw.offsetHeight-h0,vo=$('.vo',fw),E={duration:D,easing:'cubic-bezier(.45,.05,.15,1)'};if(PF.still){laisse();return}
 if(plus>1){PF.anime(fw,[{clipPath:`inset(0 0 ${plus}px round 26px)`},{clipPath:'inset(0 0 0px round 26px)'}],E);PF.anime(pied,[{transform:`translateY(${-plus}px)`},{transform:'none'}],E)}
 if(vo)PF.anime(vo,[{opacity:0,transform:'scale(.94)'},{offset:.62,opacity:0,transform:'scale(.94)',easing:'cubic-bezier(.2,.7,.2,1)'},{opacity:1,transform:'none'}],{duration:1050,easing:'linear'});
 const R=$('.res',fw);if(!part||part.length!==3){laisse();return}
 [...R.children].forEach((n,i)=>{const{v,b,t}=part[i],q=boite(n);Object.assign(v.style,{left:q.x-s0.left+'px',top:q.y-s0.top+'px',fontSize:taille(n)+'px'});
  const a=PF.anime(v,[{transform:`translate(-50%,-50%) translate(${b.x-q.x}px,${b.y-q.y}px) scale(${t/taille(n)})`,color:'#f2f4f7'},{offset:.6,color:'#f2f4f7'},{transform:'translate(-50%,-50%)',color:getComputedStyle(R).color}],Object.assign({fill:'forwards'},E));PF.anime(n,[{opacity:0},{opacity:0}],{duration:D});a.onfinish=a.oncancel=()=>v.remove()})}
const cacher=v=>{for(const q of['.hd','.corps']){const n=$(q,stage());n.style.visibility=v?'hidden':'';n.inert=v}};
/* la pastille du menu bouge seule : la pelouse, elle, ne calcule plus rien */
let tour=0;
function menu(q){PF.menu(q);const b=c().blob,moi=++tour;let t0=0;const f=t=>{if(moi!==tour||!PF.fige)return;b.step(t0?Math.min(.034,(t-t0)/1000):.016);t0=t;if(Math.abs(b.s.v)>2||Math.abs(b.s.x-b.s.t)>.3)requestAnimationFrame(f);else{b.s.set(b.s.t);b.pose()}};if(!PF.still)requestAnimationFrame(f)}
function dessine(){
 const seule=PF.rendu.page();F.innerHTML=`<header class="fh"><button class="retour" data-f="retour" type="button" aria-label="Retour" title="Retour">${ico('retour')}</button><h2>${seule?'Compte rendu':'Match'}</h2></header><div class="fc">${seule?'':haut(K)+onglets(K)}<div class="pan"></div></div><section class="bloc rep" aria-label="Ta réponse" hidden></section>`;
 $('.fc',F).addEventListener('scroll',e=>F.classList.toggle('defile',e.target.scrollTop>3),{passive:true});F.classList.remove('defile');
 N={};panneau(1);pastille(1)}
/* de la page du match à son compte rendu, et retour : la nouvelle page arrive du côté où on va, comme les onglets */
function tourne(s){
 ferme(1);dessine();const r=$('.rep',F),O={duration:400};for(const n of[$('.fh h2',F),$('.fc',F)])PF.anime(n,[{opacity:0,transform:`translateX(${36*s}px)`},{opacity:1,transform:'none'}],O);
 if(!r.hidden)PF.anime(r,[{transform:`translateY(${r.offsetHeight+10}px)`},{transform:'none'}],O);PF.fiche.change&&PF.fiche.change(on)}
function ouvrir(o,sec){
 if(occupe)return;if(la){montre(o);return}
 const x=c();on=K.fi.onglets.includes(o)?o:'info';F.hidden=false;dessine();la=true;const fini=()=>{occupe=false;cacher(true);PF.fiche.change&&PF.fiche.change(on)};
 if(sec||PF.still){/* directement sur la fiche : l'accueil se prépare dessous, terrain tracé et joueurs en place */if(!PF.fige){x.arc=x.arcT;x.traitS.set(x.traitS.t);x.trou=1;for(let i=0;i<420;i++)x.step(1/60);x.draw()}PF.fige=true;PF.menu('calendrier');x.blob.s.set(x.blob.s.t);x.blob.pose();fini();return}
 occupe=true;PF.fige=true;menu('calendrier');if(K.fi.m)montee(1,()=>{fini();PF.rendu.arrive()});else if($('.fw',F))trajet(1,fini);else{/* la page seule n'a pas de fenêtre : elle arrive de la droite, comme une page suivante */x.draw();PF.anime(F,[{opacity:0,transform:'translateX(38px)'},{opacity:1,transform:'none'}],{duration:320});setTimeout(fini,340)}}
const fermer=sec=>{if(la&&!occupe)PF.rendu.quitte(()=>replie(sec))};
function replie(sec){
 const x=c();ferme(1);PF.live.quitte();cacher(false);PF.live.rend();PF.rendu.rend();
 const fini=()=>{occupe=la=false;tour++;x.draw();F.hidden=true;F.innerHTML='';N={};PF.fige=false;PF.run();PF.fiche.change&&PF.fiche.change('accueil')};
 x.recale();
 if(sec||PF.still){PF.menu('accueil');fini();return}
 occupe=true;menu('accueil');
 /* si on a fait défiler la page, la fenêtre n'est plus là pour se déplier : la fiche s'efface simplement */
 if(!$('.fw',F)||$('.fc',F).scrollTop>24){x.draw();const a=PF.anime(F,[{opacity:1,transform:'none'},{opacity:0,transform:'translateY(26px)'}],{duration:240,easing:'ease-in',fill:'forwards'});let b=0;const f=()=>{if(b)return;b=1;fini();a.cancel()};a.onfinish=f;setTimeout(f,500);return}
 if(K.fi.m)montee(-1,fini);else trajet(-1,fini)}

/* ---------- les gestes --------------------------------------------------------------------------------- */
function clic(e){
 if(occupe)return true;const b=e.target.closest('button'),v=e.target.closest('.voile');
 if(v){if(b&&b.dataset.l)PF.live.clic(e);else if(b&&ACTIONS[b.dataset.f])ACTIONS[b.dataset.f](b);else if(e.target===v)ferme();return true}
 if(!la||e.target.closest('.nav'))return false;
 if(on==='live'&&PF.live.clic(e))return true;
 const z=e.target.closest('.ici');if(z&&choisi&&(!b||z.contains(b))){place(z.dataset.b);return true}
 if(!b)return true;
 if(b.dataset.f==='retour'){if(PF.rendu.page()&&K.fi.m)PF.rendu.quitte(()=>tourne(-1));else fermer()}else if(b.dataset.o)montre(b.dataset.o);else if(b.dataset.dit)dis(b.dataset.dit);else if(ACTIONS[b.dataset.f])ACTIONS[b.dataset.f](b);return true}
addEventListener('keydown',e=>{if(e.key==='Escape'&&$('.voile:not([data-fin])'))ferme();else if(e.key==='Enter'){if(e.target.id==='pr')ajoute();else if(e.target.closest&&e.target.closest('.lim'))e.target.blur()}});
addEventListener('change',e=>{if(e.target.closest&&e.target.closest('.lim'))regle(e.target.value)});
addEventListener('focusin',e=>{if(e.target.closest&&e.target.closest('.lim'))e.target.select()});

PF.fiche={
 get la(){return la},get onglet(){return la?on:'accueil'},get occupe(){return occupe},get passe(){return!!K&&!!(K.fi.m||K.joue)},ouvrir,fermer,tourne,decolle,termine,clic,adresse,montre,ouvre,ferme,question,bas,
 /* répondre depuis l'accueil change aussi l'effectif de la fiche */
 reponse(r){suis(r)},
 /* choisir une situation : l'accueil se prépare dessous, la fiche s'ouvre dessus */
 cas(k,o){occupe=la=false;tour++;PF.fige=false;PF.live.reprend(k);K=k;suite=null;PF.arret();PF.monter(k.id);if(!c())return;F=$('.fi',stage());peupler();PF.live.prepare(k);if(o!=='accueil')ouvrir(o||k.fi.ouvre,1);if(k.enbas&&la&&on==='live')$('.fc',F).scrollTop=9999},
 remonter(){if(K)this.cas(K,la?on:'accueil')},
 geste(g){
  if(on==='live')return PF.live.geste(g);
  if(g==='repond'){const id=G.sans.find(i=>i!==K.fi.moi);if(id)bouge(()=>passe(id,compte('conv')<limite?'conv':'att'));return!!id}
  if(g==='desiste'){const L=G.conv.filter(i=>!J[i].coach&&!J[i].invite&&i!==K.fi.moi),id=L[Math.floor(Math.random()*L.length)];if(id)bouge(()=>{passe(id,'abs');promeut()});return!!id}},
 get etat(){return{G,J,limite,choisi}}};
})();
