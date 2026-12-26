/* Paramètres, avec la partie du responsable (29), et Notifications, ouvertes par la cloche (30). */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
const CLUB='Étoile Sportive de Valbrume-Tilleuls';
let E={},attente=0,tb=0;
const nd=t=>t.replace(/club-house|Rendez-vous/g,m=>`<span style="white-space:nowrap">${m}</span>`);
/* un mot en bas avec un bouton : « Annuler », « Ouvrir ». Il s'en va tout seul */
const barre=(t,mot,fait,ms=6000)=>{clearTimeout(tb);$$('.pn-barre',stage()).forEach(n=>n.remove());const n=document.createElement('div');n.className='toast pn-barre';n.setAttribute('role','status');n.innerHTML=`<span>${t}</span><button data-f="barre" type="button">${mot}</button>`;stage().append(n);E.fait=fait;n.offsetWidth;n.classList.add('la');tb=setTimeout(()=>n.remove(),ms)};
PF.geste('barre',()=>{clearTimeout(tb);$$('.pn-barre',stage()).forEach(n=>n.remove());E.fait()});

/* ================= Paramètres ================= */
const L=(ic,nom,v,plus={})=>PF.ligne({ico:ic,nom,f:'ailleurs',v,...plus});
const parametres=()=>({titre:'Paramètres',retour:1,
 corps:`<section class="bloc bu pn-moi"><button class="ligne" data-f="ailleurs" data-v="ton profil" type="button">${PHOTO('Karim Benali','KB')}<span>Karim Benali<small>@karim.benali · ${E.admin?'Admin':'Utilisateur'}</small></span>${ico('suiv','va')}</button></section>`
 +PF.bulle('Mon compte',`<ul class="lignes">${PF.ligne({ico:'telephone',nom:'Installer l’appli sur mon téléphone',f:'installer'})}${L('notifications','Notifications','les réglages des notifications',{etat:E.coupees?'Coupées':'Activées'})}${PF.ligne({ico:'calendar_month',nom:'Synchroniser mon calendrier',f:'calendrier'})}${E.admin?'':L('groupe','Effectif','l’effectif')}${L('absence','Indisponibilité','tes indisponibilités',E.absent?{dit:'Du 8 au 14 janvier'}:{})}${L('hourglass','Liste d’attente','la liste d’attente')}</ul>`)
 +(E.admin?`<section class="bloc bu" aria-label="Club, admin"><div class="tete"><h3>Club</h3><span>Admin</span></div><ul class="lignes">${L('settings','Réglages du club','les réglages du club')}${L('maillot','Maillots','les maillots')}${L('groupe','Effectif','l’effectif')}${L('drapeau','Saison','la saison',{etat:'2026-2027'})}${L('journal','Ajouter des matchs passés','les matchs passés')}${L('stade','Équipes et stades','les équipes et les stades')}${L('facture','Abonnement','l’abonnement',{etat:'Actif'})}${L('licence','Licence','les licences')}</ul></section>`:'')
 +PF.bulle('Informations légales',`<ul class="lignes">${L('cadenas','Confidentialité','la politique de confidentialité')}${L('document','Conditions d’utilisation','les conditions')}${L('info','Mentions légales','les mentions légales')}</ul>`)
 +`<section class="bloc bu"><div class="pn-pied"><button class="noir" data-f="sortir" type="button">${ico('sortie')}Se déconnecter</button></div></section><p class="pn-version">${CLUB}<br>version 1.0</p>`});
PF.geste('sortir',()=>PF.question('Se déconnecter&nbsp;?','Tu devras te reconnecter pour accéder à l’application.','Se déconnecter',()=>PF.toast('L’écran Connexion s’ouvre, comme aujourd’hui.')));

/* installer l'appli : la même feuille, avec les mêmes trois gestes */
const GESTES={iphone:['Dans Safari, touche le bouton Partager, en bas de l’écran.','Fais défiler et choisis «&nbsp;Sur l’écran d’accueil&nbsp;», puis «&nbsp;Ajouter&nbsp;».'],android:['Dans Chrome, touche le menu à trois points, en haut à droite.','Choisis «&nbsp;Installer l’application&nbsp;» (ou «&nbsp;Ajouter à l’écran d’accueil&nbsp;»), puis confirme.']};
const pas=k=>[...GESTES[k],'Ouvre l’appli depuis sa nouvelle icône, puis accepte les notifications.'].map((t,i)=>`<li><i>${i+1}</i><p>${t}</p></li>`).join('');
const installer=()=>PF.ouvre(`<h2>Installer l’appli sur ton téléphone</h2>${PF.onglets([['iphone','iPhone'],['android','Android']],'iphone','tel','seg','Ton téléphone')}<ol class="pn-pas">${pas('iphone')}</ol><div class="choix un"><button class="rouge" data-f="non" type="button">J’ai compris</button></div>`,1);
PF.geste('installer',installer);
PF.geste('tel',b=>{PF.choisit(b);PF.mot('.pn-pas',pas(b.dataset.v),0)});

/* s'abonner au calendrier */
const cal=(nom,v,ic)=>`<li><button class="ligne" data-f="agenda" data-v="${v}" type="button"><span>${nom}</span>${ico(ic,'va')}</button></li>`;
const calendrier=()=>PF.ouvre(`<h2>S’abonner au calendrier</h2><ul class="lignes">${cal('Apple Calendrier','apple','suiv')}${cal('Google Agenda','google','copier')}${cal('Outlook','outlook','copier')}${cal('Copier le lien du calendrier','lien','copier')}<li><button class="ligne" data-f="change" type="button"><span>Changer mon lien<small>L’ancien lien ne marchera plus.</small></span></button></li></ul>`,1);
PF.geste('calendrier',calendrier);
PF.geste('agenda',b=>{PF.ferme();const page=()=>PF.toast('Ouvre la page d’abonnement, comme aujourd’hui.');({
 apple:()=>barre('Pas de «&nbsp;S’abonner&nbsp;» dans Calendrier&nbsp;? Ouvre la page d’abonnement.','Ouvrir',page,9000),
 google:()=>barre('Lien copié. Google Agenda s’ajoute depuis un navigateur.','Ouvrir',page,9000),
 outlook:()=>barre('Lien copié. Dans Outlook&nbsp;: Ajouter un calendrier, puis S’abonner à partir du web.','Outlook',()=>PF.toast('Ouvre Outlook, comme aujourd’hui.'),9000),
 lien:()=>PF.toast('Lien du calendrier copié.')})[b.dataset.v]()});
PF.geste('change',()=>PF.question('Changer le lien du calendrier&nbsp;?','L’ancien lien cessera de fonctionner. Il faudra t’abonner à nouveau dans ton agenda avec le nouveau lien.','Changer le lien',()=>{calendrier();PF.toast('Nouveau lien créé. L’ancien ne fonctionne plus.')}));

/* ================= Notifications ================= */
const TOUT=[
 {id:'dispo',ic:'calendar_month',t:'Disponibilité',d:'Es-tu disponible pour le match du 10&nbsp;janvier contre AS Montcornu à 10h00&nbsp;?',q:'Vendredi 8 janvier, 18h38',v:'le match',rep:1},
 {id:'compo',ic:'compo',t:'Les compositions sont en ligne',d:'Les compositions du match entre nous du 13&nbsp;janvier sont prêtes.',q:'Vendredi 8 janvier, 16h07',v:'la composition'},
 {id:'galette',ic:'annonce',t:'Galette du club',d:'Rendez-vous au club-house à 19h30.',q:'Vendredi 8 janvier, 15h57',neuf:1},
 {id:'fin',ic:'sifflet',t:'Fin du match',d:`${CLUB} <b>3&nbsp;–&nbsp;1</b> Racing Corvenoire.<br>Pense à voter pour l’Homme du match.`,q:'Dimanche 20 décembre, 15h44',v:'le vote'},
 {id:'convoque',ic:'valide',t:'Tu es convoqué',d:'Ta place est confirmée pour le match du 20&nbsp;décembre contre Racing Corvenoire.',q:'Samedi 19 décembre, 15h23',v:'le match'}];
const message=m=>{const h=`${ico(m.ic)}<span><strong>${m.t}</strong><span class="pn-t">${nd(m.d)}</span><small>${m.q}</small></span>`;
 return`<li data-cle="${m.id}">${E.menage?`<div class="ligne">${h}<button class="act" data-f="retire" data-v="${m.id}" type="button" aria-label="Supprimer : ${m.t}">${ico('poubelle')}</button></div>`:m.v?`<button class="ligne" data-f="ailleurs" data-v="${m.v}" type="button">${h}${ico('suiv','va')}</button>`:`<div class="ligne">${h}</div>`}`
 +(m.rep&&!E.menage?`<div class="pa">${[['oui','check','Présent'],['non','close','Absent']].map(([k,i,t])=>`<button class="p ${k}" data-f="repond" data-v="${k}" aria-pressed="${E.rep===k}" type="button">${ico(i)}<span>${t}</span></button>`).join('')}</div>`:'')+'</li>'};
const groupe=(t,l)=>l.length?PF.bulle(t,`<ul class="lignes pn-m">${l.map(message).join('')}</ul>`):'';
const notifications=()=>{
 const seule=(i,t,d,b='')=>({titre:'Notifications',retour:1,centre:1,corps:`<section class="bloc seule" role="status">${i}<h2 class="cx-t">${t}</h2>${d?`<p>${d}</p>`:''}${b}</section>`});
 if(E.panne===2)return seule('<i class="cx-tour"></i>','Un instant…','');
 if(E.panne)return seule(ico('sans_reseau'),'Historique indisponible','Le serveur met trop de temps à répondre. Réessaie.','<button class="noir" data-f="reessaie" type="button">Réessayer</button>');
 if(!E.liste.length)return seule(ico('notifications'),'Aucune notification pour l’instant','Les notifications du club arriveront ici.');
 return{titre:'Notifications',retour:E.menage?()=>{E.menage=0;PF.redessine()}:1,actions:E.menage?[]:[{f:'menage',nom:'Supprimer des notifications',ico:'poubelle'}],
  corps:groupe('Nouvelles',E.liste.filter(m=>m.neuf))+groupe('Déjà lues',E.liste.filter(m=>!m.neuf)),
  bas:E.menage?'<div class="gr2"><button class="noir" data-f="vide" type="button">Effacer toutes</button><button class="rouge" data-f="termine" type="button">Terminé</button></div>':''}};
PF.geste('repond',b=>{E.rep=b.dataset.v;$$('.p',b.parentNode).forEach(n=>n.setAttribute('aria-pressed',n===b));PF.toast(E.rep==='oui'?'Tu es noté présent.':'Tu es noté absent.')});
PF.geste('menage',()=>{E.menage=1;PF.redessine()});
PF.geste('termine',()=>{E.menage=0;PF.redessine()});
PF.geste('retire',b=>{const av=E.liste;E.liste=av.filter(m=>m.id!==b.dataset.v);if(!E.liste.length)E.menage=0;PF.redessine();barre('Notification supprimée','Annuler',()=>{E.liste=av;E.menage=1;PF.redessine()})});
PF.geste('vide',()=>PF.question('Effacer toutes les notifications&nbsp;?','Elles seront supprimées définitivement, sur tous tes appareils.','Tout effacer',()=>{E.liste=[];E.menage=0;PF.redessine()}));
PF.geste('reessaie',()=>{E.panne=2;PF.redessine();clearTimeout(attente);attente=setTimeout(()=>{E.panne=0;PF.redessine()},1000)});

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){clearTimeout(attente);clearTimeout(tb);E={liste:TOUT,rep:'',...plus}}});
const A='Paramètres',B='Notifications',ouvre=(e,f)=>()=>({...e(),apres(){if(!E.vu){E.vu=1;f()}}});
S(A,'parametres','Un joueur','parametres',parametres,{absent:1},["Les mêmes lignes, dans le même ordre. Chacune a son icône.","On voit sans ouvrir si les notifications sont activées, et la période d'indisponibilité en cours.","« Se déconnecter » n'est plus rouge : ce n'est ni une erreur, ni l'action de la page. La question d'avant reste."]);
S(A,'parametres-admin','Un responsable','parametres-admin',parametres,{admin:1},["Le menu admin est la bulle « Club ». Son titre se lit enfin.","La saison en cours et l'état de l'abonnement se voient sans ouvrir."]);
S(A,'parametres-coupees','Notifications coupées','parametres',parametres,{coupees:1},["Le mot « Coupées » suffit : pas d'alerte, c'est peut-être un choix."]);
S(A,'installer','Installer l’appli','installer',ouvre(parametres,installer),{},["Les trois mêmes gestes, pour iPhone ou Android."]);
S(A,'calendrier','S’abonner au calendrier','calendrier-feuille',ouvre(parametres,calendrier),{},["Une flèche ouvre l'agenda. Deux feuilles superposées : le lien est copié."]);
S(B,'notifications','Les messages','notifications',notifications,{},["Un message qu'on n'a pas lu est rangé sous « Nouvelles », sans rouge.","« Es-tu disponible ? » : on répond ici, sans quitter la page.","La corbeille en haut fait apparaître celles de chaque ligne, et « Effacer toutes ». Le reste du temps, rien ne gêne.","Le score ne se coupe plus en deux, et les dates sont en entier."]);
S(B,'notifications-menage','Faire le ménage','notifications',notifications,{menage:1},["Supprime une ligne : elle s'en va, les autres glissent, et « Annuler » la remet.","« Effacer toutes » pose la question avant."]);
S(B,'notifications-vide','Aucune notification','notifications-vide',notifications,{liste:[]},["Les mots d'aujourd'hui."]);
S(B,'notifications-panne','Panne','notifications-panne',notifications,{panne:1},["Touche « Réessayer »."]);
})();
