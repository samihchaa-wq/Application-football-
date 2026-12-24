/* Indisponibilité (31) et pages d'erreur (33) : introuvable, club suspendu, connexion perdue, incident. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={},attente=0;
const patiente=(b,mot,puis,ms=1000)=>{b.disabled=true;b.classList.add('cx-occupe');b.innerHTML=`<i class="cx-tour"></i>${mot}`;clearTimeout(attente);attente=setTimeout(puis,ms)};
const nc=t=>t.replace(/[ÉéEe]cris-nous/g,m=>`<span class="cx-nc">${m}</span>`);

/* ================= les dates : AAAA-MM-JJ, aujourd'hui est le 24 décembre 2026 ================= */
const AUJ='2026-12-24',FIN='2027-12-25',MOIS=['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'];
const jour=d=>{const [a,m,j]=d.split('-').map(Number);return`${j===1?'1er':j}&nbsp;${MOIS[m-1]}${a===2026?'':'&nbsp;'+a}`};
const periode=(p)=>p.du===p.au?`le ${jour(p.du)}`:p.du.slice(0,7)===p.au.slice(0,7)?`du ${jour(p.du).split('&')[0]} au ${jour(p.au)}`:`du ${jour(p.du)} au ${jour(p.au)}`;
const maj=t=>t[0].toUpperCase()+t.slice(1);
const etat=p=>p.au<AUJ?2:p.du>AUJ?1:0;
const MOI=[{id:'a',du:'2026-12-21',au:'2026-12-27',r:'Vacances en famille'},{id:'b',du:'2027-02-13',au:'2027-02-20',r:'Ski'},{id:'c',du:'2026-11-14',au:'2026-11-14',r:''}];
const CLUB=[{id:'k',n:'Karim Benali',i:'KB',du:'2026-12-21',au:'2026-12-27',r:'Vacances en famille',s:'2026-11-02'},{id:'m',n:'Maximilien de la Roche-Vauvert',i:'MR',du:'2026-12-19',au:'2027-01-03',r:'',s:'2026-11-02'},{id:'h',n:'Hugo Lefort',i:'HL',du:'2027-01-16',au:'2027-01-16',r:'Mariage de ma sœur',s:'2026-11-02'}];

/* ================= Indisponibilité ================= */
const TITRES=['En cours','À venir','Terminées'],TEINTE=['bord','',''];
const groupes=(l,f)=>[0,1,2].map(k=>{const g=l.filter(p=>etat(p)===k).sort((x,y)=>k===2?(x.du<y.du?1:-1):(x.du<y.du?-1:1));return g.length?`<section class="bloc bu ${TEINTE[k]}" aria-label="${TITRES[k]}" data-cle="g${k}"><div class="tete"><h3>${TITRES[k]}</h3></div><ul class="lignes ip-l">${g.map(p=>f(p,k)).join('')}</ul></section>`:''}).join('');
const mienne=(p,k)=>`<li data-cle="${p.id}"><h4>${maj(periode(p))}</h4>${p.r?`<p>${p.r}</p>`:''}${k<2?`<div class="gr2"><button class="noir" data-f="annule" data-v="${p.id}" type="button">Annuler</button><button class="noir" data-f="modifie" data-v="${p.id}" type="button">Modifier</button></div>`:''}</li>`;
const sienne=p=>`<li class="ip-q"><i class="av">${p.i}</i><span><h4>${p.n}</h4><p>${maj(periode(p))}</p>${p.r?`<p>${p.r}</p>`:''}<small>Saisie le ${jour(p.s)}</small></span></li>`;
const seule=(i,t,d,b='')=>`<section class="bloc seule" role="status">${i}<h2 class="cx-t">${t}</h2>${d?`<p>${d}</p>`:''}${b}</section>`;
const indispo=()=>{
 const club=E.admin&&E.onglet==='club',l=club?E.club:E.moi;
 const corps=E.panne===2?seule('<i class="cx-tour"></i>','Un instant…',''):E.panne?seule(ico('sans_reseau'),'Chargement impossible','Le serveur met trop de temps à répondre. Réessaie.','<button class="noir" data-f="reessaie" type="button">Réessayer</button>')
  :l.length?groupes(l,club?sienne:mienne)
  :club?seule(ico('groupe'),'Aucune indisponibilité déclarée','Personne n’a signalé d’absence pour le moment.'):seule(ico('valide'),'Aucune indisponibilité','Tu ne seras pas convoqué pendant tes périodes d’absence.');
 return{titre:'Indisponibilité',retour:1,centre:!E.admin&&(E.panne||!l.length),corps:(E.admin?PF.onglets([['moi','Moi'],['club','Équipe']],E.onglet,'onglet','og','Moi ou l’équipe'):'')+corps,
  bas:club?'':'<button class="rouge" data-f="declare" type="button">Déclarer une indisponibilité</button>',
  apres(F){if(E.coupe)F.insertAdjacentHTML('afterbegin',bandeau());if(E.vu)return;E.vu=1;if(E.ouvre)E.ouvre()}}};
PF.geste('onglet',b=>{if(E.onglet===b.dataset.v)return;E.onglet=b.dataset.v;PF.redessine()});
PF.geste('reessaie',()=>{E.panne=2;PF.redessine();clearTimeout(attente);attente=setTimeout(()=>{E.panne=0;PF.redessine()},1000)});
PF.geste('annule',b=>{const p=E.moi.find(x=>x.id===b.dataset.v);PF.question('Annuler cette indisponibilité&nbsp;?',`Tu redeviendras convocable ${periode(p)}. Les matchs concernés repasseront en attente de ta réponse.`,'Annuler la période',()=>{E.moi=E.moi.filter(x=>x!==p);PF.redessine();PF.toast('Indisponibilité annulée.')},'Garder')});

/* la feuille : la période, puis la raison. Toucher une date montre le mois à la place, dans la même feuille */
const boite=()=>$('.voile:not([data-fin]) .boite',stage());
const formulaire=()=>{const s=E.saisie,d=(k,t)=>`<div><span id="ip-${k}">${t}</span><button class="ip-d" data-f="date" data-v="${k}" aria-labelledby="ip-${k} ip-v${k}" type="button"><span id="ip-v${k}">${jour(s[k])}</span>${ico('calendar_month')}</button></div>`;
 return`<h2>${s.id?'Modifier mon indisponibilité':'Déclarer une indisponibilité'}</h2><p>Pendant cette période tu ne fais plus partie de l’effectif convocable et tu ne reçois plus les notifications des matchs concernés.</p><div class="ip-dates">${d('du','Du')}${d('au','Au')}</div>${PF.champ({id:'raison',nom:'Raison (facultatif)',valeur:s.r,aide:'Visible par toi et les admins. Pas de détail médical.'})}<div class="choix"><button class="noir" data-f="non" type="button">Fermer</button><button class="rouge" data-f="enregistre" type="button">Enregistrer</button></div>`};
const ouvre=p=>{E.saisie=p?{...p}:{du:AUJ,au:AUJ,r:''};PF.ouvre(formulaire(),1);$('#c-raison',stage()).maxLength=200;$('.ip-d',stage()).focus({preventScroll:true})}; /* pas le champ : le clavier s'ouvrirait tout seul */
const remplace=(h,sens)=>{const b=boite();b.innerHTML=h;b.scrollTop=0;if($('#c-raison',b))$('#c-raison',b).maxLength=200;for(const n of b.children)PF.anime(n,[{opacity:0,transform:`translateX(${28*sens}px)`},{opacity:1,transform:'none'}],{duration:320})};
PF.geste('declare',()=>ouvre());
PF.geste('modifie',b=>ouvre(E.moi.find(x=>x.id===b.dataset.v)));
PF.geste('enregistre',b=>{E.saisie.r=PF.net(PF.valeur('raison'));$$('.boite button,.boite input',stage()).forEach(n=>n.disabled=true);patiente(b,'Enregistrement…',()=>{const s=E.saisie;E.moi=[...E.moi.filter(x=>x.id!==s.id),{...s,id:s.id||'n'+Date.now()}];PF.ferme();PF.redessine()},800)});

/* le mois */
const iso=(a,m,j)=>`${a}-${String(m).padStart(2,'0')}-${String(j).padStart(2,'0')}`;
const premier=()=>E.quoi==='du'?AUJ:E.saisie.du<AUJ&&E.saisie.au<AUJ?AUJ:E.saisie.du;
const jours=()=>{const [a,m]=E.mois.split('-').map(Number),n=new Date(Date.UTC(a,m,0)).getUTCDate(),vide=(new Date(Date.UTC(a,m-1,1)).getUTCDay()+6)%7;
 let du=E.saisie.du,au=E.saisie.au;if(E.quoi==='du'){du=E.pris;if(au<du)au=du}else au=E.pris;
 return ['L','M','M','J','V','S','D'].map((t,i)=>`<abbr title="${['Lundi','Mardi','Mercredi','Jeudi','Vendredi','Samedi','Dimanche'][i]}">${t}</abbr>`).join('')+'<span></span>'.repeat(vide)+Array.from({length:n},(_,i)=>{const d=iso(a,m,i+1),c=(d>=du&&d<=au?'dans-p ':'')+(d===du?'du ':'')+(d===au?'au':'');return`<button class="${c}" data-f="jour" data-v="${d}" aria-pressed="${d===E.pris}" aria-label="${jour(d)}"${d<premier()||d>FIN?' disabled':''} type="button">${i+1}</button>`}).join('')};
const nomMois=()=>{const [a,m]=E.mois.split('-').map(Number);return`${maj(MOIS[m-1])} ${a}`};
const calendrier=()=>`<h2>${E.quoi==='du'?'Premier jour d’absence':'Dernier jour d’absence'}</h2><div class="ip-mois"><button class="act" data-f="mois" data-v="-1" aria-label="Mois d’avant" type="button">${ico('prec')}</button><strong aria-live="polite">${nomMois()}</strong><button class="act" data-f="mois" data-v="1" aria-label="Mois d’après" type="button">${ico('suiv')}</button></div><div class="ip-j">${jours()}</div><div class="choix"><button class="noir" data-f="revient" type="button">Annuler</button><button class="rouge" data-f="prend" type="button"></button></div>`;
const accorde=()=>{const b=boite();$('.ip-j',b).innerHTML=jours();$('.ip-mois strong',b).textContent=nomMois();const [av,ap]=$$('.ip-mois .act',b);av.disabled=E.mois<=premier().slice(0,7);ap.disabled=E.mois>=FIN.slice(0,7);$('.rouge',b).innerHTML=`Choisir le ${jour(E.pris)}`};
PF.geste('date',b=>{E.saisie.r=PF.net(PF.valeur('raison'));E.quoi=b.dataset.v;const v=E.saisie[E.quoi],p=premier();E.pris=v<p?p:v;E.mois=E.pris.slice(0,7);remplace(calendrier(),1);accorde()});
PF.geste('mois',b=>{const s=+b.dataset.v,[a,m]=E.mois.split('-').map(Number),d=new Date(Date.UTC(a,m-1+s,1));E.mois=d.toISOString().slice(0,7);accorde();PF.anime($('.ip-j',boite()),[{opacity:0,transform:`translateX(${24*s}px)`},{opacity:1,transform:'none'}],{duration:300})});
PF.geste('jour',b=>{E.pris=b.dataset.v;accorde()});
PF.geste('revient',()=>remplace(formulaire(),-1));
PF.geste('prend',()=>{E.saisie[E.quoi]=E.pris;if(E.saisie.au<E.saisie.du)E.saisie.au=E.saisie.du;remplace(formulaire(),-1)});

/* ================= Connexion perdue : un bandeau au-dessus de n'importe quel écran ================= */
const bandeau=()=>`<section class="bloc av2 er-coupe" role="status">${ico('sans_reseau')}<p><strong>Connexion perdue</strong><small>${E.coupe===2?'Toujours pas de réseau. Tout se rechargera à son retour.':'Les données affichées peuvent être obsolètes.'}</small></p><button class="noir" data-f="reseau" type="button">Réessayer</button></section>`;
PF.geste('reseau',b=>patiente(b,'Essai…',()=>{E.coupe=E.coupe===1?2:0;PF.redessine()}));

/* ================= les pages d'erreur ================= */
const introuvable=()=>({menu:null,titre:'Page introuvable',centre:1,corps:`<section class="bloc seule">${ico('itineraire')}<h2 class="cx-t">Page introuvable</h2><p>Cette adresse n’existe pas ou n’est plus disponible.</p><button class="rouge" data-f="ailleurs" data-v="${E.dehors?'l’écran Connexion':'le calendrier'}" type="button">${E.dehors?'Retour à l’accueil':'Retour au calendrier'}</button></section>`});
const suspendu=()=>{const paie=E.admin&&!E.ferme;return{menu:null,titre:'Accès suspendu',centre:1,
 corps:`<section class="bloc seule">${ico('cadenas')}<h2 class="cx-t">L’accès de ton club est suspendu</h2><p>${E.ferme?'L’équipe Petit Filet a fermé l’accès. Les données du club sont conservées.':'Les données du club sont conservées. L’accès revient dès que l’abonnement est réglé.'}</p>${paie?'<button class="rouge" data-f="paie" type="button">Payer par carte</button>':''}<button class="noir" data-f="actualise" type="button">${paie?'J’ai payé&nbsp;: actualiser':'Actualiser'}</button></section>`
 +`<section class="bloc bu er-c"><p>${nc(E.ferme?'Écris-nous pour en savoir plus.':paie?'Tu préfères un virement ou un chèque&nbsp;? Écris-nous&nbsp;: l’accès revient dès le paiement noté.':'Administrateur du club&nbsp;: écris-nous pour régler l’abonnement, l’accès revient dès le paiement noté.')}</p><p class="er-mail">contact@petitfilet.fr</p><button class="noir" data-f="ecrit" type="button">${ico('mail')}Nous écrire</button></section>`
 +`<section class="bloc bu er-pied"><button class="noir" data-f="sortir" type="button">${ico('sortie')}Se déconnecter</button></section>`}};
PF.geste('paie',b=>patiente(b,'Ouverture du paiement…',()=>{PF.redessine();PF.toast('Ouvre la page de paiement, comme aujourd’hui.')}));
PF.geste('actualise',b=>{const t=b.innerHTML;patiente(b,t,()=>{PF.redessine();PF.toast('Si le club a rouvert, l’accueil s’ouvre, comme aujourd’hui.')})});
PF.geste('ecrit',()=>PF.toast('Ouvre un e-mail prêt à écrire, comme aujourd’hui.'));
PF.geste('sortir',()=>PF.question('Se déconnecter&nbsp;?','Tu devras te reconnecter pour accéder à l’application.','Se déconnecter',()=>PF.toast('L’écran Connexion s’ouvre, comme aujourd’hui.')));
const incident=()=>({menu:null,centre:1,corps:`<section class="bloc seule" role="alert">${ico('erreur')}<h2 class="cx-t">Une erreur est survenue</h2><p>Cette partie de l’application est momentanément indisponible.</p><p class="er-ref">Référence&nbsp;: <span class="cx-nc">PF-7K2M9Q</span></p></section>`});

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){clearTimeout(attente);E={moi:MOI,club:CLUB,onglet:'moi',...plus}}});
const A='Indisponibilité',B='Erreurs';
S(A,'indispo','Mes périodes','indispo',indispo,{},["Les périodes sont rangées : en cours, à venir, terminées. Bordeaux, la couleur des absents.","« Annuler » et « Modifier » sont de vrais boutons, assez grands.","Le mois ne se répète plus : « Du 21 au 27 décembre »."]);
S(A,'indispo-vide','Aucune période','indispo-vide',indispo,{moi:[]},["Les mots d'aujourd'hui."]);
S(A,'indispo-form','Déclarer','indispo-form',indispo,{moi:[],ouvre:()=>ouvre()},["Les dates passent avant la raison : elles sont obligatoires, la raison ne l'est pas.","Touche une date : le mois s'affiche dans la même feuille."]);
S(A,'indispo-date','Choisir un jour','indispo-date',indispo,{moi:[],ouvre(){E.saisie={du:'2027-02-13',au:'2027-02-20',r:'Ski'};PF.ouvre(formulaire(),1);E.quoi='au';E.pris='2027-02-20';E.mois='2027-02';boite().innerHTML=calendrier();accorde()}},["On voit toute la période, pas seulement un jour.","Le bouton rouge dit quel jour tu choisis."]);
S(A,'indispo-equipe','L’équipe, vue du responsable','indispo-equipe',indispo,{admin:1,onglet:'club'},["Même rangement : qui est absent maintenant se lit en premier."]);
S(A,'indispo-equipe-vide','L’équipe, personne','indispo-equipe-vide',indispo,{admin:1,onglet:'club',club:[]},["Les mots d'aujourd'hui."]);
S(A,'indispo-panne','Panne','indispo-panne',indispo,{panne:1},["Touche « Réessayer »."]);
S(B,'hors-ligne','Connexion perdue','hors-ligne',indispo,{coupe:1},["Le bandeau se pose en haut de n'importe quel écran. En or : à surveiller, pas une faute.","Touche « Réessayer » deux fois : toujours rien, puis le réseau revient."]);
S(B,'introuvable','Page introuvable','introuvable',introuvable,{},["Les mêmes mots, dans une bulle."]);
S(B,'introuvable-dehors','Introuvable, sans être connecté','introuvable',introuvable,{dehors:1},["Seul le bouton change."]);
S(B,'suspendu-joueur','Club suspendu, un joueur','suspendu-joueur',suspendu,{},["Trois sujets, trois bulles : ce qui se passe, nous écrire, se déconnecter.","Aucun lien rose : ce sont des boutons."]);
S(B,'suspendu-admin','Club suspendu, un responsable','suspendu-admin',suspendu,{admin:1},["Un seul bouton rouge : payer."]);
S(B,'suspendu-ferme','Club fermé par Petit Filet','suspendu-ferme',suspendu,{ferme:1},["On ne propose pas de payer : ça ne rouvrirait pas le club."]);
S(B,'incident','Une erreur est survenue','incident',incident,{},["La référence peut se copier, pour nous l'envoyer."]);
})();
