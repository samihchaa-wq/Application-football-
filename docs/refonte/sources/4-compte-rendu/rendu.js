/* rendu.js : le compte rendu d'un match, en deux temps.
   La saisie : le coach la trouve juste après le Live, dans le même onglet, ou plus tard avec « Modifier les statistiques ».
   La page du match terminé : celle que toute l'équipe lit une fois le compte rendu validé.
   Les blocs, leur ordre, les mots et les règles sont ceux de l'appli d'aujourd'hui. Le banc, le terrain et les mouvements viennent du Live (live.js). */
(function(){
const {$,$$,ico,anime}=PF,A=PF.live.atelier,{fait,rond,avis,bouge,dis,alpha,feuille,ANNULE,BALLE,CRAMPON}=A;
const stage=()=>$('#stage');

/* ---------- ce que le compte rendu ajoute au match --------------------------------------------------- */
/* page : la page seule, sans la fenêtre ni les onglets ; corr : déjà validé une fois ; ferme : trop tard pour corriger ; avant : pas encore joué */
const etat=l=>({volet:l.volet||'effectif',page:!!l.page,corr:!!l.corr,ferme:!!l.ferme,avant:!!l.pasjoue,sale:0,garde:'',retires:[],ouvert:{},
 vote:l.vote||'',hdm:l.hdm||'',voix:l.voix||[],pronos:l.pronos||[],admin:!!l.admin,moi:l.moi||''});
const libre=()=>!!A.S&&A.S.vue==='saisie'&&!A.S.r.ferme;
const page=()=>!!A.S&&A.S.vue==='saisie'&&A.S.r.page;
/* le match du compte rendu (« joue » quand on le corrige plus tard, l'accueil montrant déjà le suivant) ; 0 : ton équipe, 1 : l'adversaire */
const M=()=>A.K.fi.m||A.K.joue||A.K,equipe=i=>{const m=M();return m.eq[m.dehors?1-i:i]};
const goals=()=>A.S.ev.filter(e=>e.k!=='change'),de=id=>A.S.ev.find(e=>e.id===+id);
/* le buteur : e.de. Le passeur : un prénom ; vide, il n'y a pas eu de passe ; null, on ne sait pas. La minute : null, on ne sait pas */
const orphelin=e=>e.k==='but'&&!e.csc&&!e.de;
const score=()=>{const a=A.buts(0),b=A.buts(1);return M().dehors?[b,a]:[a,b]},ecrit=([a,b])=>`${a}\u00a0–\u00a0${b}`;
const issue=()=>{const a=A.buts(0),b=A.buts(1);return{s:score(),r:a>b?'gagne':a<b?'perdu':'nul'}},resultat=()=>A.S&&A.S.vue==='finie'?issue():null;
/* « Dernier match », sur l'accueil, suit le compte rendu */
const accueil=(k,plus)=>{const q=issue();k.der=Object.assign({},k.der,{s:ecrit(q.s),r:q.r},plus);k.fi.neuf=1};
/* l'ordre du match : les minutes connues montent, un but sans minute garde sa place, comme dans l'appli */
const trie=()=>{const L=A.S.ev.map((e,i)=>({e,i}));L.sort((a,b)=>a.e.min!==null&&b.e.min!==null&&a.e.min!==b.e.min?a.e.min-b.e.min:a.i-b.i);A.S.ev=L.map(x=>x.e);A.suivi()};
/* quitter sans valider remet le match comme il était */
const photo=()=>JSON.stringify({T:A.S.T,B:A.S.B,ev:A.S.ev,sys:A.S.sys,J:A.J,retires:A.S.r.retires});
const garde=()=>{A.S.r.garde=photo();A.S.r.sale=0};
const remets=()=>{const s=A.S,o=JSON.parse(s.r.garde),J=A.J;Object.assign(s,{T:o.T,B:o.B,ev:o.ev,sys:o.sys});s.r.retires=o.retires;for(const n in J)delete J[n];Object.assign(J,o.J);s.r.sale=0;A.lache()};

/* ---------- la saisie --------------------------------------------------------------------------------- */
const BULLE=()=>{const q=M().dehors?[1,0]:[0,1],s=page(),pm=(l,i,t,x)=>`<button class="pm" data-l="${l}" data-i="${x}" type="button" aria-label="${t} ${equipe(x)}">${ico(i)}</button>`;
 return`<section class="bloc bu sco cr" aria-label="Compte rendu du match">${s?'':`<div class="tete"><h3>Compte rendu du match</h3></div><p class="cst">Vérifie le score, l’effectif et les buteurs, puis touche «\u00a0Valider le compte rendu\u00a0» en bas de page.</p>`}
<div class="eq2">${q.map(i=>`<p>${equipe(i)}</p>`).join('')}${q.map(i=>`<div class="lg">${pm('cmoins','moins','Retirer un but à',i)}<b class="n" data-i="${i}"></b>${pm('cplus','plus','Ajouter un but à',i)}</div>`).join('')}<span class="tr" aria-hidden="true">–</span></div>
<div class="seg volets" role="tablist" aria-label="Compte rendu"><i class="pil"></i>${[['effectif','Effectif'],['faits','Faits du match']].map(([v,t])=>`<button data-l="volet" data-v="${v}" role="tab" type="button">${t}${v==='faits'?'<i class="reste" hidden></i>':''}</button>`).join('')}</div></section>`};
function majBulle(n){
 $$('.n',n).forEach(b=>{const v=String(A.buts(+b.dataset.i)),av=+b.dataset.v;PF.mot(b,v,+v<av?-3:3)});
 $$('.pm',n).forEach(b=>{const v=A.buts(+b.dataset.i);b.disabled=!libre()||(b.dataset.l==='cmoins'?!v:v>=30)});
 $('.volets',n).dataset.v=A.S.r.volet;$$('.volets button',n).forEach(b=>b.setAttribute('aria-selected',b.dataset.v===A.S.r.volet));
 /* les buts qui attendent leur buteur : leur nombre, à l'or, sur « Faits du match » */
 const x=$('.reste',n),q=libre()?goals().filter(orphelin).length:0,av=+x.textContent||0;x.hidden=!q;x.textContent=q||'';x.parentNode.setAttribute('aria-label','Faits du match'+(q?`, ${q} but${q>1?'s':''} sans buteur`:''));
 if(q>av)anime(x,[{transform:'scale(.4)'},{offset:.55,transform:'scale(1.22)'},{transform:'none'}],{duration:420})}
/* comme avant le coup d'envoi : le dispositif, puis « Ajouter » et « Retirer » */
const REGLE=()=>`<section class="bloc reg cr" aria-label="Effectif du match"><button class="cs" data-l="systeme" type="button"${libre()?'':' disabled'}><span>Dispositif</span><b></b>${ico('bas')}</button>${libre()?rond('cajoute','ajoute','Ajouter')+rond('cretire','retire','Retirer'):''}</section>`;
function haut(){
 const L=[],r=A.S.r;
 if(!r.garde)garde();
 if(r.ferme)L.push(['fer',avis('cadenas','Trop tard pour corriger\u00a0: ce compte rendu ne peut plus être modifié.','','gr')]);
 L.push(['cr',BULLE(),majBulle]);
 if(r.volet==='effectif')L.push(['reg',REGLE(),n=>PF.mot($('.cs b',n),A.S.sys)]);
 return L}

/* un but : sa minute, son équipe, son buteur et son passeur */
const CASE=(l,e,i,t)=>`<button class="cs" data-l="${l}" data-e="${e.id}" type="button"><span>${i}${t}</span><b></b>${ico('suiv')}</button>`;
const BUT=e=>{const eux=e.k==='contre';
 return`<section class="bloc but${eux?' eux':''}" data-e="${e.id}"><div class="tete"><h3>${equipe(eux?1:0)}</h3><button class="poi" type="button" aria-label="Déplacer ce but" title="Déplacer ce but">${ico('poignee')}</button><i class="poi">${BALLE}</i></div>
<div class="bg"><label class="cs mn"><span>Min</span><input inputmode="numeric" maxlength="3" autocomplete="off" placeholder="–" data-e="${e.id}"></label>${eux?CASE('origine',e,ico('drapeau'),'Origine du but'):CASE('buteur',e,BALLE,'Buteur')+CASE('passeur2',e,CRAMPON,'Passe décisive')}</div></section>`};
function majBut(n,e){
 const ok=libre(),seul=goals().length<2,i=$('input',n),dit=(l,t,flou)=>{const b=$(`[data-l=${l}]`,n),v=$('b',b);PF.mot(v,t);v.classList.toggle('flou',!!flou);return b};
 n.classList.toggle('ma',orphelin(e));n.classList.toggle('fige',!ok);$('button.poi',n).hidden=!ok||seul;$('i.poi',n).hidden=ok&&!seul;
 if(document.activeElement!==i)i.value=e.min===null?'':e.min;i.disabled=!ok;
 if(e.k==='contre'){dit('origine',e.csc?'CSC '+equipe(0):'But de '+equipe(1)).disabled=!ok;return}
 dit('buteur',e.csc?'CSC adverse':e.de||'Non attribué',orphelin(e)).disabled=!ok;
 const p=dit('passeur2',e.passe||(e.passe===null?'Non attribuée':'Aucune passe décisive'),e.passe===null);p.disabled=!ok||!e.de;p.hidden=!!e.csc}
const VIDE=()=>`<section class="bloc seule">${BALLE}<p>Aucun but sur ce match.</p><p>Touche + en haut pour en ajouter un.</p></section>`;

/* le bas de l'écran : le bouton reste sous le pouce, où que tu sois dans la page */
const bas=()=>{const r=A.S.r;return`<div class="val2">${r.avant?`<p class="averti gr">${ico('hourglass')}<span>Le match n’a pas encore eu lieu\u00a0: démarre-le puis termine-le dans le Live pour valider le compte rendu.</span></p>`:''}<button class="rouge" data-l="valider" type="button"${r.avant||r.ferme?' disabled':''}>${ico('valide')}${r.corr?'Corriger':'Valider'} le compte rendu</button></div>`};

/* la page glisse jusqu'à une hauteur ; un doigt posé sur l'écran l'arrête */
let glisse=0;const arrete=()=>cancelAnimationFrame(glisse),ici=n=>{const c=$('.fc',A.F);return n.getBoundingClientRect().top-c.getBoundingClientRect().top+c.scrollTop};
function descend(va,monte){
 const c=$('.fc',A.F),y0=c.scrollTop;arrete();if(monte?va===y0:va<=y0)return;if(PF.still){c.scrollTop=va;return}
 const t0=performance.now(),f=t=>{const p=PF.clamp((t-t0)/420);c.scrollTop=y0+(va-y0)*(1-(1-p)**3);if(p<1)glisse=requestAnimationFrame(f)};glisse=requestAnimationFrame(f)}
addEventListener('pointerdown',arrete);addEventListener('wheel',arrete,{passive:true});

/* ---------- la page du match terminé ------------------------------------------------------------------- */
/* dans la fenêtre du haut : le vote, puis « Vote enregistré ». Une fois le vote fermé, il n'y a plus rien */
const vote=()=>{const v=resultat()&&A.S.r.vote;return v==='ouvert'?'<div class="vo"><button class="rouge" data-l="vote" type="button">Voter pour l’Homme du match</button></div>':v==='fait'?`<div class="vo"><button class="vf" data-l="vote" type="button">${ico('check')}<span>Vote enregistré</span>${ico('suiv')}</button></div>`:''};
/* un bloc qui se déplie. Fermé à l'ouverture, comme aujourd'hui */
const PLI=(z,t,c,h)=>[z,`<section class="bloc bu fa ${c}" aria-label="${t}"><button class="tete" data-l="deplie" data-z="${z}" type="button"><h3>${t}</h3>${ico('bas')}</button><div class="pli"><div><ul class="${z}">${h}</ul></div></div></section>`,n=>$('.tete',n).setAttribute('aria-expanded',!!A.S.r.ouvert[z])];
/* un but, comme aujourd'hui : la minute au bord, le score juste à côté, puis le buteur et son passeur.
   Les buts de l'équipe qui reçoit partent de la gauche, ceux de l'équipe qui se déplace de la droite, sous leur nom dans la fenêtre */
const LIGNE=e=>{const eux=e.k==='contre',d=eux!==!!M().dehors,q=eux?e.csc?'CSC '+equipe(0):'But adverse':e.csc?'CSC adverse':e.de||'But '+equipe(0),p=e.passe?`<em>${CRAMPON}${e.passe}</em>`:'',s=e.sc.split(' – ');
 return`<li${d?' class="vis"':''}><span class="mi">${e.min===null?'—':e.min+'’'}</span><span class="sb">${ico('ballon')}<b>${ecrit(M().dehors?s.reverse():s)}</b></span><p>${d?`${p} ${q}`:`${q} ${p}`}</p></li>`};
const classement=()=>{let rang=0,av=null;return A.S.r.voix.map(([n,v],i)=>{if(v!==av)rang=i+1;av=v;return[rang,n,v]})};
/* un pronostic : sa couleur est celle d'aujourd'hui (violet, or, vert, puis rien). Ce qu'elle veut dire est écrit au-dessus, avec les mots du barème */
const cadre=([,a,b])=>{const x=A.buts(0),y=A.buts(1),s=Math.sign;return a===x&&b===y?'ex':s(a-b)!==s(x-y)?'':a-b===x-y||a===x||b===y?'pr':'bo'};
const BAREME=[['ex','Score exact',180],['pr','Bon écart de buts, ou un des deux scores',135],['bo','Bon vainqueur',90],['','Aucun point',0]];
const PRONOS=L=>BAREME.map(([c,t,n])=>{const G=L.filter(p=>cadre(p)===c);return G.length?`<li class="cat">${t}</li>`+G.map(p=>`<li class="${c}"><p>${p[0]}</p><b>${ecrit(M().dehors?[p[2],p[1]]:[p[1],p[2]])}</b><span>${n} point${n>1?'s':''}</span></li>`).join(''):''}).join('');
/* ce que veulent dire les petits dessins posés à côté des joueurs : une ligne, sous le terrain */
const LEGENDE=()=>{const s=A.S,G=goals(),l=[G.some(e=>e.de)&&BALLE+'But',G.some(e=>e.passe)&&CRAMPON+'Passe décisive',s.r.vote==='clos'&&s.r.hdm&&COURONNE+'Homme du match'].filter(Boolean);return l.length?`<p class="leg">${l.map(x=>`<span>${x}</span>`).join('')}</p>`:''};
function suite(){
 const s=A.S,r=s.r,L=[];
 if(s.vue==='saisie'){if(r.volet!=='faits')return L;const G=goals();return G.length?G.map(e=>['g'+e.id,BUT(e),n=>majBut(n,e)]):[['vide',VIDE()]]}
 const g=LEGENDE();if(g)L.push(['leg',g]);
 if(s.inconnus.length)L.push(['inc','<p class="pil2">Les emplacements grisés sont des postes dont la feuille de match n’a pas gardé le nom du joueur.</p>']);
 if(goals().length)L.push(PLI('faits','Faits du match','',goals().map(LIGNE).join('')));
 if(r.vote==='clos'&&r.voix.length)L.push(PLI('voix','Votes de l’Homme du match','or',classement().map(([g,n,v])=>`<li><span class="rg">${g}</span><i class="pion${A.J[n]&&A.J[n].g?' g':''}" aria-hidden="true">${A.J[n]?A.J[n].i:''}</i><p>${n}</p><span>${v}\u00a0voix</span></li>`).join('')));
 if(r.pronos.length)L.push(PLI('pronos','Prono','gr',PRONOS(r.pronos)));
 if(r.admin)L.push(['adm',`<button class="voir" data-l="modifier" type="button"><span>Modifier les statistiques</span>${ico('suiv')}</button>`]);
 return L}
/* un bloc s'ouvre : ses lignes arrivent l'une après l'autre, et la page glisse juste assez pour le montrer */
function deplie(b){
 const r=A.S.r,z=b.dataset.z,on=!r.ouvert[z],n=b.closest('.bloc'),c=$('.fc',A.F);r.ouvert[z]=on;b.setAttribute('aria-expanded',on);arrete();if(!on)return;
 const u=$('.pli ul',n),L=[...u.children];L.forEach((l,i)=>anime(l,[{opacity:0,transform:'translateY(10px)'},{opacity:1,transform:'none'}],{duration:380,delay:90+Math.min(i,8)*45,fill:'backwards'}));
 const h=ici(n);descend(Math.min(h-8,h+b.offsetHeight+u.scrollHeight+12-c.clientHeight))}
/* la couronne de l'Homme du match, sur son rond */
const COURONNE='<svg viewBox="0 0 30 24" aria-hidden="true"><path d="M4.500 21.500h21l2.600-13.200-6.700 4.300L15 2.500l-6.400 10.100-6.700-4.300z" fill="#ffc21f" stroke="#0b1210" stroke-width="1.800" stroke-linejoin="round"/><path d="M5.300 18.200h19.400" stroke="#0b1210" stroke-width="1.300"/><circle cx="15" cy="13.600" r="1.900" fill="#d71932"/></svg>';
function couronne(n,id,p){
 const s=A.S,r=s.r,on=s.vue==='finie'&&r.vote==='clos'&&r.hdm===id,c=$('.cou',n);if(on&&!c)n.append(fait(`<span class="cou">${COURONNE}</span>`));else if(!on&&c)c.remove();
 if(s.vue!=='finie')return;const g=goals(),b=g.filter(e=>e.de===id).length,q=g.filter(e=>e.passe===id).length;
 n.setAttribute('aria-label',[id,p||'banc',b&&`${b} but${b>1?'s':''}`,q&&`${q} passe${q>1?'s':''} décisive${q>1?'s':''}`,on&&'Homme du match'].filter(Boolean).join(', '))}
/* la page vient de s'ouvrir depuis l'accueil : la couronne se pose en dernier */
const arrive=()=>{const c=A.P&&$('.cou',A.P);if(c)anime(c,[{transform:'translate(-50%,-40px) rotate(-14deg)',opacity:0},{offset:.35,transform:'translate(-50%,0) rotate(5deg)',opacity:1},{offset:.55,transform:'translate(-50%,-9px) rotate(-3deg)'},{offset:.78,transform:'translate(-50%,0) rotate(1deg)'},{transform:'translate(-50%,0)'}],{duration:820,easing:'ease-in-out'})};
const joueur=id=>PF.toast(`Ouvre la fiche de ${id.trim()}, comme aujourd’hui`);
function aVote(){const r=A.S&&A.S.r;if(!r||r.vote!=='ouvert')return;r.vote='fait';if(A.K.der)A.K.der=Object.assign({},A.K.der,{vote:0});const v=A.F&&$('.vo',A.F);if(!v||!A.P)return;bouge(()=>{const n=fait(vote());v.replaceWith(n);anime(n,[{opacity:0},{opacity:1}],{duration:320})})}

/* ---------- toucher le score --------------------------------------------------------------------------- */
/* le petit message, avec un bouton pour revenir en arrière pendant cinq secondes */
function annulable(t,f){
 $$('.revient',stage()).forEach(n=>n.remove());const n=fait(`<div class="revient" role="status"><span>${t}</span><button type="button">Annuler</button></div>`),r=$('.rep',A.F);n.style.bottom=(r&&!r.hidden?r.offsetHeight+20:12)+'px';A.F.append(n);
 anime(n,[{opacity:0,transform:'translate(-50%,24px)'},{opacity:1,transform:'translate(-50%,0)'}],{duration:420});
 const ote=()=>{if(!n.isConnected)return;const a=anime(n,[{opacity:1},{opacity:0}],{duration:180,fill:'forwards'});if(a)a.onfinish=()=>n.remove();else n.remove()},m=setTimeout(ote,5000);
 $('button',n).addEventListener('click',e=>{e.stopPropagation();clearTimeout(m);ote();f()})}
/* le score baisse : on choisit quel but part, jamais au hasard */
function lequel(i){
 const G=goals().filter(e=>e.k===(i?'contre':'but'));
 PF.fiche.ouvre(`<h2>Quel but veux-tu supprimer\u00a0?</h2><div class="quel" role="radiogroup">${G.map(e=>`<button class="coche" data-l="celui" data-e="${e.id}" role="radio" aria-checked="false" type="button"><span>${e.min===null?'Minute inconnue':e.min+'’'} · ${e.k==='contre'?e.csc?'CSC '+equipe(0):equipe(1):e.csc?'CSC adverse':e.de||'Buteur non attribué'}</span><i>${ico('check')}</i></button>`).join('')}</div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-l="supprime" type="button" disabled>Supprimer</button></div>`)}

/* ---------- les feuilles ------------------------------------------------------------------------------- */
const tous=()=>alpha([...Object.values(A.S.T),...A.S.B]);
const large=(l,e,i,t,on)=>`<button class="noir tout" data-l="${l}" data-e="${e.id}" aria-pressed="${!!on}" type="button">${ico(i)}${t}</button>`,noms=(L,l,e,on)=>L.map(n=>`<button class="noir" data-l="${l}" data-e="${e.id}" data-n="${n}" aria-pressed="${n===on}" type="button">${n}</button>`).join('');
const quiMarque=e=>feuille('Qui a marqué\u00a0?',`<div class="gr3"><button class="noir tout deux2" data-l="bcsc" data-e="${e.id}" aria-pressed="${!!e.csc}" type="button">${ico('bouclier')}<span>CSC adverse<small>Un adversaire a marqué contre son camp.</small></span></button>${large('binc',e,'aide','Buteur inconnu',orphelin(e))}${noms(tous(),'bqui',e,e.de)}</div>`,ANNULE);
const quiPasse=e=>feuille('Qui a fait la passe\u00a0?',`<div class="gr3">${large('paucune',e,'interdit','Aucune passe décisive',e.passe==='')}${large('pinc',e,'aide','Passeur inconnu',e.passe===null)}${noms(tous().filter(n=>n!==e.de),'pqui',e,e.passe)}</div>`,ANNULE);
const origine=e=>feuille('Origine du but',`<div class="gr2 un">${large('onorm',e,'drapeau','But de '+equipe(1),!e.csc)}<button class="noir tout deux2" data-l="ocsc" data-e="${e.id}" aria-pressed="${!!e.csc}" type="button">${ico('bouclier')}<span>CSC ${equipe(0)}<small>Un de nos joueurs a marqué contre son camp.</small></span></button></div>`,ANNULE);
/* tous ceux qu'on peut encore ajouter, dans l'ordre d'aujourd'hui */
const SAISON=[['Abdoulaye','AB'],['Moussa','MO'],['Sofiane','SO']],INVITES=[['Bastien','BA']];
function ajoute(){
 const r=A.S.r,J=A.J,bloc=(t,L)=>L.length?`<p class="st">${t}</p><div class="gr2">${L.map(n=>`<button class="noir" data-l="cplace" data-n="${n}" type="button">${n}</button>`).join('')}</div>`:'',nv=L=>L.map(x=>x[0]).filter(n=>!J[n]&&!r.retires.some(x=>x.n===n));
 feuille('Ajouter un joueur',bloc('Retirés du compte rendu',r.retires.map(x=>x.n))+bloc('Effectif de la saison',nv(SAISON))+bloc('Invités',nv(INVITES))||'<p>Tout le monde fait déjà partie du compte rendu.</p>')}
const retireQui=n=>PF.fiche.question(`Retirer ${n.trim()}\u00a0?`,'Ce joueur ne fera plus partie du compte rendu. Un but ou une passe qui lui était attribué redevient «\u00a0non attribué\u00a0»\u00a0: le but reste compté au score.','Retirer',()=>{const s=A.S,J=A.J;A.lache();
 puis(()=>bouge(()=>{const p=A.poste(n);if(p)delete s.T[p];s.B=s.B.filter(x=>x!==n);s.ev.forEach(e=>{if(e.de===n){e.de='';e.passe=null}else if(e.passe===n)e.passe=null});s.r.retires.push(J[n]);delete J[n];delete A.N[n]}))});
/* un joueur déjà touché : la question arrive tout de suite. Sinon, on choisit dans la liste */
function retire(){
 const s=A.S,j=A.sel&&A.sel.j;if(j){retireQui(j);return}const g=(t,L)=>L.length?`<p class="st">${t}</p><div class="gr2">${alpha(L).map(n=>`<button class="noir" data-l="csort" data-n="${n}" type="button">${n}</button>`).join('')}</div>`:'';
 feuille('Retirer un joueur',g('Terrain',Object.values(s.T))+g('Banc',s.B)||'<p>Aucun joueur à retirer.</p>')}

/* ---------- valider, corriger --------------------------------------------------------------------------- */
const PLURIEL=(n,m)=>`${n}\u00a0${m}${n>1?'s':''}`;
function valider(){
 const s=A.S,m=M(),t=Object.keys(s.T).length,b=s.B.length,w=goals().filter(orphelin).length,c=s.r.corr;
 if(!t){dis(b?'Place au moins un titulaire sur le terrain avant de valider.':'Place au moins un joueur sur le terrain ou le banc.');return}
 PF.fiche.ouvre(`<h2>${c?'Corriger':'Valider'} le compte rendu\u00a0?</h2><p class="rs"><span>${m.eq[0]}</span> <b class="vsc"><i>${score()[0]}</i><i>–</i><i>${score()[1]}</i></b> <span>${m.eq[1]}</span></p><p>${PLURIEL(t,'titulaire')} · ${PLURIEL(b,'remplaçant')}.</p>${w?`<p class="averti">${ico('alerte')}<span>${w>1?`${w} buts restent`:'Un but reste'} sans buteur attribué.</span></p>`:''}<p>Les buts, passes décisives, présences et clean sheets sont recalculés à partir de ce compte rendu.</p><div class="choix"><button class="noir" ${w?'data-l="complete"':'data-f="non"'} type="button">${w?'Compléter':'Annuler'}</button><button class="rouge" data-l="publie" type="button">${w?'Valider quand même':c?'Corriger':'Valider'}</button></div>`)}
/* la première validation : la saisie devient, sur place, la page que tout le monde lit.
   Le score qu'on vient d'accepter quitte la question et prend la place de « VS », le terrain remonte dessous,
   le vote s'ouvre, puis les ballons tombent sur les buteurs */
/* « Compléter » : la question s'efface, et la page va toute seule au but qui attend son buteur */
function complete(){
 const e=goals().find(orphelin);PF.fiche.ferme();if(e)puis(()=>{const v=$('.volets [data-v=faits]',A.P);volet(v);const n=$(`.but[data-e="${e.id}"]`,A.P),c=$('.fc',A.F);if(!n)return;
  descend(PF.clamp(ici(n)-(c.clientHeight-($('.rep',A.F).offsetHeight||0)-n.offsetHeight)/2,0,c.scrollHeight-c.clientHeight),1);
  anime(n,[{transform:'none'},{offset:.4,transform:'scale(1.03)'},{transform:'none'}],{duration:520,delay:380});const q=$('[data-l=buteur]',n);q.classList.add('vise');q.focus({preventScroll:true})})}
function publie(){
 const s=A.S,k=A.K,r=s.r,part=r.corr||r.page?0:PF.fiche.decolle();PF.fiche.ferme();
 if(r.corr){bouge(trie);garde();accueil(k);dis('Correction enregistrée. Les statistiques sont à jour.');return}
 const finit=()=>{s.vue='finie';trie();r.sale=0;r.corr=true;r.vote=r.vote||'ouvert';r.admin=true;A.lache();k.fi.m=k.fi.m||{comp:k.comp,eq:k.eq,adr:k.adr,dehors:k.dehors};k.fi.onglets=['live'];
  if(k.apres)Object.assign(k,k.apres);accueil(k,{vote:1})};
 if(r.page){finit();r.page=false;PF.fiche.tourne(-1)}else{/* la question a fini de s'effacer avant que la page ne change */
  const va=()=>{if(A.S!==s)return;s.vague=1;bouge(()=>{finit();PF.fiche.termine(part)},760);s.vague=0;garde()};if(PF.still)va();else setTimeout(va,120)}
 garde();dis('Compte rendu validé. Les statistiques sont à jour.')}
/* « Modifier les statistiques » ouvre la saisie ; la flèche ramène à la page du match */
function modifier(){const s=A.S;if(!s||s.vue!=='finie')return;s.vue='saisie';s.r.page=s.r.corr=true;s.r.volet='effectif';garde();PF.fiche.tourne(1)}
function quitte(f){
 const s=A.S,va=()=>{if(page()&&A.K.fi.m){s.vue='finie';s.r.page=false}f()};
 if(!libre()||!s.r.sale){va();return}
 PF.fiche.question('Quitter sans valider\u00a0?','Le compte rendu n’est pas encore validé\u00a0: ce que tu as saisi sera perdu.','Quitter',()=>{remets();va()},'Continuer la saisie')}

/* d'un volet à l'autre : le contenu glisse du côté où on va */
function volet(b){
 const s=A.S,v=b.dataset.v;if(s.r.volet===v)return;s.r.volet=v;A.lache();A.dessine();const x=v==='faits'?26:-26;
 $$(v==='faits'?'.lz>*':'.reg,.jeu',A.P).forEach((n,i)=>anime(n,[{opacity:0,transform:`translateX(${x}px)`},{opacity:1,transform:'none'}],{duration:380,delay:30*i,fill:'backwards'}));descend(ici($('.volets',A.P))-8)}

/* une question vient d'être acceptée : elle s'efface d'abord, la page bouge ensuite, et on voit ce qui change */
const puis=f=>{const s=A.S;if(PF.still)f();else setTimeout(()=>{if(A.S===s)f()},120)};
const change=(b,f)=>{const e=de(b.dataset.e);PF.fiche.ferme();bouge(()=>f(e,b.dataset.n))};
const L={
 volet,deplie,valider,complete,publie,modifier,cajoute:ajoute,cretire:retire,
 cplus(b){const k=+b.dataset.i?'contre':'but';bouge(()=>{A.S.ev.push({id:++A.S.n,k,min:null,mi:2,de:'',passe:null});A.suivi()})},
 cmoins:b=>lequel(+b.dataset.i),
 celui(b){$$('.quel .coche',stage()).forEach(x=>x.setAttribute('aria-checked',x===b));$('.boite .rouge',stage()).disabled=false},
 supprime(){const c=$('.quel [aria-checked=true]',stage()),s=A.S;if(!c)return;const av=s.ev,n=+c.dataset.e;PF.fiche.ferme();puis(()=>{bouge(()=>{s.ev=av.filter(e=>e.id!==n);A.suivi()});annulable('But supprimé.',()=>{if(A.S===s&&s.vue==='saisie')bouge(()=>{s.ev=av;A.suivi()})})})},
 buteur:b=>quiMarque(de(b.dataset.e)),passeur2:b=>quiPasse(de(b.dataset.e)),origine:b=>origine(de(b.dataset.e)),
 /* les règles de l'appli : sans buteur, la passe est inconnue ; contre son camp, il n'y en a pas ; personne ne se fait de passe à soi-même */
 bqui:b=>change(b,(e,n)=>{e.de=n;if(e.csc||e.passe===n)e.passe=null;e.csc=0}),bcsc:b=>change(b,e=>{e.csc=1;e.de='';e.passe=''}),binc:b=>change(b,e=>{e.csc=0;e.de='';e.passe=null}),
 pqui:b=>change(b,(e,n)=>{e.passe=n}),paucune:b=>change(b,e=>{e.passe=''}),pinc:b=>change(b,e=>{e.passe=null}),
 onorm:b=>change(b,e=>{e.csc=0}),ocsc:b=>change(b,e=>{e.csc=1}),
 cplace(b){const s=A.S,n=b.dataset.n,i=s.r.retires.findIndex(x=>x.n===n),j=i<0?null:s.r.retires.splice(i,1)[0];PF.fiche.ferme();bouge(()=>{A.J[n]=j||{n,i:[...SAISON,...INVITES].find(x=>x[0]===n)[1]};s.B.push(n);A.largeur()});A.cadre()},
 csort:b=>retireQui(b.dataset.n),
 vote(){PF.toast('Ouvre le vote, comme aujourd’hui');const s=A.S;if(s.r.vote==='ouvert')setTimeout(()=>{if(A.S===s&&s.r.vote==='ouvert'){aVote();dis('Vote enregistré.')}},1900)}};

/* ---------- déplacer un but ----------------------------------------------------------------------------
   Par sa poignée, ou en gardant le doigt appuyé sur sa bulle, comme aujourd'hui. Au clavier : les flèches haut et bas */
const d={};
const cartes=()=>A.P?$$('.but',A.P):[];
function lache(){clearTimeout(d.t);cancelAnimationFrame(d.r);const{n,L}=d;if(d.pris&&L){L.forEach(x=>{x.style.transform=x.style.transition='';x.classList.remove('pris')})}d.n=null;d.pris=false;return n}
function appuie(e){
 lache();if(!A.P||!libre()||e.button)return;const n=e.target.closest('.but');if(!n||!A.P.contains(n)||e.target.closest('input')||goals().length<2)return;
 Object.assign(d,{n,x:e.clientX,y:e.clientY,y1:undefined,id:e.pointerId});if(e.target.closest('.poi'))prend();else d.t=setTimeout(prend,420)}
function prend(){
 const c=$('.fc',A.F),L=cartes();if(!d.n||!L.includes(d.n))return;d.pris=true;d.L=L;d.i=d.va=L.indexOf(d.n);d.s0=c.scrollTop;d.h=d.n.offsetHeight+10;d.m=L.map(x=>{const r=x.getBoundingClientRect();return r.top+r.height/2});
 d.n.classList.add('pris');L.forEach(x=>{if(x!==d.n)x.style.transition='transform .26s cubic-bezier(.2,.9,.25,1)'});suit();defile()}
/* la bulle suit le doigt ; les autres s'écartent */
function suit(){
 const c=$('.fc',A.F),y=d.y1===undefined?0:d.y1-d.y+c.scrollTop-d.s0,m=d.m[d.i]+y;d.n.style.transform=`translateY(${y}px) scale(1.02)`;
 let v=d.i;while(v<d.L.length-1&&m>d.m[v+1]-10)v++;while(v>0&&m<d.m[v-1]+10)v--;d.va=v;
 d.L.forEach((x,i)=>{if(x!==d.n)x.style.transform=i>d.i&&i<=v?`translateY(${-d.h}px)`:i<d.i&&i>=v?`translateY(${d.h}px)`:''})}
/* près du bord, la page défile toute seule */
function defile(){
 if(!d.pris)return;const c=$('.fc',A.F),r=c.getBoundingClientRect(),y=d.y1===undefined?d.y:d.y1,v=y<r.top+56?y-r.top-56:y>r.bottom-56?y-r.bottom+56:0;
 if(v){const a=c.scrollTop;c.scrollTop+=PF.clamp(v*.16,-9,9);if(c.scrollTop!==a)suit()}d.r=requestAnimationFrame(defile)}
function bouge1(e){if(!d.n||e.pointerId!==d.id)return;if(!d.pris){if(Math.hypot(e.clientX-d.x,e.clientY-d.y)>9)lache();return}d.y1=e.clientY;suit()}
function pose(e){
 if(!d.n||e&&e.pointerId!==d.id)return;if(!d.pris){lache();return}const{i,va}=d;d.y1=undefined;fin=performance.now();
 /* chacun part d'où il est à l'écran, et se range */
 const range=()=>{lache();if(va!==i)deplace(i,va)};bouge(range,320);if(va===i)A.S.r.sale=A.S.r.garde!==photo()}
let fin=0;
const deplace=(i,va)=>{const s=A.S,[g]=s.ev.splice(i,1);s.ev.splice(va,0,g);A.suivi()};
addEventListener('pointerdown',appuie);addEventListener('pointermove',bouge1);addEventListener('pointerup',pose);addEventListener('pointercancel',()=>{if(d.pris)pose({pointerId:d.id});else lache()});
document.addEventListener('touchmove',e=>{if(d.pris&&e.cancelable)e.preventDefault()},{passive:false});
addEventListener('click',e=>{if(performance.now()-fin<350&&e.target.closest&&e.target.closest('.but')){e.stopPropagation();e.preventDefault()}},true);
addEventListener('keydown',e=>{const p=e.target.closest&&e.target.closest('button.poi');if(!p||!libre()||!['ArrowUp','ArrowDown'].includes(e.key))return;e.preventDefault();const L=cartes(),i=L.indexOf(p.closest('.but')),va=i+(e.key==='ArrowUp'?-1:1);if(va<0||va>=L.length)return;bouge(()=>deplace(i,va),320);p.focus({preventScroll:true})});

/* la minute : des chiffres seulement, 130 au plus. Un chiffre de trop est refusé ; vide, la minute est inconnue */
const estMin=t=>t&&t.closest&&t.closest('.mn input');
addEventListener('input',e=>{const i=estMin(e.target);if(!i)return;const n=de(i.dataset.e),v=i.value.replace(/\D/g,'');if(+v>130){i.value=n.min===null?'':n.min;return}i.value=v;n.min=v===''?null:+v;A.S.r.sale=1});
addEventListener('focusin',e=>{const i=estMin(e.target);if(i)i.select()});
addEventListener('keydown',e=>{if(e.key==='Enter'&&estMin(e.target))e.target.blur()});

/* l'accueil suit : une fois validé, le match descend dans « Dernier match » */
const rend=()=>{const k=A.K;if(!A.S)return;if(k.fi.neuf){k.fi.neuf=0;PF.etat(k.id)}else if(A.S.vue==='finie')PF.voir('.voter',!!(k.der&&k.der.vote))};
PF.rendu={etat,libre,page,resultat,vote,haut,bas,suite,couronne,arrive,joueur,aVote,modifier,quitte,rend,ecrit,L};
})();
