/* compo.js : l'onglet Compo de la fiche.
   Contre un adversaire, le coach prépare son équipe puis la publie, et tout le monde la voit. Entre nous, il partage les joueurs en deux équipes, puis les place.
   Partout la même disposition : le terrain en pleine largeur, avec une photo et un prénom par joueur, rien d'autre ; les remplaçants dessous ; ce qu'il y a à faire en bas, sous le pouce.
   Les mots et les règles sont ceux de l'appli d'aujourd'hui. Rien ne tourne en continu. */
(function(){
const {$,$$,ico,anime,clamp}=PF,{LIGNES,noms,encre}=PF.pelouse;
/* K : la situation ; S : la composition ; P : l'onglet ouvert ; F : la fiche ; J : les joueurs ; N : la case de chacun ; sel : ce qui est touché */
let K=null,S=null,P=null,F=null,J={},N={},sel=null;
const stage=()=>$('#stage'),fait=h=>{const t=document.createElement('template');t.innerHTML=h.trim();return t.content.firstElementChild};

/* ---------- les dispositifs --------------------------------------------------------------------------- */
/* entre nous, l'appli choisit toute seule le dispositif d'après le nombre de joueurs */
const AUTO=[null,['1','GB:50,85'],['1','GB:50,85 MC:50,38'],['1-1','GB:50,85 DC:50,64 BU:50,23'],['2-1','GB:50,85 DCG:34,65 DCD:66,65 BU:50,23'],['1-2-1','GB:50,85 DC:50,67 MCG:34,44 MCD:66,44 BU:50,22'],
 ['2-2-1','GB:50,85 DCG:34,66 DCD:66,66 MCG:34,44 MCD:66,44 BU:50,22'],['2-3-1','GB:50,85 DCG:34,67 DCD:66,67 MCG:24,44 MC:50,42 MCD:76,44 BU:50,21'],['3-3-1','GB:50,85 DCG:24,66 DC:50,69 DCD:76,66 MCG:24,43 MC:50,42 MCD:76,43 BU:50,21'],
 ['3-3-2','GB:50,85 DCG:24,66 DC:50,69 DCD:76,66 MCG:24,43 MC:50,42 MCD:76,43 BUG:38,20 BUD:62,20'],['3-4-2','GB:50,85 DCG:24,66 DC:50,69 DCD:76,66 MG:15,43 MCG:38,45 MCD:62,45 MD:85,43 BUG:38,20 BUD:62,20'],
 ['4-3-3','GB:50,85 DG:12,64 DCG:36,69 DCD:64,69 DD:88,64 MCG:30,43 MC:50,46 MCD:70,43 AG:18,20 BU:50,16 AD:82,20']];
/* les joueurs de côté ne sont plus collés à la ligne de touche : tout le monde se rapproche un peu du milieu, dans les mêmes proportions */
const large=x=>50+(x-50)*.9;
const PLANS=new Map(),lit=t=>{if(!PLANS.has(t))PLANS.set(t,t.split(' ').map(x=>{const[p,c]=x.split(':'),[a,b]=c.split(',');return{p,x:large(+a),y:+b}}));return PLANS.get(t)};
const e=()=>S.E[S.q],plan=q=>lit(S.nous?AUTO[clamp(q.L.length,1,11)][1]:PF.systemes[q.sys]),code=q=>S.nous?(q.L.length?AUTO[clamp(q.L.length,1,11)][0]:'–'):q.sys;
const poste=(id,q=e())=>Object.keys(q.T).find(p=>q.T[p]===id),places=q=>Object.keys(q.T).length;
/* chacun va au poste le plus proche du sien, comme dans l'appli ; le gardien reste gardien */
function affecte(A,Q){
 const cout=(a,j)=>((a.x-Q[j].x)**2+(a.y-Q[j].y)**2)/1e4+(J[a.id].g&&Q[j].p!=='GB'?100:0),memo=new Map();
 const f=(i,m)=>{if(i===A.length)return[0,[]];const k=i*4096+m;if(memo.has(k))return memo.get(k);let b=[1e9,[]];for(let j=0;j<Q.length;j++)if(!(m>>j&1)){const r=f(i+1,m|1<<j),v=cout(A[i],j)+r[0];if(v<b[0])b=[v,[j,...r[1]]]}memo.set(k,b);return b};
 const T={};f(0,0)[1].forEach((j,i)=>T[Q[j].p]=A[i].id);return T}
const ouSont=(q,D=plan(q))=>D.filter(d=>q.T[d.p]).map(d=>({id:q.T[d.p],x:d.x,y:d.y}));

/* ---------- la composition ------------------------------------------------------------------------------ */
const liste=t=>(t||'').split('|').filter(Boolean),couples=t=>Object.fromEntries(liste(t).map(x=>x.split(':')));
function prepare(k){
 quitte();K=k;sel=null;N={};const c=k.compo;if(!c){S=null;return}
 J={};c.joueurs.forEach(([n,i,g])=>J[n]={n,i,g});for(const x of liste(c.fois)){const[n,v]=x.split(':');J[n].fois=parseInt(v);J[n].der=v.endsWith('!')}
 const tous=c.joueurs.map(x=>x[0]);
 if(c.eq){S={nous:1,vue:c.vue,mode:c.mode||'papier',q:c.q||0,G:c.groupes.map(([t,l])=>[t,liste(l)]),E:c.eq.map(x=>({kit:x.kit,nom:x.nom||'',auto:!x.nom,L:liste(x.L),T:couples(x.T)}))};S.E.forEach(q=>{reste(q);nomme(q)})}
 else{const T=couples(c.onze);S={vue:c.vue,q:0,publie:c.vue!=='prepare',sale:0,film:c.film,E:[{kit:k.fi.maillot||0,sys:c.sys||'4-2-1-3',T,B:c.banc?liste(c.banc):tous.filter(n=>!Object.values(T).includes(n))}]}}}
/* entre nous : ceux de l'équipe qui n'ont pas encore de place sur le terrain */
const reste=q=>q.B=q.L.filter(n=>!Object.values(q.T).includes(n));
const agit=()=>S.vue==='prepare'||S.vue==='nous',papier=()=>S.vue==='nous'&&S.mode==='papier',libres=()=>S.G.flatMap(g=>g[1]).filter(n=>!S.E.some(q=>q.L.includes(n)));
const chez=id=>S.E.findIndex(q=>q.L.includes(id)),joueurs=n=>`${n} joueur${n>1?'s':''}`;
/* le nom proposé : la couleur du maillot. Dès que le coach en écrit un autre, c'est le sien qui reste */
const TEINTES=[['Rouges','#d71932'],['Blancs','#ffffff'],['Bleus','#1a4ac0'],['Noirs','#15191d'],['Jaunes','#ffd21f'],['Verts','#168a3c'],['Oranges','#ff7a1a'],['Violets','#7b4bd6'],['Roses','#f27bb0'],['Gris','#8a949e'],['Bordeaux','#7a1730'],['Bleu ciel','#7cc4ee']];
const rvb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)),couleur=h=>{const a=rvb(h);let b=1e9,r='';for(const[n,t]of TEINTES){const v=rvb(t),d=a.reduce((s,x,i)=>s+(x-v[i])**2*[2,4,3][i],0);if(d<b){b=d;r=n}}return r};
const nomme=q=>{if(q.auto)q.nom='Les '+couleur(PF.maillots()[q.kit].j.m)};
const teint=(n,kit)=>{const k=PF.maillots()[kit],s=n.style;s.setProperty('--c1',k.j.m);s.setProperty('--c2',encre(k.j.m,k.j.f));s.setProperty('--g1',k.g.m);s.setProperty('--g2',encre(k.g.m,k.g.f))};

/* ---------- ce qui est affiché --------------------------------------------------------------------------- */
/* une liste de blocs [clé, dessin, mise à jour] : ceux qui restent ne sont pas refaits */
function zone(par,L){
 const la=new Map([...par.children].map(n=>[n.dataset.z,n]));
 L.forEach(([z,h,maj],i)=>{let n=la.get(z);la.delete(z);if(!n||n.h!==h){const m=fait(h);m.dataset.z=z;m.h=h;if(n)n.remove();n=m}if(par.children[i]!==n)par.insertBefore(n,par.children[i]||null);if(maj)maj(n)});
 la.forEach(n=>n.remove())}
const FILM=t=>`<button class="noir" data-l="film" type="button">${ico('play')}<span>${t}</span></button>`;
const HAUT={
 prepare:`<section class="bloc cp" aria-label="Préparer la composition"><button class="cs" data-l="systeme" type="button"><span>Dispositif</span><b></b>${ico('bas')}</button><button class="noir" data-l="simule" type="button"><span>Simuler une composition</span></button></section>`,
 lit:`<section class="bloc cp pub" aria-label="Composition"><p><span></span><b></b></p>${FILM('Aperçu de la vidéo')}</section>`,
 nous:`<section class="bloc cp nous" aria-label="Les deux équipes"><p class="aff"></p><button class="rd" data-l="mode" data-m="papier" type="button"><i>${ico('papier')}</i><span>Sur papier</span></button><button class="rd" data-l="mode" data-m="terrain" type="button"><i>${ico('ballon')}</i><span>Sur terrain</span></button></section>`};
const mots=t=>t.replace(' ','&nbsp;');
function majHaut(n){
 if(S.nous){const l=libres().length;PF.mot($('.aff',n),!l?`${ico('check')}<b>Tous les joueurs sont répartis.</b>`:papier()?'<b>Touche un joueur, puis son équipe.</b>':`<span>Non affectés</span><b>${joueurs(l)}</b>`);$$('.rd',n).forEach(b=>b.setAttribute('aria-pressed',b.dataset.m===S.mode));return}
 if(S.vue==='prepare'){PF.mot($('b',n),code(e()));return}
 const coach=S.vue!=='joueur';PF.mot($('p span',n),coach?'Composition publiée':'Dispositif');PF.mot($('b',n),coach?`Dispositif ${mots(code(e()))}`:code(e()))}
/* le terrain, puis ceux qui n'y sont pas. Les petits chiffres ne sont que là, avec leur explication : rien ne s'ajoute sur la pelouse */
const JEU=()=>`<div class="jeu"><section class="ter" aria-label="Terrain">${LIGNES}<div class="places"></div></section><section class="banc" data-l="banc" aria-label="Remplaçants"><h3><span class="hn"></span> <span class="nb"></span></h3><div class="lb"></div><p class="leg" hidden></p></section></div>`;
const EQUIPES=()=>`<div class="deq" role="group" aria-label="Quelle équipe regarder">${[0,1].map(i=>`<button data-l="voir" data-i="${i}" type="button"><i></i><span><b></b><small></small></span></button>`).join('')}</div>`;
function majEquipes(n){$$('button',n).forEach((b,i)=>{const q=S.E[i];b.setAttribute('aria-pressed',i===S.q);const m=$('i',b);if(m.v!==q.kit){m.v=q.kit;m.innerHTML=PF.maillot(PF.maillots()[q.kit])}$('b',b).textContent=q.nom;const c=S.vue!=='nousrien'&&q.L.length?code(q):'';PF.mot($('small',b),c);$('small',b).hidden=!c})}
/* ce que veulent dire les petits chiffres */
const fois=(n,x='')=>`<b class="fs ${x}">${n}</b>`;
const legende=B=>{const L=B.map(id=>J[id]).filter(j=>j.fois);return L.length?`<span>${fois(2)}Matchs commencés sur le banc</span>${L.some(j=>j.der)?`<span>${fois(2,'der')}dont le dernier</span>`:''}`:''};
const seule=(t,c='')=>`<section class="bloc seule ${c}"><p>${t}</p></section>`;
function blocs(){
 const v=S.vue,q=e();
 if(v==='rien')return[['m',seule('Composition non publiée.')]];
 if(v==='nousrien')return[['eq',EQUIPES(),majEquipes],['m',seule('Les compositions ne sont pas encore en ligne.')]];
 const L=[];
 if(v==='nous')L.push(['cp',HAUT.nous,majHaut]);else if(v!=='nousj')L.push(['cp',v==='prepare'?HAUT.prepare:HAUT.lit,majHaut]);
 if(papier()){const l=libres();if(l.length)L.push(['lib',LIBRES,majLibres]);L.push(['pap',PAPIER,majPapier]);return L}
 if(S.nous)L.push(['eq',EQUIPES(),majEquipes]);
 L.push(['jeu',JEU(),jeu]);
 if(v==='nousj'&&q.B.length&&q.L.length<12)L.push(['dit',`<p class="dit">Pas encore placé : ${q.B.join(', ')}.</p>`]);
 return L}
function dessine(){if(!P||!S)return;P.classList.toggle('nu',S.nous&&!papier());zone(P,blocs());marque();if(!P.classList.contains('net'))panneau()}

/* --- un joueur : une seule case pour lui, qui passe du banc au terrain, ou d'une équipe à l'autre --- */
function case_(id,rang){
 let n=N[id];const a=agit(),c=[a,!!rang].join();if(n&&n.c!==c)n=null;
 if(!n){n=N[id]=document.createElement(a?'button':'div');n.c=c;n.a=a;n.dataset.j=id;n.className='jt'+(J[id].g?' gb':'')+(rang?' rang':'');if(a){n.type='button';n.dataset.l='j'}
  /* combien de matchs il a commencés sur le banc : seulement pour celui qui compose */
  const f=J[id].fois&&a&&!rang?fois(J[id].fois,J[id].der?'der':''):'';n.innerHTML=`${PION(id,J[id].i)}<span class="et">${id}</span>${f}`}
 return n}
const dite=(id,p)=>`${id}${p?', '+p:''}${J[id].fois?`, ${J[id].fois} match${J[id].fois>1?'s':''} commencé${J[id].fois>1?'s':''} sur le banc${J[id].der?', dont le dernier':''}`:''}`;
function jeu(n){
 const q=e(),B=$('.lb',n),Q=$('.places',n),plus=S.nous&&q.L.length>11&&places(q)>=11;teint(n,q.kit);
 PF.mot($('.hn',n),!S.nous||plus?'Remplaçants':'À placer');const g=agit()?legende(q.B):'',l=$('.leg',n);PF.mot(l,g);l.hidden=!g;PF.mot($('.nb',n),String(q.B.length));$('.banc',n).classList.toggle('vide',S.nous&&!q.B.length||S.vue==='nousj'&&!plus);
 B.replaceChildren(...q.B.map(id=>{const c=case_(id);if(c.a)c.setAttribute('aria-label',dite(id,S.nous&&!plus?'à placer':'banc'));c.style.left=c.style.top='';return c}));
 const ici=[];plan(q).forEach(({p,x,y})=>{const id=q.T[p];let c;
  if(id){c=case_(id);if(c.a)c.setAttribute('aria-label',dite(id,p))}else if(agit())c=$(`.po[data-p=${p}]`,Q)||fait(`<button class="po" data-l="p" data-p="${p}" type="button" aria-label="${p}, poste libre"><i>${ico('plus')}${p}</i></button>`);else return;
  c.style.left=x+'%';c.style.top=y+'%';ici.push(c)});
 [...Q.children].forEach(c=>{if(!ici.includes(c))c.remove()});ici.forEach((c,i)=>{if(Q.children[i]!==c)Q.insertBefore(c,Q.children[i]||null)});
 if(n.isConnected)range(n)}
/* les prénoms restent à l'intérieur des lignes de touche */
const range=n=>{const T=$('.ter',n||P);if(T&&T.clientWidth)noms(P,Math.round(T.clientWidth*.0488)+1)};
/* ce qui est touché passe au rouge, là où il peut aller s'entoure de blanc */
function marque(){
 if(!P)return;const j=sel&&sel.j;$$('.jt[data-l]',P).forEach(n=>n.setAttribute('aria-pressed',j===n.dataset.j));$$('.po',P).forEach(n=>n.setAttribute('aria-pressed',!!sel&&sel.p===n.dataset.p));
 if(papier()){const i=j?chez(j):-1;$$('.eqp',P).forEach((n,k)=>n.classList.toggle('vise',!!j&&k!==i));const l=$('.lib',P);if(l)l.classList.toggle('vise',!!j&&i>=0);return}
 const T=$('.ter',P);if(!T)return;T.classList.toggle('vise',!!j);$('.banc',P).classList.toggle('vise',!!j&&!!poste(j))}

/* --- entre nous, sur papier : ceux qui n'ont pas d'équipe, par poste, puis les deux équipes côte à côte --- */
const LIBRES='<section class="bloc lib" data-l="libre" aria-label="Non affectés"><h3>Non affectés <span class="nb"></span></h3><div class="grs"></div></section>';
function majLibres(n){
 const l=libres();PF.mot($('.nb',n),String(l.length));
 zone($('.grs',n),S.G.map(([t,L])=>[t,L.filter(id=>l.includes(id))]).filter(g=>g[1].length).map(([t,L])=>[t,`<div class="gr"><h4>${t} <span></span></h4><div class="ll"></div></div>`,g=>{PF.mot($('h4 span',g),String(L.length));$('.ll',g).replaceChildren(...L.map(id=>rang(id)))}]))}
const rang=id=>{const n=case_(id,1);n.setAttribute('aria-label',id);return n};
const PAPIER=`<div class="pap">${[0,1].map(i=>`<section class="eqp" data-l="eq" data-i="${i}" aria-label="Équipe ${i+1}"><h3>Équipe ${i+1}<span class="nj"></span></h3><label class="cs ne"><span class="vh">Nom de l’équipe ${i+1}</span><textarea data-i="${i}" rows="1" maxlength="40" autocomplete="off" spellcheck="false"></textarea>${ico('crayon')}</label><button class="noir cm2" data-l="maillot" data-i="${i}" type="button"><i></i><span>Changer le maillot</span></button><div class="ll"></div></section>`).join('')}</div>`;
function majPapier(n){
 $$('.eqp',n).forEach((s,i)=>{const q=S.E[i],m=$('.cm2 i',s),c=$('textarea',s);teint(s,q.kit);PF.mot($('.nj',s),joueurs(q.L.length));if(m.v!==q.kit){m.v=q.kit;m.innerHTML=PF.maillot(PF.maillots()[q.kit])}
  if(c!==document.activeElement&&c.value!==q.nom)c.value=q.nom;$('.ll',s).replaceChildren(...q.L.map(rang));$('.ll',s).classList.toggle('vide',!q.L.length)});
 $$('textarea',n).forEach(ajuste)}
/* le nom d'équipe prend deux ou trois lignes s'il est long : il ne rapetisse pas, et rien n'est caché */
const ajuste=c=>{c.style.height='0';const h=c.scrollHeight;c.style.height=h?h+'px':''};

/* le bas de l'écran. Dès qu'une place ou un joueur du terrain est touché, les remplaçants y montent : le terrain reste devant les yeux, et le choix est sous le pouce */
const POSTES=[[/^GB/,'gardien'],[/^DG$/,'arrière gauche'],[/^DD$/,'arrière droit'],[/^D/,'défenseur central'],[/^MG$/,'milieu gauche'],[/^MD$/,'milieu droit'],[/^MD/,'milieu défensif'],[/^MO/,'milieu offensif'],[/^M/,'milieu central'],[/^AG/,'ailier gauche'],[/^AD/,'ailier droit'],[/./,'buteur']],metier=p=>POSTES.find(x=>x[0].test(p))[1];
const FERME=`<button class="cr" data-l="annule" type="button" aria-label="Fermer">${ico('close')}</button>`;
function choix(){
 const q=e(),j=sel.j,p=sel.p||poste(j);if(!p)return`<div class="cx"><div class="cxh"><p>Touche une place pour ${j}.</p>${FERME}</div></div>`;
 return`<div class="cx"><div class="cxh"><p>${j?`<b>${j}</b><span>Touche celui qui prend sa place.</span>`:`Qui joue ${metier(p)} ?`}</p>${j?`<button class="noir" data-l="banc" type="button">${S.nous&&q.L.length<12?'Retirer':'Sur le banc'}</button>`:''}${FERME}</div>${q.B.length?`<div class="cxl">${q.B.map(id=>`<button class="jt${J[id].g?' gb':''}" data-l="prend" data-j="${id}" type="button" aria-label="${dite(id,'')}">${PION(id,J[id].i)}<span class="et">${id}</span>${J[id].fois?fois(J[id].fois,J[id].der?'der':''):''}</button>`).join('')}</div>`:j?'':'<p class="cxv">Il ne reste personne sur le banc.</p>'}</div>`}
/* le bas change de hauteur : le grand monte, ou s'en va, sans que la page saute */
function panneau(){
 const r=$('.rep',F),h0=r.hidden?0:r.offsetHeight,v0=r.v,av=PF.still||!h0?null:r.cloneNode(true);r.style.marginTop='';PF.fiche.bas();if(!av||r.hidden||r.v===v0)return;
 const h1=r.offsetHeight,d=h1-h0;if(d>1){r.style.marginTop=-d+'px';const a=anime(r,[{transform:`translateY(${d}px)`},{transform:'none'}],{duration:280});a.onfinish=a.oncancel=()=>{r.style.marginTop='';if(sel&&!gliss.v&&P)papier()?visible():cadre()}}
 else if(d<-1){av.classList.add('part');av.inert=true;r.before(av);const a=anime(av,[{transform:'none'},{transform:`translateY(${h0+12}px)`}],{duration:240,easing:'cubic-bezier(.5,0,.9,.6)',fill:'forwards'});a.onfinish=a.oncancel=()=>av.remove()}}
const maillotDe=i=>`<i>${PF.maillot(PF.maillots()[S.E[i].kit])}</i>`;
function bas(){
 if(!S)return'';const v=S.vue;
 if(agit()&&!papier()&&sel&&!gliss.v)return choix();
 if(v==='prepare')return`<div class="bc un3">${FILM('Aperçu')}<button class="rouge" data-l="garde" type="button">Enregistrer</button></div>`;
 if(v==='publiee')return'<button class="noir" data-l="modifie" type="button">Modifier la composition</button>';
 if(v==='verrou')return`<div class="bc ver">${ico('verrou')}<p>Composition modifiable depuis le Live, jusqu’au coup d’envoi.</p><button class="rouge" data-l="live" type="button">Ouvrir le Live</button></div>`;
 if(v!=='nous')return'';
 if(papier()&&sel&&sel.j){const i=chez(sel.j),B=[0,1].filter(k=>k!==i).map(k=>`<button class="noir vq" data-l="vers" data-i="${k}" type="button">${maillotDe(k)}<span>${S.E[k].nom}</span></button>`);if(i>=0)B.push('<button class="noir vq" data-l="vers" data-i="-1" type="button"><span>Non affecté</span></button>');return`<div class="va2"><h3>Équipe de ${sel.j}</h3><div class="bc deux2">${B.join('')}</div></div>`}
 return'<div class="bc nous2"><button class="noir" data-l="zero" type="button">Réinitialiser</button><button class="rouge" data-l="garde" type="button">Enregistrer la composition</button></div>'}
function basMaj(r){
 const l=$('.cxl',r);if($('.cx',r))teint(r,e().kit);if(l)l.style.maxHeight=Math.round(F.clientHeight*.4)+'px';
 if(S.vue==='prepare'&&$('.un3',r)){$('.noir',r).disabled=!places(e());$('.rouge',r).disabled=!S.sale}
 const z=$('[data-l=zero]',r);if(z)z.disabled=!S.E.some(q=>q.L.length)}

function monte(p){
 P=p;F=$('.fi',stage());N={};if(!S){p.innerHTML='';return}
 p.innerHTML='';p.classList.add('net');dessine();if($('.jeu',p))range();void p.offsetWidth;p.classList.remove('net');
 if(S.film){S.film=0;const s=S;p.classList.add('tourne');const va=()=>{if(S!==s||P!==p||!p.isConnected||PF.film.la)return;if(PF.fiche.occupe){setTimeout(va,60);return}film();if(!PF.film.la)p.classList.remove('tourne')};setTimeout(va,PF.still?60:260)}}
function quitte(){if(PF.film)PF.film.quitte();P=null;lache();const m=$('.toast',stage());if(m)m.style.bottom=m.style.width=''}

/* ---------- le mouvement ------------------------------------------------------------------------------------
   On note où est chacun, on change, on regarde où il est arrivé, puis il y va en glissant : de simples déplacements, confiés au téléphone */
const boite=n=>n.getBoundingClientRect(),centre=n=>{const r=boite($('.pion',n)||n);return{x:r.left+r.width/2,y:r.top+r.height/2}},DOUCE='cubic-bezier(.45,.05,.15,1)';
let page=[],depart=null;const fige=()=>{page.forEach(a=>a.finish());page=[]};
function bouge(change,D=560,pas=0){
 const suite=()=>{change();dessine()};fige();if(!P||PF.still){suite();return}
 const pere=n=>n.closest('.ter,.lb,.ll'),rouge=sel&&sel.j,BL=()=>[...P.children],SB=()=>$$('.gr',P),HA=()=>$$('.banc,.lib,.eqp',P);
 const yB=new Map(BL().map(n=>[n,boite(n).top])),yS=new Map(SB().map(n=>[n,boite(n).top-boite(n.closest('.lib')).top])),hA=new Map(HA().map(n=>[n,n.offsetHeight])),av=new Map(),vides=new Map($$('.po',P).map(n=>[n.dataset.p,n]));
 $$('.jt',P).forEach(n=>{const p=pere(n),c=centre(n),r=boite(p),s=getComputedStyle(n);av.set(n.dataset.j,{p,x:c.x,y:c.y,rx:c.x-r.left,ry:c.y-r.top,c1:s.getPropertyValue('--c1'),c2:s.getPropertyValue('--c2'),t:parseFloat(s.getPropertyValue('--p'))||40})});
 /* choisi en bas de l'écran : c'est de là qu'il part */
 if(depart&&av.has(depart.id))Object.assign(av.get(depart.id),depart,{p:null});
 suite();if(!P)return;
 BL().forEach(n=>{const a=yB.get(n);if(a===undefined){anime(n,[{opacity:0},{opacity:1}],{duration:320});return}const y=a-boite(n).top;if(Math.abs(y)>1)anime(n,[{transform:`translateY(${y}px)`},{transform:'none'}],{duration:D,easing:DOUCE})});
 const cartes=new Map($$('.jt',P).map(n=>[n,centre(n)]));
 SB().forEach(n=>{const a=yS.get(n);if(a===undefined)return;const d=a-(boite(n).top-boite(n.closest('.lib')).top);if(Math.abs(d)>1)anime(n,[{transform:`translateY(${d}px)`},{transform:'none'}],{duration:D,easing:DOUCE})});
 HA().forEach(n=>{const a=hA.get(n),b=n.offsetHeight;if(a&&Math.abs(a-b)>1)anime(n,[{height:a+'px'},{height:b+'px'}],{duration:D,easing:DOUCE})});
 const f0=boite(F),z=boite($('.fc',F)),re=$('.rep',F),vue={haut:z.top,bas:re.hidden?z.bottom:Math.min(z.bottom,boite(re).top)};let k=0;
 [...cartes].forEach(([n,c])=>{const o=av.get(n.dataset.j),p=pere(n);if(!o){anime(n,[{opacity:0,transform:'scale(.7)'},{opacity:1,transform:'none'}],{duration:D});return}
  if(o.p===p&&!pas){const r=boite(p),x=o.rx-c.x+r.left,y=o.ry-c.y+r.top;if(Math.abs(x)+Math.abs(y)>1)anime(n,[{transform:`translate(${x}px,${y}px)`},{transform:'none'}],{duration:D,easing:DOUCE});return}
  if(Math.abs(o.x-c.x)+Math.abs(o.y-c.y)<2)return;const de=pas*k++;vol(n,o,c,f0,vue,D,rouge===n.dataset.j,k,de)});
 /* une place qui se remplit s'efface sous le joueur ; une place qui se libère réapparaît */
 const Q=$('.places',P),q=S.vue==='prepare'||S.vue==='nous'&&!papier()?e():null;
 if(Q&&q){vides.forEach((n,p)=>{if(n.isConnected||!q.T[p])return;n.setAttribute('aria-pressed','false');n.style.pointerEvents='none';Q.prepend(n);const i=[...cartes.keys()].filter(c=>c.closest('.ter')).findIndex(c=>c.dataset.j===q.T[p]),a=anime(n,[{opacity:1},{opacity:0,transform:'scale(.6)'}],{duration:D*.72,delay:pas*Math.max(0,i),easing:'ease-in',fill:'forwards'}),f=()=>n.remove();a.onfinish=a.oncancel=f});
  $$('.po',P).forEach(n=>{if(!vides.has(n.dataset.p))anime(n,[{opacity:0,transform:'scale(.6)'},{opacity:1,transform:'none'}],{duration:D})})}}
/* un joueur qui change d'endroit vole au-dessus du reste. D'une équipe à l'autre, il change de maillot en route */
function vol(n,o,c,f0,vue,D,rouge,k,de){
 /* un bout du chemin est hors de l'écran : il part du bord, ou il s'y arrête */
 const bord=u=>clamp(u,vue.haut-10,vue.bas-8),y0=o.id?o.y:bord(o.y),y1=bord(c.y),loin=y0!==o.y,fuit=y1!==c.y;if(loin&&fuit)return;
 const v=document.createElement('div'),x=c.x-o.x,y=y1-y0,h=(k%2?1:-1)*Math.min(26,Math.abs(x)*.16+8),s=v.style,ap=getComputedStyle(n);v.className='volj'+(J[n.dataset.j].g?' gb':'')+(n.classList.contains('rang')?' rang':'');v.innerHTML=$('.pion',n).outerHTML+`<span class="et">${n.dataset.j}</span>`;s.left=o.x-f0.left+'px';s.top=y0-f0.top+'px';
 for(const w of['--g1','--g2','--p'])s.setProperty(w,ap.getPropertyValue(w));s.setProperty('--c1',o.c1);s.setProperty('--c2',o.c2);F.append(v);if(ap.getPropertyValue('--c1')!==o.c1){void v.offsetWidth;s.setProperty('--c1',ap.getPropertyValue('--c1'));s.setProperty('--c2',ap.getPropertyValue('--c2'))}
 const e0=o.t/(parseFloat(ap.getPropertyValue('--p'))||40);
 const a=anime(v,[{transform:`scale(${e0})`,opacity:loin?0:1},{offset:.5,transform:`translate(${x*.5}px,${y*.5+h}px) scale(1.15)`,opacity:1},{transform:`translate(${x}px,${y}px) scale(1)`,opacity:fuit?0:1}],{duration:D,delay:de,easing:DOUCE,fill:'both'});
 const nu=getComputedStyle($('.et',v)).backgroundColor;anime($('.et',v),[{backgroundColor:rouge?'#d71932':nu},{offset:.6,backgroundColor:rouge?'#d71932':nu},{backgroundColor:nu}],{duration:D,delay:de,easing:'linear',fill:'both'});
 anime(n,[{opacity:0},{opacity:0}],{duration:D+de});a.onfinish=a.oncancel=()=>v.remove()}
/* le terrain à l'écran dès qu'on touche quelque chose : la page glisse juste ce qu'il faut. S'il est trop grand, on garde au moins la place touchée */
function cadre(net){
 const c=$('.fc',F),t=$('.ter',P),r=$('.rep',F);if(!c||!t||!agit()&&!net)return;fige();
 let y=-c.scrollTop;for(let n=t;n&&n!==F;n=n.offsetParent)y+=n.offsetTop;
 const z=t.offsetHeight,h=c.offsetTop+8,b=F.clientHeight-(r.hidden?0:r.offsetHeight+10)-10;let d=y>h?Math.max(0,Math.min(y-h,y+z-b)):y+z<b?Math.max(y+z-b,y-h):0;
 const p=!net&&sel&&(sel.p||poste(sel.j)),q=p&&plan(e()).find(x=>x.p===p);
 if(q&&z>b-h){const m=y-d+q.y/100*z,R=parseFloat(P.style.getPropertyValue('--p'))/2||28;if(m-R-14<h)d+=m-R-14-h;else if(m+R+36>b)d+=m+R+36-b}
 if(Math.abs(d)>=4)coule(c,d,net)}
/* la page défile de d points, en douceur */
function coule(c,d,net){
 const av=c.scrollTop;c.scrollTop=av+d;const g=c.scrollTop-av;if(PF.still||!g||net)return;
 page=[...c.children].map(n=>anime(n,[{transform:`translateY(${g}px)`},{transform:'none'}],{duration:420}))}

/* ---------- toucher ------------------------------------------------------------------------------------------ */
/* le petit message : toujours au-dessus des boutons du bas, et juste à la taille de son texte */
const dis=t=>{
 PF.toast(t);const m=$('.toast',stage()),v=$('.voile:not([data-fin]) .boite .rouge',stage()),r=v||F&&$('.rep',F),z=v?v.closest('.boite'):stage(),g=document.createRange();m.style.width='';
 m.style.bottom=r&&!r.hidden?boite(z).bottom-boite(r).top+10+'px':'';g.selectNodeContents(m);m.style.width=Math.ceil(g.getBoundingClientRect().width)+37+'px'};
/* z : {j: un joueur} ou {p: un poste libre} ou {b: le banc} */
const montre=z=>{const c=$('.fc',F),y=c.scrollTop;sel=z;marque();panneau();c.scrollTop=y;if(z)cadre()};
function touche(z,suite){
 const q=e(),p=z.p||z.j&&poste(z.j);
 if(!sel){if(!z.b)montre(z);return}
 const a=sel,pa=a.p||poste(a.j);
 if(a.j?a.j===z.j:a.p===z.p&&!z.b){montre(null);return}
 if(z.b){if(pa&&a.j)bouge(()=>{sel=null;S.sale=1;delete q.T[pa];q.B.push(a.j)});else montre(null);return}
 /* deux joueurs du banc, ou deux places vides : on change simplement de choix */
 if(!pa&&!p||a.p&&z.p){montre(z);return}
 bouge(()=>{sel=null;S.sale=1;
  if(pa&&p){const x=q.T[pa],y=q.T[p];delete q.T[pa];delete q.T[p];if(x)q.T[p]=x;if(y)q.T[pa]=y;return}
  const id=pa?z.j:a.j,o=pa||p,v=q.T[o];q.B.splice(q.B.indexOf(id),1);if(v)q.B.push(v);q.T[o]=id;if(suite)sel=suite(q,o)});if(sel)cadre()}
/* le terrain se remplit d'une traite : une place vide remplie, la suivante s'allume, jusqu'à la dernière */
const suivante=vide=>(q,o)=>{if(!vide||!q.B.length)return null;const D=plan(q),i=D.findIndex(d=>d.p===o),n=[...D.slice(i+1),...D.slice(0,i)].find(d=>!q.T[d.p]);return n?{p:n.p}:null};
function prend_(b){if(!sel)return;const c=centre(b);depart={id:b.dataset.j,x:c.x,y:c.y,t:$('.pion',b).offsetWidth};touche({j:b.dataset.j},suivante(!!sel.p));depart=null}
/* sur papier : on touche un joueur, puis son équipe, en bas ou dans la page */
function choisit(id){const y=$('.fc',F).scrollTop;sel=sel&&sel.j===id?null:{j:id};marque();panneau();$('.fc',F).scrollTop=y;visible()}
/* le panneau du bas vient de grandir : le joueur choisi reste visible au-dessus */
function visible(){const n=sel&&N[sel.j];if(!n)return;const d=boite(n).bottom+12-(boite(F).top+F.clientHeight-$('.rep',F).offsetHeight-10);if(d>0){fige();coule($('.fc',F),d)}}
/* une équipe qui change de taille change de dispositif : ceux qui sont déjà placés vont au poste le plus proche */
function envoie(id,i){
 const de=chez(id);if(de===i){sel=null;marque();panneau();return}
 bouge(()=>{sel=null;for(const k of[de,i]){if(k<0)continue;const q=S.E[k],A=ouSont(q).filter(a=>a.id!==id);q.L=k===i?[...q.L,id]:q.L.filter(x=>x!==id);const D=plan(q);q.T=q.L.length&&A.length?affecte(A.slice(0,D.length),D):{};reste(q)}})}

/* ---------- les feuilles et les questions ----------------------------------------------------------------------- */
const feuille=(t,h)=>PF.fiche.ouvre(`<div class="tt"><h2>${t}</h2><button class="cr" data-f="non" type="button" aria-label="Fermer">${ico('close')}</button></div><div class="dl">${h}</div>`,1,'long'),ferme=()=>PF.fiche.ferme(),question=(...a)=>PF.fiche.question(...a);
function systeme(){
 feuille('Dispositif',`<div class="gr2">${Object.keys(PF.systemes).map(s=>`<button class="noir" data-l="sys" data-s="${s}" aria-pressed="${s===e().sys}" type="button">${s}</button>`).join('')}</div>`);const b=$('.gr2 [aria-pressed=true]',stage()),d=$('.dl',stage());if(b)d.scrollTop=b.offsetTop-d.offsetTop-d.clientHeight/2+25}
function change(s){const q=e();if(s===q.sys)return;const A=ouSont(q),D=lit(PF.systemes[s]);bouge(()=>{sel=null;S.sale=1;q.sys=s;q.T=affecte(A,D)},700)}
/* la simulation : l'appli propose le onze de ceux qui ont le plus joué, chacun rejoint sa place l'un après l'autre */
function simule(){
 const q=e(),n=places(q),m=couples(K.compo.modele),fini=()=>{const D=lit(PF.systemes['4-2-1-3']),A=D.map(d=>({id:m[d.p],x:d.x,y:d.y})).filter(a=>J[a.id]);
  /* d'abord tout le terrain à l'écran, ensuite le mouvement */
  montre(null);cadre();setTimeout(()=>{if(S&&S.vue==='prepare'&&S.E[0]===q&&P)bouge(()=>{sel=null;S.sale=1;const T=affecte(A,plan(q)),O=Object.values(T);q.B=[...q.B,...Object.values(q.T)].filter(x=>!O.includes(x));q.T=T},520,90)},page.length?440:0)};
 if(n)question('Simuler une composition',`${n>1?`Les ${n} joueurs déjà placés sur le terrain seront repositionnés`:'Le joueur déjà placé sur le terrain sera repositionné'}. Le dispositif ${q.sys} est conservé.`,'Simuler',fini);else fini()}
function garde(){
 if(!S.nous){const f=()=>{bouge(()=>{sel=null;S.publie=1;S.sale=0;S.vue='publiee'});dis('Composition enregistrée.')};if(S.publie)f();else question('Publier la composition ?','Publier la composition enverra une notification à tous les joueurs convoqués.','Valider',f);return}
 if(S.mode==='papier'){sel=null;marque();PF.fiche.bas();dis(enligne()?'Composition enregistrée.':'Composition enregistrée. Les joueurs la verront quand les deux terrains seront complets.');return}
 const l=libres().length;
 if(l){dis(`Il reste ${joueurs(l)} non affecté${l>1?'s':''}.`);return}if(S.E.some(q=>!q.L.length)){dis('Les deux équipes doivent contenir au moins un joueur.');return}
 const i=S.E.findIndex(q=>places(q)<Math.min(11,q.L.length));if(i>=0){if(i!==S.q)voir(i);dis('Place tous les titulaires sur le terrain.');return}
 const f=()=>{S.ligne=1;dis('Composition enregistrée.')};if(S.ligne)f();else question('Mettre les compositions en ligne ?','Enregistrer les deux terrains enverra « Les compositions sont en ligne » aux joueurs convoqués.','Mettre en ligne',f)}
const enligne=()=>S.ligne&&!libres().length&&S.E.every(q=>q.L.length&&places(q)>=Math.min(11,q.L.length));
const zero=()=>question('Réinitialiser les compositions ?','Tous les joueurs des deux équipes seront remis dans « Non affectés ». Les noms d’équipe et les maillots seront conservés.','Réinitialiser',()=>{bouge(()=>{sel=null;S.ligne=0;S.mode='papier';S.E.forEach(q=>{q.L=[];q.T={};reste(q)})},620);dis('Compositions remises à zéro.')});
function maillot(i){
 const a=S.E[i],b=S.E[1-i];feuille('Choisir le maillot',`<div class="kits">${PF.maillots().map((m,k)=>`<button class="noir" data-l="kit" data-i="${i}" data-k="${k}" aria-pressed="${k===a.kit}" type="button"><i>${PF.maillot(m)}</i><span>${m.nom}${k===b.kit?`<small>Porté par ${b.nom} · échanger</small>`:''}</span></button>`).join('')}</div>`)}
function kit(i,k){ferme();const a=S.E[i],b=S.E[1-i];if(a.kit===k)return;if(b.kit===k)b.kit=a.kit;a.kit=k;nomme(a);nomme(b);dessine();$$('.eqp .cm2 i',P).forEach(n=>anime(n,[{transform:'scale(.6)'},{transform:'none'}],{duration:600}))}
/* passer d'une équipe à l'autre, ou du papier au terrain : le bloc glisse du bon côté */
function glisse(change,s){sel=null;N={};change();dessine();if($('.jeu',P))range();for(const n of $$('.jeu,.pap,.lib',P))anime(n,[{opacity:0,transform:`translateX(${26*s}px)`},{opacity:1,transform:'none'}],{duration:380})}
const voir=i=>{if(i!==S.q)glisse(()=>S.q=i,i?1:-1)},mode=m=>{if(m!==S.mode)glisse(()=>S.mode=m,m==='terrain'?1:-1)};
/* la vidéo : les joueurs de la page, l'un après l'autre. À la fin, tout se pose exactement sur la page. Les tribunes prennent les couleurs du maillot choisi pour ce match : si l'équipe joue avec son deuxième maillot, le stade change avec elle */
function film(){
 const q=e(),t=P&&$('.ter',P);if(!t||S.nous||!places(q))return;sel=null;marque();panneau();lache();fige();
 PF.film.joue({K,sys:code(q),J,onze:plan(q).filter(d=>q.T[d.p]).map(d=>({id:q.T[d.p],p:d.p,x:d.x,y:d.y})),banc:q.B.slice(),coach:K.compo.coach,ter:t,pages:P,teint:n=>teint(n,q.kit),couleurs:[PF.maillots()[q.kit].j.m,PF.maillots()[q.kit].j.f],ecu:ecusson,cadre:()=>cadre(1),limite:()=>{const r=$('.rep',F),z=boite(stage());return(r.hidden?boite($('.fc',F)).bottom:boite(r).top)-z.top}})}
/* l'écusson du club en image : la grande toile du tifo en a besoin */
let ecusson=document.createElement('canvas');ecusson.width=400;ecusson.height=480;
{const i=new Image();i.onload=()=>ecusson.getContext('2d').drawImage(i,0,0,400,480);i.src='data:image/svg+xml;charset=utf-8,'+encodeURIComponent(PF.ecu().replace('<svg ','<svg xmlns="http://www.w3.org/2000/svg" width="400" height="480" '))}

const L={j:b=>papier()?choisit(b.dataset.j):touche({j:b.dataset.j}),p:b=>touche({p:b.dataset.p}),banc:()=>{if(agit()&&sel)touche({b:1})},prend:prend_,annule:()=>montre(null),systeme,sys(b){ferme();change(b.dataset.s)},simule,garde,film,zero,
 modifie:()=>bouge(()=>{S.vue='prepare';S.sale=0}),live:()=>PF.fiche.montre('live'),
 eq:b=>{if(sel&&sel.j)envoie(sel.j,+b.dataset.i)},libre:()=>{if(sel&&sel.j)envoie(sel.j,-1)},vers:b=>envoie(sel.j,+b.dataset.i),maillot:b=>maillot(+b.dataset.i),kit:b=>kit(+b.dataset.i,+b.dataset.k),voir:b=>voir(+b.dataset.i),mode:b=>mode(b.dataset.m)};
function clic(ev){const b=ev.target.closest('[data-l]');if(!b||!S||b.disabled||ev.target.closest('textarea,label.ne'))return false;if(gliss.fin&&performance.now()-gliss.fin<350)return true;L[b.dataset.l](b);return true}
/* le nom d'une équipe : ce que le coach écrit reste, un nom effacé redevient la couleur du maillot */
addEventListener('input',ev=>{if(ev.target.matches&&ev.target.matches('.ne textarea')){ev.target.value=ev.target.value.replace(/[\n<>]/g,'');ajuste(ev.target)}});
addEventListener('change',ev=>{if(!P||!S||!ev.target.matches||!ev.target.matches('.ne textarea'))return;const q=S.E[+ev.target.dataset.i],v=ev.target.value.trim();q.auto=!v;q.nom=v;nomme(q);ev.target.value=q.nom;ajuste(ev.target)});
addEventListener('keydown',ev=>{if(ev.key==='Enter'&&ev.target.matches&&ev.target.matches('.ne textarea')){ev.preventDefault();ev.target.blur()}});

/* ---------- glisser un joueur : appui long, comme dans l'appli --------------------------------------------------- */
const gliss={};
function lache(){clearTimeout(gliss.t);if(gliss.v){gliss.v.remove();gliss.v=null;$$('.jt',P||F||stage()).forEach(n=>n.style.opacity='')}gliss.n=null}
function prend(ev){
 lache();if(!P||!S||!agit()||ev.button)return;const n=ev.target.closest('.jt');if(!n||!P.contains(n))return;Object.assign(gliss,{n,x:ev.clientX,y:ev.clientY,souris:ev.pointerType==='mouse'});if(!gliss.souris)gliss.t=setTimeout(()=>leve(),280)}
function leve(){
 const n=gliss.n,id=n&&n.dataset.j;if(!n||gliss.v){gliss.n=null;return}sel={j:id};marque();
 const v=gliss.v=document.createElement('div'),s=getComputedStyle(n);v.className='volj pris'+(J[id].g?' gb':'')+(n.classList.contains('rang')?' rang':'');v.innerHTML=$('.pion',n).outerHTML+`<span class="et">${id}</span>`;for(const w of['--c1','--c2','--g1','--g2','--p'])v.style.setProperty(w,s.getPropertyValue(w));F.append(v);n.style.opacity='.25';suitDoigt(gliss.x,gliss.y);if(!papier()){panneau();cadre()}}
function suitDoigt(x,y){const f=boite(F);gliss.v.style.left=x-f.left+'px';gliss.v.style.top=y-f.top-(gliss.souris?0:34)+'px'}
function traine(ev){
 if(!gliss.n)return;const d=Math.hypot(ev.clientX-gliss.x,ev.clientY-gliss.y);if(!gliss.v){if(gliss.souris&&d>6)leve();else if(!gliss.souris&&d>9)lache();if(!gliss.v)return}suitDoigt(ev.clientX,ev.clientY);
 /* les équipes, ou le banc, sont parfois plus bas : la page défile quand le doigt approche du bord */
 {const c=$('.fc',F),r=boite(c),y=ev.clientY,pres=papier()?110:46;gliss.pas=y>r.bottom-pres?7:y<r.top+50?-7:0;if(gliss.pas&&!gliss.def){const f=()=>{if(!gliss.v||!gliss.pas){gliss.def=0;return}c.scrollTop+=gliss.pas;gliss.def=requestAnimationFrame(f)};gliss.def=requestAnimationFrame(f)}}}
function depose(ev){
 if(!gliss.v){lache();return}const y=ev.clientY-(gliss.souris?0:34),b=document.elementFromPoint(ev.clientX,y),z=b&&b.closest(papier()?'.eqp,.lib':'.jt,.po,.banc');gliss.pas=0;lache();gliss.fin=performance.now();
 if(!z||!P.contains(z)||z.dataset.j&&sel&&z.dataset.j===sel.j){montre(null);return}
 if(papier()){envoie(sel.j,z.classList.contains('eqp')?+z.dataset.i:-1);return}
 const av=sel;touche(z.classList.contains('jt')?{j:z.dataset.j}:z.classList.contains('po')?{p:z.dataset.p}:{b:1});if(sel&&(sel!==av||z.classList.contains('banc')))montre(null)}
addEventListener('pointerdown',prend);addEventListener('pointermove',traine);addEventListener('pointerup',depose);addEventListener('pointercancel',lache);
document.addEventListener('touchmove',ev=>{if(gliss.v&&ev.cancelable)ev.preventDefault()},{passive:false});
document.addEventListener('contextmenu',ev=>{if(ev.target.closest&&ev.target.closest('.jeu,.pap,.lib'))ev.preventDefault()});
addEventListener('resize',()=>{if(P&&S&&$('.jeu',P))range()});

/* ---------- essayer, depuis la page ---------------------------------------------------------------------------------- */
const GESTES={film,
 /* l'admin choisit un autre maillot pour ce match : les joueurs, le banc et le stade changent avec lui */
 tenue(){const q=e();if(S.nous)return;if(PF.film.la)PF.film.passe();q.kit=(q.kit+1)%PF.maillots().length;K.fi.maillot=q.kit;dessine();film()},
 /* tout le monde trouve son équipe, l'un après l'autre */
 repartit(){const m=liste(K.compo.partage),l=libres();if(!l.length||!papier())return;bouge(()=>{sel=null;m.forEach(x=>{const[n,i]=x.split(':');if(l.includes(n))S.E[+i].L.push(n)});S.E.forEach(reste)},560,45)},
 place(){const q=e(),D=plan(q),m=couples((K.compo.placement||[])[S.q]);if(papier()||!q.B.length)return;bouge(()=>{sel=null;D.forEach(d=>{const n=m[d.p];if(!q.T[d.p]){const x=n&&q.B.includes(n)?n:q.B[0];if(x){q.T[d.p]=x;q.B.splice(q.B.indexOf(x),1)}}})},520,90)}};
PF.compo={/* revoir la première visite : la vidéo repart toute seule */neuf(){if(S&&K.compo.film)S.film=1},prepare,monte,quitte,bas,basMaj,clic,get etat(){return S},get actif(){return!!S},geste(g){if(!S||!P||!GESTES[g])return;GESTES[g]();return true}};
})();
