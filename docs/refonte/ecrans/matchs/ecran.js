/* Créer ou modifier un match, un événement ; ajouter un match passé, importer l'historique ; équipes adverses et stades. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage'),NB='&nbsp;';
let E={},attente=0,n0=0;
const s=(n,mot)=>`${n} ${mot}${n>1?'s':''}`;
const pour=t=>t.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
const tete=n=>PHOTO(n,n.slice(0,2).toUpperCase());
const patiente=(b,mot,puis)=>{b.disabled=true;b.innerHTML=`<i class="attend"></i>${mot}`;clearTimeout(attente);attente=setTimeout(puis,900)};
/* c'est gardé : on revient d'où l'on vient */
const fini=m=>{PF.toast(m);clearTimeout(attente);attente=setTimeout(()=>PF.toast('Revient en arrière, comme aujourd’hui.'),1300)};
const seule=(i,t,d,b='')=>`<section class="bloc seule" role="status">${i}<h2 class="mt-v">${t}</h2>${d?`<p>${d}</p>`:''}${b}</section>`;
const LONG='Olympique de Saint-Aubin-les-Tilleuls',NOUS='Étoile Sportive de Valbrume-Tilleuls',CHEZ='Stade des Tilleuls, 4 rue du Lavoir';
const EQ=()=>[{n:'AS Montcornu',st:'Stade de la Gare',a:'3 avenue des Platanes',lie:1},{n:'FC Pont-Merlan',st:'Stade du Moulin',a:'12 route du Moulin',lie:1},{n:LONG,st:'Stade municipal',a:'12 chemin des Peupliers',lie:1},{n:'Racing Corvenoire',st:'Stade Émile-Vasseur',a:'8 rue du Port',lie:1},{n:'US Brèvecombe',st:'',a:''}];
const ST=()=>[{n:'Stade des Tilleuls',a:'4 rue du Lavoir'},{n:'Stade annexe',a:'6 rue du Lavoir'},{n:'Gymnase du Parc',a:'2 allée du Parc'}];

/* ================= les dates et les heures. Aujourd'hui : 24 décembre 2026 ================= */
const AUJ='2026-12-24',MOIS=['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'],SEM=['dimanche','lundi','mardi','mercredi','jeudi','vendredi','samedi'];
const utc=d=>new Date(d+'T00:00:00Z'),isoD=x=>x.toISOString().slice(0,10),plus=(d,n)=>{const x=utc(d);x.setUTCDate(x.getUTCDate()+n);return isoD(x)};
const jour=(d,sem)=>{const x=utc(d),j=x.getUTCDate(),a=x.getUTCFullYear();return`${sem?SEM[x.getUTCDay()]+' ':''}${j===1?'1er':j}${NB}${MOIS[x.getUTCMonth()]}${a===2026||a===2027&&d<'2027-08'?'':NB+a}`};
const maj=t=>t[0].toUpperCase()+t.slice(1);
const heure=m=>`${String(Math.floor(m/60)).padStart(2,'0')}h${String(m%60).padStart(2,'0')}`;
const boite=()=>$('.voile:not([data-fin]) .boite',stage());
const jours=()=>{const [a,m]=E.mois.split('-').map(Number),n=new Date(Date.UTC(a,m,0)).getUTCDate(),vide=(new Date(Date.UTC(a,m-1,1)).getUTCDay()+6)%7;
 return ['L','M','M','J','V','S','D'].map((t,i)=>`<abbr title="${maj(SEM[(i+1)%7])}">${t}</abbr>`).join('')+'<span></span>'.repeat(vide)+Array.from({length:n},(_,i)=>{const d=`${E.mois}-${String(i+1).padStart(2,'0')}`;return`<button data-f="jour" data-v="${d}" aria-pressed="${d===E.pris}" aria-label="${jour(d,1)}"${d<E.de||d>E.a?' disabled':''} type="button">${i+1}</button>`}).join('')};
const accorde=()=>{const b=boite(),[a,m]=E.mois.split('-');$('.mt-j',b).innerHTML=jours();$('.mt-mois strong',b).textContent=`${maj(MOIS[m-1])} ${a}`;const[av,ap]=$$('.mt-mois .act',b);av.disabled=E.mois<=E.de.slice(0,7);ap.disabled=E.mois>=E.a.slice(0,7);const r=$('.rouge',b);r.disabled=!E.pris;r.innerHTML=E.pris?`Choisir le ${jour(E.pris)}`:'Choisis un jour'};
/* une seule feuille pour toutes les dates de ces écrans : prends(date) reçoit la réponse */
const calendrier=(titre,v,de,a,prends)=>{E.pris=v;E.mois=(v||(AUJ>a?a:AUJ)).slice(0,7);E.de=de;E.a=a;E.prends=prends;PF.ouvre(`<h2>${titre}</h2><div class="mt-mois"><button class="act" data-f="mois" data-v="-1" aria-label="Mois d’avant" type="button">${ico('prec')}</button><strong aria-live="polite"></strong><button class="act" data-f="mois" data-v="1" aria-label="Mois d’après" type="button">${ico('suiv')}</button></div><div class="mt-j"></div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="prend" type="button"></button></div>`,1);accorde()};
PF.geste('mois',b=>{const n=+b.dataset.v,[a,m]=E.mois.split('-').map(Number);E.mois=new Date(Date.UTC(a,m-1+n,1)).toISOString().slice(0,7);accorde();PF.anime($('.mt-j',boite()),[{opacity:0,transform:`translateX(${24*n}px)`},{opacity:1,transform:'none'}],{duration:300})});
PF.geste('jour',b=>{E.pris=b.dataset.v;accorde()});
PF.geste('prend',()=>{PF.ferme();E.prends(E.pris)});
const MIN=Array.from({length:12},(_,i)=>i*5);
const roue=(titre,v,prends)=>{E.h=Math.floor(v/60);E.mn=MIN.indexOf(v%60);if(E.mn<0)E.mn=0;E.prends=prends;const r=(k,l,nom)=>`<ul data-r="${k}" aria-label="${nom}">${l.map((x,i)=>`<li><button data-f="cran" data-v="${i}" type="button">${String(x).padStart(2,'0')}</button></li>`).join('')}</ul>`;
 PF.ouvre(`<h2>${titre}</h2><div class="mt-roue">${r('h',[...Array(24).keys()],'Heures')}<b>h</b>${r('mn',MIN,'Minutes')}</div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="heureOk" type="button"></button></div>`,1);
 const mot=()=>{$('.rouge',boite()).textContent=`Choisir ${heure(E.h*60+MIN[E.mn])}`};
 $$('.mt-roue ul',boite()).forEach(u=>{u.scrollTop=E[u.dataset.r]*46;u.addEventListener('scroll',()=>{const i=Math.max(0,Math.min(u.querySelectorAll('li').length-1,Math.round(u.scrollTop/46)));if(E[u.dataset.r]!==i&&boite()){E[u.dataset.r]=i;mot()}},{passive:true})});mot()};
PF.geste('cran',b=>b.closest('ul').scrollTo({top:b.dataset.v*46,behavior:PF.still?'auto':'smooth'}));
PF.geste('heureOk',()=>{const v=E.h*60+MIN[E.mn];PF.ferme();E.prends(v)});

/* ================= les morceaux d'un formulaire ================= */
const pose=(f,nom,val,i='suiv',v='')=>`<button class="mt-d" data-f="${f}"${v&&` data-v="${v}"`} type="button"><span>${val?`<small>${nom}</small>${val}`:nom}</span>${ico(i)}</button>`;
const groupe=(k,L,cl='gr2')=>`<div class="${cl} mt-c" role="group">${L.map(([v,n])=>`<button class="noir" data-f="mets" data-k="${k}" data-v="${v}" aria-pressed="${String(E.f[k])===String(v)}" type="button">${n}</button>`).join('')}</div>`;
const pas=(k,nom,v,min,max,dit='',av='')=>`<div class="mt-n">${av}<span>${nom}<small data-dit="${k}">${dit}</small></span><div class="mt-pas" role="group" aria-label="${nom}"><button data-f="pas" data-v="${k}" data-s="-1" aria-label="Moins"${v<=min?' disabled':''} type="button">${ico('moins')}</button><output>${v}</output><button data-f="pas" data-v="${k}" data-s="1" aria-label="Plus"${v>=max?' disabled':''} type="button">${ico('plus')}</button></div></div>`;
const inter=(k,nom,dit='')=>`<button class="gard" role="switch" data-f="inter" data-v="${k}" aria-checked="${!!E.f[k]}" type="button"><span>${nom}${dit&&`<small>${dit}</small>`}</span><i></i></button>`;
PF.geste('inter',b=>{const k=b.dataset.v;E.f[k]=!E.f[k];b.setAttribute('aria-checked',E.f[k]);E.touche=1});
const quitte=()=>{retient();const sort=()=>PF.toast('Revient en arrière, comme aujourd’hui.');E.touche?PF.question('Quitter sans enregistrer'+NB+'?','Ce que tu as rempli sera perdu.','Quitter',()=>{E.touche=0;sort()},'Rester'):sort()};
/* les champs écrits au clavier gardent leur texte quand la page se redessine */
const retient=()=>$$('.fc .champ input',stage()).forEach(i=>{E.f[i.id.slice(2)]=PF.net(i.value)});
const refais=()=>{retient();PF.redessine()};
addEventListener('input',e=>{if(e.target.closest&&e.target.closest('.fc .champ'))E.touche=1});
/* choisir dans une liste qu'on filtre en écrivant ; ce qui n'y est pas s'ajoute d'un geste */
const liste=(titre,L,quoi,prends)=>{E.prends=prends;PF.ouvre(`<h2>${titre}</h2><label class="mt-ch">${ico('chercher')}<input type="search" data-q placeholder="Rechercher ou ajouter" aria-label="Rechercher ou ajouter" autocomplete="off" spellcheck="false" enterkeyhint="search"></label><div class="mt-l">${L.map(([v,d])=>`<button data-f="pris" data-v="${v}" data-nom="${v}" type="button">${v}${d?`<small>${d}</small>`:''}</button>`).join('')}</div><button class="noir" data-f="ajoute" data-quoi="${quoi}" type="button" hidden></button><div class="choix un"><button class="noir" data-f="non" type="button">Annuler</button></div>`,1);document.activeElement.blur()};
addEventListener('input',e=>{if(!e.target.matches||!e.target.matches('[data-q]'))return;const r=e.target.closest('.boite')||stage(),t=PF.net(e.target.value),q=pour(t);let n=0,egal=0;
 $$('[data-nom]',r).forEach(l=>{const la=pour(l.dataset.nom).includes(q);l.hidden=!la;n+=la;egal|=pour(l.dataset.nom)===q});
 const a=$('[data-f=ajoute]',r);if(a){a.hidden=t.length<2||!!egal;a.innerHTML=`${ico('ajouter')}<span>Ajouter « ${t} »</span>`;a.dataset.v=t}
 const v=$('.vide-q',r);if(v)v.hidden=!!n;$$('.fc .bu',r).forEach(b=>{if($('[data-nom]',b))b.hidden=!n})});
PF.geste('pris',b=>{PF.ferme();E.prends(b.dataset.v)});
PF.geste('ajoute',b=>{const v=b.dataset.v;PF.ferme();if(b.dataset.quoi==='equipe')E.eq.push({n:v,st:'',a:''});E.prends(v);PF.toast(`${v} ajouté.`)});
const adversaire=()=>liste('Contre qui'+NB+'?',E.eq.map(x=>[x.n]),'equipe',v=>{retient();E.f.adv=v;E.ko='';E.touche=1;const x=E.eq.find(e=>e.n===v);if(E.f.ext)E.f.adresse=lieu(x);PF.redessine()});
PF.geste('adv',adversaire);
const lieu=x=>x?[x.st,x.a].filter(Boolean).join(', '):'';

/* ================= le maillot : le même dessin que dans l'appli ================= */
const KIT=[['Domicile','#D62828','#FFFFFF'],['Extérieur','#101418','#D62828']];
const maillot=([,c,t])=>{const id='mt'+(++n0),d='M190 28Q260 70 330 28L430 60Q490 85 502 200L418 232 405 152V560Q405 580 385 580H135Q115 580 115 560V152L102 232 18 200Q30 85 90 60Z';return`<svg viewBox="8 16 504 576" aria-hidden="true"><clipPath id="${id}"><path d="${d}"/></clipPath><path d="${d}" fill="${c}"/><g clip-path="url(#${id})" fill="${t}"><path d="M410 190 496 163 502 200 418 232ZM110 190 24 163 18 200 102 232ZM190 28Q260 70 330 28 326 64 260 74 194 64 190 28Z"/></g><path d="${d}" fill="none" stroke="${c==='#101418'?'#98a3b0':'rgba(0,0,0,.35)'}" stroke-width="9" stroke-linejoin="round"/></svg>`};

/* ================= un match ou un événement ================= */
const TYPES=[['ch','Championnat'],['am','Amical'],['en','Match entre nous'],['ev','Événement']],PRISES=[9,10,11,12,13,14];
const dcv=f=>f.cv==='6'?plus(f.d,-6):f.cv==='a'?AUJ:f.cvd;
const convoc=f=>{if(f.cv==='a')return['Ouverture dès l’enregistrement.',''];const d=dcv(f);
 if(f.cv==='6'&&d<=AUJ)return[`6 jours avant, c’est déjà passé (${jour(d)}) : les disponibilités s’ouvrent tout de suite.`,'at'];
 return[`Ouverture ${jour(d,1)} à ${heure(f.cv==='6'?720:f.cvh)}. La composition et les pronostics ouvrent aussi.`,'']};
const formulaire=()=>{const f=E.f,ev=f.type==='ev',en=f.type==='en',c=convoc(f),neuf=!E.mod;
 const quand=`<div class="gr2 mt-c">${pose('date','Date',maj(jour(f.d,1)),'calendar_month')}${pose('heure','Heure',heure(f.h),'horaire')}</div>`;
 return{titre:neuf?'Nouvel événement':ev?'Modifier l’événement':en?'Modifier · Entre nous':`Modifier · ${E.nom0}`,retour:quitte,menu:'calendrier',corps:
 (neuf?PF.bulle('Type',groupe('type',TYPES)):ev?'':en?'':PF.bulle('Type',groupe('type',TYPES.slice(0,2))))
 +(ev?PF.bulle('Événement',`<div class="dans">${PF.champ({id:'nom',nom:'Nom de l’événement',valeur:f.nom||''})}${PF.champ({id:'rdv',nom:'Lieu de rendez-vous',valeur:f.rdv||'',remplir:'street-address'})}</div>`,'or')+PF.bulle('Quand',quand,'or')
 :(en?'':PF.bulle('Match',`<div class="mt-c">${pose('adv','Adversaire',f.adv).replace('mt-d',`mt-d${E.ko?' ko':''}`)}${E.ko?`<p class="mt-f" role="alert">${E.ko}</p>`:''}</div>${groupe('ext',[[0,'Domicile'],[1,'Extérieur']])}<p class="mt-t">Maillot</p><div class="gr2 mt-c mt-k" role="group">${KIT.map((k,i)=>`<button class="noir" data-f="mets" data-k="mai" data-v="${i}" aria-pressed="${f.mai===i}" type="button">${maillot(k)}${k[0]}</button>`).join('')}</div>`,'match'))
 +PF.bulle('Quand',quand+`<p class="mt-t">Heure de rendez-vous</p><div class="gr2 mt-c"><button class="noir" data-f="rv" data-v="0" aria-pressed="${f.rv===null}" type="button">30 min avant</button><button class="noir" data-f="rv" data-v="1" aria-pressed="${f.rv!==null}" type="button">Choisir</button></div><p class="mt-dit">Rendez-vous à ${heure(f.rv===null?(f.h+1410)%1440:f.rv)}.</p>${f.type==='ch'?pas('j','Journée de championnat',f.j,1,50,f.j!==E.j0&&PRISES.includes(f.j)?'Déjà utilisée cette saison':''):''}`,'match')
 +PF.bulle('Convocations',`<p class="mt-t">Quand les ouvrir${NB}?</p><div class="gr3 mt-c">${[['6','6 jours avant'],['a','Maintenant'],['c','Choisir']].map(([v,n])=>`<button class="noir" data-f="cv" data-v="${v}" aria-pressed="${f.cv===v}" type="button">${n}</button>`).join('')}</div><p class="mt-dit ${c[1]}">${c[0]}</p>${neuf&&!en?pas('n','Joueurs convoqués',f.n,1,30):''}`)
 +PF.bulle('Lieu',`<div class="dans">${PF.champ({id:'adresse',nom:'Adresse, facultatif',valeur:f.adresse||'',remplir:'street-address'})}<button class="noir" style="margin-top:10px" data-f="stade" type="button">${ico('stade')}Autre stade</button></div>${en?'':inter('garde',f.ext?'Garder cette adresse pour cette équipe':'Garder pour nos matchs à domicile')}`))
 +(ev&&!neuf?`<div class="mt-s"><button class="noir" data-f="supprime" type="button">Supprimer l’événement</button></div>`:''),
 bas:`<button class="rouge" data-f="enregistre" type="button">${neuf?(ev?'Ajouter l’événement':'Ajouter le match'):'Enregistrer'}</button>`,
 apres(F){if(E.vu)return;E.vu=1;if(E.vers)$('.fc',F).scrollTop=$(`[aria-label="${E.vers}"]`,F).offsetTop-$('.fc',F).offsetTop}}};
PF.geste('mets',b=>{const k=b.dataset.k,v=b.dataset.v;retient();const x=/^\d$/.test(v)?+v:v;if(E.f[k]===x)return;E.f[k]=x;E.touche=1;
 if(k==='ext'){E.f.mai=x;E.f.adresse=x?lieu(E.eq.find(e=>e.n===E.f.adv)):CHEZ}
 PF.redessine()});
PF.geste('date',()=>{const p=E.page===passe;calendrier(p?'Quand s’est joué ce match'+NB+'?':'Quel jour'+NB+'?',E.f.d,p?'2010-01-01':AUJ,p?'2026-12-23':'2027-07-31',v=>{retient();E.f.d=v;E.ko='';E.touche=1;PF.redessine()})});
PF.geste('heure',()=>roue('À quelle heure'+NB+'?',E.f.h,v=>{retient();E.f.h=v;E.touche=1;PF.redessine()}));
PF.geste('rv',b=>{if(b.dataset.v==='0'){retient();E.f.rv=null;E.touche=1;PF.redessine()}else roue('Heure de rendez-vous',E.f.rv===null?(E.f.h+1410)%1440:E.f.rv,v=>{if(v>=E.f.h){PF.toast('Le rendez-vous doit être avant le match.');return}retient();E.f.rv=v;E.touche=1;PF.redessine()})});
PF.geste('cv',b=>{const v=b.dataset.v;if(v!=='c'){retient();E.f.cv=v;E.touche=1;PF.redessine();return}
 const d=dcv(E.f);calendrier('Ouvrir les convocations le…',d<AUJ?AUJ:d,AUJ,E.f.d,x=>roue('À quelle heure'+NB+'?',E.f.cvh,h=>{retient();Object.assign(E.f,{cv:'c',cvd:x,cvh:h});E.touche=1;PF.redessine()}))});
PF.geste('stade',()=>liste('Choisir un stade',E.st.map(x=>[x.n,x.a]),'stade',v=>{retient();const x=E.st.find(e=>e.n===v);E.f.adresse=lieu(x?{st:x.n,a:x.a}:{st:v});E.touche=1;PF.redessine()}));
PF.geste('supprime',()=>PF.question('Supprimer cet événement'+NB+'?','Il disparaît du calendrier pour tout le monde. Cette action est irréversible.','Supprimer l’événement',()=>{E.touche=0;fini('Événement supprimé.')}));
PF.geste('enregistre',b=>{retient();const f=E.f;if(f.type==='ev'){PF.faute('rdv',f.rdv?'':'Indique le lieu de rendez-vous.');PF.faute('nom',f.nom?'':'Écris le nom de l’événement.');if(!f.nom||!f.rdv)return}
 else if(f.type!=='en'&&!f.adv){E.ko='Choisis l’adversaire.';E.vu=1;PF.redessine();$('.mt-d.ko',stage()).scrollIntoView({block:'center'});return}
 patiente(b,'Enregistrement…',()=>{E.touche=0;PF.redessine();const q=f.type==='ev'?'Événement':'Match';fini(q+(E.mod?' enregistré.':' ajouté au calendrier.'))})});

/* ================= les nombres : moins, plus ================= */
const presents=()=>GENS.filter(n=>E.f.la.includes(n));
const buts=()=>Object.values(E.f.b).reduce((a,b)=>a+b,0);
PF.geste('pas',b=>{const k=b.dataset.v,d=+b.dataset.s,f=E.f,o=$('output',b.parentNode);E.touche=1;
 if(k.startsWith('b:')){const n=k.slice(2);f.b[n]=(f.b[n]||0)+d;refais();return}
 if(k==='sp'||k==='sc'){f[k]+=d;if(k==='sp')while(buts()>f.sp){const n=Object.keys(f.b).find(x=>f.b[x]);f.b[n]--}refais();return}
 f[k]+=d;const[min,max]=k==='j'?[1,50]:[1,30];PF.mot(o,String(f[k]),d);const[m,p]=$$('button',b.parentNode);m.disabled=f[k]<=min;p.disabled=f[k]>=max;if(k==='j')$('[data-dit=j]',stage()).textContent=f.j!==E.j0&&PRISES.includes(f.j)?'Déjà utilisée cette saison':''});

/* ================= un match passé ================= */
const GENS=['Adam','Aurélien','Baptiste','Corentin','Driss','Gaël','Hugo','Karim','Margaux','Pierre-Emmanuel','Rayan','Samba','Théo','Thomas Pe.','Thomas Ra.','Yanis'];
const DISPO={'4-3-3':['Gardien','Arrière gauche','Défenseur gauche','Défenseur droit','Arrière droit','Milieu défensif','Milieu gauche','Milieu droit','Ailier gauche','Buteur','Ailier droit'],'4-4-2':['Gardien','Arrière gauche','Défenseur gauche','Défenseur droit','Arrière droit','Milieu gauche','Milieu axial gauche','Milieu axial droit','Milieu droit','Attaquant gauche','Attaquant droit'],'4-2-3-1':['Gardien','Arrière gauche','Défenseur gauche','Défenseur droit','Arrière droit','Milieu défensif gauche','Milieu défensif droit','Milieu gauche','Milieu offensif','Milieu droit','Buteur']};
const tuile=(f,n,oui)=>`<button data-f="${f}" data-v="${n}" aria-pressed="${oui}" type="button">${tete(n)}<span>${n}</span></button>`;
const passe=()=>{const f=E.f,la=[...presents(),...E.f.anciens];return{titre:'Ajouter un match passé',retour:quitte,corps:
 `<p class="mt-int">${E.fait?`Match contre ${E.fait} ajouté. Au suivant : mêmes joueurs, une semaine plus tard.`:'Seuls l’adversaire, la date et le score sont obligatoires.'}</p>`
 +`<div class="mt-s" style="margin-top:0"><button class="noir" data-f="importe" type="button">Importer plusieurs matchs depuis un fichier</button></div>`
 +PF.bulle('Match',`<div class="mt-c mt-2">${pose('adv','Adversaire',f.adv).replace('mt-d',`mt-d${E.ko==='adv'?' ko':''}`)}${E.ko==='adv'?'<p class="mt-f" role="alert">Indique le nom de l’adversaire.</p>':''}${pose('date','Date',f.d?maj(jour(f.d,1)):'','calendar_month').replace('mt-d',`mt-d${E.ko==='date'?' ko':''}`)}${E.ko==='date'?'<p class="mt-f" role="alert">Indique la date du match.</p>':''}</div>${groupe('ext',[[0,'Domicile'],[1,'Extérieur']])}${groupe('type',TYPES.slice(0,2))}<div class="dans" style="padding-top:2px">${PF.champ({id:'adresse',nom:'Lieu, facultatif',valeur:f.adresse||'',remplir:'street-address'})}</div>`,'match')
 +PF.bulle('Score',`<div class="mt-sc">${[['sp',NOUS],['sc',f.adv||'Adversaire']].map(([k,n])=>`<div><span>${n}</span><div class="mt-pas" role="group" aria-label="Buts, ${n}"><button data-f="pas" data-v="${k}" data-s="-1" aria-label="Moins"${f[k]?'':' disabled'} type="button">${ico('moins')}</button><output>${f[k]}</output><button data-f="pas" data-v="${k}" data-s="1" aria-label="Plus"${f[k]>29?' disabled':''} type="button">${ico('plus')}</button></div></div>`).join('')}</div>`,'match')
 +PF.bulle(la.length?`Joueurs présents, ${la.length}`:'Joueurs présents',`<div class="mt-p">${[...GENS,...f.anciens].map(n=>tuile('present',n,f.la.includes(n)||f.anciens.includes(n))).join('')}</div><div class="mt-c" style="padding-top:0"><button class="noir" data-f="ancien" type="button">${ico('ajouter')}Ancien joueur</button></div>`)
 +(f.sp?PF.bulle(`Buteurs, ${buts()} sur ${f.sp}`,la.length?`<ul class="lignes">${la.map(n=>`<li>${pas('b:'+n,n,f.b[n]||0,0,buts()>=f.sp?(f.b[n]||0):99,'',tete(n))}</li>`).join('')}</ul><p class="mt-dit" style="padding-top:10px">Tu peux laisser un but sans buteur : contre son camp, oubli…</p>`:'<p class="dans">Choisis d’abord les joueurs présents.</p>','vert'):'')
 +PF.bulle('Homme du match',la.length?`<div class="mt-p un">${la.map(n=>tuile('hdm',n,f.hdm===n)).join('')}</div>`:'<p class="dans">Choisis d’abord les joueurs présents.</p>')
 +`<section class="bloc bu" aria-label="Composition"><button class="tete" data-f="compo" aria-expanded="${!!E.compo}" type="button"><h3>Composition, facultatif</h3>${ico('bas')}</button><div class="pli"><div><div class="mt-c">${pose('dispo','Dispositif',f.di||'Pas de composition')}</div>${f.di?`<ul class="lignes">${DISPO[f.di].map((p,i)=>PF.ligne({nom:p,etat:f.po[i]||'Choisir',f:'poste',v:String(i)})).join('')}</ul><p class="mt-dit" style="padding-top:10px">Les présents qui ne sont pas placés seront sur le banc.</p>`:''}</div></div></section>`,
 bas:`<div class="mt-2"><button class="rouge" data-f="passeOk" type="button">Enregistrer</button><button class="noir" data-f="passeOk" data-v="1" type="button">Enregistrer et ajouter le suivant</button></div>`,
 apres(F){if(E.vu)return;E.vu=1;if(E.vers)$('.fc',F).scrollTop=$(`[aria-label^="${E.vers}"]`,F).offsetTop-$('.fc',F).offsetTop}}};
PF.geste('present',b=>{const n=b.dataset.v,f=E.f;E.touche=1;if(f.anciens.includes(n))f.anciens=f.anciens.filter(x=>x!==n);else if(f.la.includes(n))f.la=f.la.filter(x=>x!==n);else{f.la.push(n);refais();return}
 delete f.b[n];if(f.hdm===n)f.hdm='';for(const i in f.po)if(f.po[i]===n)delete f.po[i];refais()});
PF.geste('hdm',b=>{const n=b.dataset.v;E.f.hdm=E.f.hdm===n?'':n;E.touche=1;$$('.mt-p.un button',stage()).forEach(x=>x.setAttribute('aria-pressed',x.dataset.v===E.f.hdm))});
PF.geste('ancien',()=>PF.ouvre(`<h2>Ancien joueur</h2><p>Un joueur qui n’est plus dans l’effectif.</p>${PF.champ({id:'anc',nom:'Prénom et nom'})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="ancienOk" type="button">Ajouter</button></div>`,1));
PF.geste('ancienOk',()=>{const n=PF.net(PF.valeur('anc')),f=n.length<2?'Écris son prénom et son nom.':[...GENS,...E.f.anciens].includes(n)?'Ce joueur est déjà dans la liste.':'';PF.faute('anc',f);if(f)return;E.f.anciens.push(n);E.touche=1;PF.ferme();refais()});
PF.geste('compo',b=>{E.compo=!E.compo;b.setAttribute('aria-expanded',E.compo)});
const radios=(titre,l,v,prends)=>{E.prends=prends;PF.ouvre(`<h2>${titre}</h2><div class="mt-l" role="radiogroup">${l.map(([k,n])=>`<button class="coche" role="radio" data-f="radio" data-v="${k}" aria-checked="${k===(v||'')}" type="button"><i>${ico('check')}</i><span>${n}</span></button>`).join('')}</div><div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`,1)};
PF.geste('radio',b=>{$$('.coche',b.parentNode).forEach(n=>n.setAttribute('aria-checked',n===b));setTimeout(()=>{PF.ferme();E.prends(b.dataset.v)},PF.still?0:220)});
PF.geste('dispo',()=>radios('Dispositif',[['','Pas de composition'],...Object.keys(DISPO).map(k=>[k,k])],E.f.di,v=>{if(v===(E.f.di||''))return;const met=()=>{E.f.di=v;E.f.po={};E.touche=1;refais()};Object.keys(E.f.po).length?PF.question('Changer de dispositif'+NB+'?','Les titulaires déjà placés seront retirés de la composition.','Changer de dispositif',met):met()}));
PF.geste('poste',b=>{const i=b.dataset.v,pris=Object.entries(E.f.po).filter(([k])=>k!==i).map(x=>x[1]),l=[...presents(),...E.f.anciens].filter(n=>!pris.includes(n));if(!l.length&&!pris.length){PF.toast('Choisis d’abord les joueurs présents.');return}
 radios(DISPO[E.f.di][i],[['','Personne'],...l.map(n=>[n,n])],E.f.po[i],v=>{if(v)E.f.po[i]=v;else delete E.f.po[i];E.touche=1;refais()})});
PF.geste('passeOk',b=>{retient();const f=E.f,suivant=!!b.dataset.v;E.ko=!f.adv?'adv':!f.d?'date':'';if(E.ko){PF.redessine();$('.mt-d.ko',stage()).scrollIntoView({block:'center'});return}
 patiente(b,'Enregistrement…',()=>{const a=f.adv;E.touche=0;if(suivant){const d=plus(f.d,7);E.fait=a;E.f={...PASSE(),la:f.la,anciens:f.anciens,d:d>'2026-12-23'?f.d:d};E.vu=1;PF.page(passe,1)}else PF.redessine();(suivant?PF.toast:fini)(`Match contre ${a} ajouté à l’historique.`)})});

/* ================= importer ================= */
const LUS=[['12 septembre 2024','AS Montcornu','2 à 1'],['19 septembre 2024','FC Pont-Merlan','0 à 0'],['26 septembre 2024',LONG,'1 à 3'],['3 octobre 2024','Racing Corvenoire','4 à 2']];
const importe=()=>({titre:'Importer l’historique',retour:()=>PF.page(passe,-1),corps:
 PF.bulle('1. Préparer le fichier',`<div class="mt-b"><p>Copie ce message, colle-le dans une IA avec tes anciens matchs. Elle te rend un fichier.</p><button class="noir" data-f="prompt" type="button">${ico('copier')}Copier le message</button></div>`)
 +PF.bulle('2. Choisir le fichier',`<div class="mt-b"><p>400 matchs au plus. Rien n’est envoyé avant ta confirmation.</p>${E.faux?'<p class="faute" role="alert">Ce fichier n’a pas la bonne forme. Redemande-le à ton IA avec le message copié.</p>':''}<button class="noir" data-f="fichier" type="button">${ico('document')}${E.lu?'Choisir un autre fichier':'Choisir le fichier'}</button></div>`)
 +(E.lu?PF.bulle('3. Vérifier avant d’importer',`<ul class="lignes">${LUS.map(([d,a,r])=>`<li><div class="ligne"><span>${a}<small>${d}</small></span><em>${r}</em></div></li>`).join('')}</ul><p class="mt-dit" style="padding-top:10px">Et 38 autres. Les matchs déjà présents seront ignorés.</p>`,'match'):''),
 bas:E.lu?'<button class="rouge" data-f="importeOk" type="button">Importer 42 matchs</button>':''});
PF.geste('importe',()=>{retient();PF.page(importe,1)});
PF.geste('prompt',()=>PF.toast('Message copié. Colle-le dans ton IA.'));
PF.geste('fichier',()=>{E.lu=1;E.faux=0;PF.redessine()});
PF.geste('importeOk',b=>patiente(b,'Import en cours…',()=>{E.lu=0;PF.redessine();PF.toast('42 matchs importés, 0 déjà présent.')}));

/* ================= équipes adverses et stades ================= */
const carnet=()=>{const q=E.o==='eq',l=(q?E.eq:E.st).slice().sort((a,b)=>a.n.localeCompare(b.n));return{titre:'Équipes et stades',retour:1,corps:PF.onglets([['eq','Équipes adverses'],['st','Stades']],E.o,'onglet','og','Équipes ou stades')
 +(l.length?`<label class="mt-ch">${ico('chercher')}<input type="search" data-q placeholder="Rechercher" aria-label="Rechercher" autocomplete="off" spellcheck="false" enterkeyhint="search"></label>`+PF.bulle(s(l.length,q?'équipe':'stade'),`<ul class="lignes">${l.map(x=>`<li data-cle="${x.n}" data-nom="${x.n}">${PF.ligne({nom:x.n,dit:q?`${x.st||'Stade non renseigné'}<br>${x.a||'Adresse non renseignée'}`:x.a,f:'fiche',v:x.n}).slice(4,-5)}</li>`).join('')}</ul>`)+`<p class="bloc bu dans vide-q" role="status" hidden>${q?'Aucune équipe trouvée.':'Aucun stade trouvé.'}</p>`
 :seule(ico('stade'),q?'Aucune équipe enregistrée':'Aucun stade enregistré',q?'Chaque adversaire d’un match créé arrive aussi ici.':'Ajoute les stades où vous jouez souvent.')),
 bas:`<button class="rouge" data-f="fiche" type="button">${q?'Ajouter une équipe':'Ajouter un stade'}</button>`}};
PF.geste('onglet',b=>{if(E.o===b.dataset.v)return;E.o=b.dataset.v;PF.redessine()});
PF.geste('fiche',b=>{const q=E.o==='eq',x=E.x=(q?E.eq:E.st).find(e=>e.n===b.dataset.v)||null;PF.ouvre(`<h2>${q?(x?'Modifier l’équipe':'Nouvelle équipe'):x?'Modifier le stade':'Nouveau stade'}</h2>${PF.champ({id:'fn',nom:q?'Équipe':'Nom du stade',valeur:x?x.n:''})}${q?PF.champ({id:'fs',nom:'Stade',valeur:x?x.st:''}):''}${PF.champ({id:'fa',nom:'Adresse',valeur:x?x.a:'',remplir:'street-address'})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="ficheOk" type="button">Enregistrer</button></div>${x?`<button class="noir" data-f="jette" type="button">${q?'Supprimer l’équipe':'Supprimer le stade'}</button>`:''}`,1);if(x)document.activeElement.blur()});
PF.geste('ficheOk',()=>{const q=E.o==='eq',l=q?E.eq:E.st,n=PF.net(PF.valeur('fn')),a=PF.net(PF.valeur('fa')),x=E.x,fa=!q&&!a?'Adresse obligatoire':'',fn=n.length<2?(q?'Nom trop court':'Nom obligatoire'):l.some(e=>e!==x&&pour(e.n)===pour(n))?(q?'Cette équipe existe déjà.':'Ce stade existe déjà.'):'';PF.faute('fa',fa);PF.faute('fn',fn);if(fa||fn)return;const v=q?{n,a,st:PF.net(PF.valeur('fs'))}:{n,a};x?Object.assign(x,v):l.push(v);PF.ferme();PF.redessine();PF.toast(q?(x?'Équipe et stade mis à jour.':'Équipe ajoutée.'):x?'Stade mis à jour.':'Stade ajouté.')});
PF.geste('jette',()=>{const q=E.o==='eq',x=E.x;if(q&&x.lie){PF.ouvre(`<h2>${x.n} est conservée</h2><p>Cette équipe possède un historique de matchs. Tu peux modifier son nom, son stade ou son adresse.</p><div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`);return}
 PF.question(q?'Supprimer cette équipe'+NB+'?':'Supprimer ce stade'+NB+'?',q?`${x.n} disparaît de la liste.`:`${x.n} disparaît de la liste. Les matchs déjà créés gardent leur adresse.`,q?'Supprimer l’équipe':'Supprimer le stade',()=>{if(q)E.eq=E.eq.filter(e=>e!==x);else E.st=E.st.filter(e=>e!==x);PF.redessine();PF.toast(q?'Équipe supprimée.':'Stade supprimé.')})});

/* ================= les situations ================= */
const NEUF=()=>({type:'ch',adv:'',ext:0,mai:0,d:'2026-12-25',h:1260,rv:null,j:15,cv:'6',cvd:'2026-12-25',cvh:720,adresse:CHEZ,garde:1,n:14});
const M5=()=>({...NEUF(),adv:'AS Montcornu',d:'2027-01-10',h:600,j:12});
const PASSE=()=>({adv:'',d:'',ext:0,type:'ch',adresse:'',sp:0,sc:0,la:[],anciens:[],b:{},hdm:'',di:'',po:{}});
const REMPLI=()=>({...PASSE(),adv:'AS Montcornu',d:'2025-05-18',ext:1,sp:3,sc:1,la:GENS.filter(n=>!['Driss','Samba','Théo'].includes(n)),b:{Karim:2,Rayan:1},hdm:'Karim'});
const S=(groupe,id,nom,avant,ecran,f,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){clearTimeout(attente);E={eq:EQ(),st:ST(),o:'eq',page:ecran,f:f?f():{},touche:0,ko:'',...plus};E.nom0=E.f.adv;E.j0=E.mod?E.f.j:0}});
const N='Créer',M='Modifier',P='Matchs passés',C='Équipes et stades';
S(N,'nouveau','Nouveau match','match-creer',formulaire,NEUF,{},['L’adversaire se choisit dans une liste. S’il n’y est pas, son nom s’ajoute d’un geste.','Les convocations ont leur bulle : quand elles ouvrent, et combien de joueurs.']);
S(N,'nouveau-rempli','Un match rempli','match-creer',formulaire,()=>({...M5(),d:'2027-02-21',j:15}),{vers:'Quand'},['La phrase sous les boutons donne le jour exact d’ouverture.']);
S(N,'entre-nous','Match entre nous','match-creer',formulaire,()=>({...NEUF(),type:'en',d:'2027-01-20',h:1200}),{},['Seul ce qui sert reste à l’écran.']);
S(N,'evenement','Événement','evenement-creer',formulaire,()=>({...NEUF(),type:'ev',d:'2027-01-30',h:1140}),{},['L’or des événements, comme dans le calendrier.']);
S(M,'modifier','Modifier un match','match-modifier',formulaire,M5,{mod:1},['La même page que pour créer : rien à réapprendre.']);
S(M,'modifier-evenement','Modifier un événement','evenement-modifier',formulaire,()=>({...NEUF(),type:'ev',nom:'Repas du club',rdv:'Salle des fêtes, place du Marché',d:'2027-01-23',h:1170}),{mod:1},['« Supprimer » est écrit, ce n’est plus une petite icône.']);
S(P,'passe','Ajouter un match passé','passe',passe,PASSE,{},['L’obligatoire est en haut, le reste vient après.']);
S(P,'passe-rempli','Présents, buteurs, homme du match','passe',passe,REMPLI,{vers:'Joueurs présents'},['Toucher une tête suffit. Les buteurs n’apparaissent que s’il y a des buts.']);
S(P,'passe-compo','La composition','passe',passe,()=>({...REMPLI(),di:'4-3-3',po:{0:'Yanis',9:'Karim'}}),{compo:1,vers:'Composition'},['Les postes sont en toutes lettres.']);
S(P,'importer','Importer','import',importe,REMPLI,{},['Plus de mots comme « JSON » ou « prompt ».']);
S(P,'importer-lu','Fichier lu','import',importe,REMPLI,{lu:1},['Rien ne part avant le bouton rouge.']);
S(P,'importer-faux','Mauvais fichier','import',importe,REMPLI,{faux:1},[]);
S(C,'equipes','Équipes adverses','equipes',carnet,0,{},['Toucher une équipe l’ouvre. « Supprimer » est dedans.']);
S(C,'stades','Stades','stades',carnet,0,{o:'st'},['La poubelle à côté de chaque stade partait trop vite sous le doigt.']);
S(C,'carnet-vide','Aucun stade','stades',carnet,0,{o:'st',st:[]},[]);
})();
