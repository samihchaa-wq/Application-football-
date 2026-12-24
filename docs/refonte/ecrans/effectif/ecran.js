/* Effectif : la liste vue par un joueur, les membres et les demandes vus par un responsable, la fiche d'un membre, la liste d'attente, les invités, et l'attente de validation. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage'),NB='&nbsp;';
let E={},attente=0;
const s=(n,mot)=>`${n} ${mot}${n>1?'s':''}`;
const ini=n=>n.split(/[ -]/).map(x=>x[0]).join('').slice(0,2).toUpperCase();
const tete=n=>PHOTO(n,ini(n));
const pour=t=>t.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
const seule=(i,t,d,b='')=>`<section class="bloc seule" role="status">${i}<h2 class="ef-v">${t}</h2>${d?`<p>${d}</p>`:''}${b}</section>`;
const patiente=(b,mot,puis)=>{b.disabled=true;b.innerHTML=`<i class="attend"></i>${mot}`;clearTimeout(attente);attente=setTimeout(puis,900)};
const feuille=(titre,texte,h,pied)=>PF.ouvre(`<h2>${titre}</h2>${texte?`<p>${texte}</p>`:''}${h}${pied}`,1);
const pied=(f,mot,non='Annuler')=>`<div class="choix"><button class="noir" data-f="non" type="button">${non}</button><button class="rouge" data-f="${f}" type="button">${mot}</button></div>`;
const inter=(f,v,nom,dit,oui)=>`<button class="gard" role="switch" data-f="${f}" data-v="${v}" aria-checked="${!!oui}" type="button"><span>${nom}${dit&&`<small>${dit}</small>`}</span><i></i></button>`;
PF.geste('bascule',b=>b.setAttribute('aria-checked',b.getAttribute('aria-checked')!=='true'));
const mis=v=>$(`.boite [data-v=${v}]`,stage()).getAttribute('aria-checked')==='true';
const role=p=>[p.gardien&&'Gardien',p.coach&&'Coach',p.admin&&'Admin'].filter(Boolean);
const cherche=(q)=>`<label class="ef-ch">${ico('chercher')}<input type="search" data-q placeholder="${q}" aria-label="${q}" autocomplete="off" spellcheck="false" enterkeyhint="search"></label>`;
/* la recherche cache les lignes, sans redessiner : le clavier reste ouvert */
addEventListener('input',e=>{if(!e.target.matches||!e.target.matches('[data-q]'))return;const q=pour(e.target.value.trim());let n=0;
 $$('[data-nom]',stage()).forEach(l=>{const la=pour(l.dataset.nom).includes(q);l.hidden=!la;n+=la});
 $$('.fc .bu',stage()).forEach(b=>{const l=$$('[data-nom]',b);if(l.length)b.hidden=!l.some(x=>!x.hidden)});const r=$('.ef-rien',stage());if(r)r.hidden=!!n});
const rien='<p class="bloc bu ef-rien" role="status" hidden>Aucun joueur à ce nom.</p>';

/* ================= la liste, vue par un joueur ================= */
const NOMS=['Adam','Aurélien','Baptiste','Corentin','Driss','Franck','Gaël','Hugo','Karim','Margaux','Pierre-Emmanuel','Rayan','Samba','Théo','Thomas Pe.','Thomas Ra.','Tiago','Yanis'];
const MOI='Corentin';
const joueurs=()=>NOMS.map(n=>({n,gardien:n==='Yanis',coach:n==='Franck',tel:n===MOI?'06 00 00 00 12':''}));
const effectif=()=>({titre:'Effectif',retour:1,centre:!E.l.length,corps:E.panne===2?seule('<i class="attend"></i>','Un instant…',''):E.panne?seule(ico('sans_reseau'),'Chargement impossible','L’effectif n’a pas pu s’ouvrir. Réessaie.','<button class="noir" data-f="reessaie" type="button">Réessayer</button>')
 :!E.l.length?seule(ico('groupe'),'Effectif vide','Les joueurs apparaîtront ici dès qu’un responsable aura validé leur compte.')
 :cherche('Chercher un joueur')+PF.bulle(s(E.l.length,'joueur'),`<ul class="lignes">${E.l.map(p=>`<li data-nom="${p.n}"><div class="ef-l">${tete(p.n)}<span>${p.n}${role(p).length?`<small>${role(p).join(' · ')}</small>`:''}${p.tel?`<small>${p.tel}, visible par toi et les responsables</small>`:''}</span></div></li>`).join('')}</ul>`)+rien});
PF.geste('reessaie',()=>{E.panne=2;PF.redessine();clearTimeout(attente);attente=setTimeout(()=>{E.panne=0;if(!E.l.length)E.l=joueurs();PF.redessine()},900)});

/* ================= les membres, vus par un responsable ================= */
const TEL={Adam:'06 00 00 00 02',Baptiste:'06 00 00 00 03',Karim:'06 00 00 00 01',Corentin:'06 00 00 00 12'};
const VENIR=()=>[{id:'l',n:'Lucas Perrin',u:'lucas.perrin'},{id:'m',n:'Mathis Roy',u:'mathis.roy'}];
const MEMBRES=()=>NOMS.map(n=>({n,u:pour(n).replace(/[^a-z]/g,''),dans:1,gardien:n==='Yanis',coach:n==='Franck',admin:n==='Karim'||n==='Franck',tel:TEL[n]||'',sans:n==='Samba',moi:n==='Franck',hist:n==='Baptiste'?'Baptiste, 41 matchs, 6 buts':''}));
const dit=p=>[...role(p),p.sans&&'Aucun compte lié',p.archive&&'Compte archivé',p.neuf&&'Première connexion en attente'].filter(Boolean).join(' · ');
const membre1=p=>`<li data-cle="${p.n}" data-nom="${p.n}"><button class="ef-l" data-f="membre" data-v="${p.n}" type="button">${tete(p.n)}<span>${p.n}${dit(p)?`<small>${dit(p)}</small>`:''}</span>${ico('suiv','va')}</button></li>`;
const bul=(t,l)=>l.length?PF.bulle(t,`<ul class="lignes">${l.map(membre1).join('')}</ul>`):'';
const membres=()=>{const v=E.l;return{titre:'Effectif',retour:1,corps:`<div class="gr2 ef-h"><button class="noir" data-f="neuf" type="button">Ajouter un joueur sans compte</button><button class="noir" data-f="lien" type="button">Lien d’inscription</button></div>`
 +PF.onglets([['v','Validés'],['a','En attente'+(E.a.length?` (${E.a.length})`:'')]],E.o,'onglet','og','Les comptes')
 +(E.o==='a'?(E.a.length?E.a.map(p=>`<section class="bloc bu or" data-cle="${p.id}" aria-label="${p.n}"><div class="dans"><h3 class="ef-n">${p.n}</h3><p>Identifiant : ${p.u}</p><div class="ef-b"><button class="rouge" data-f="valide" data-v="${p.id}" type="button">Valider ce compte</button><button class="noir" data-f="refuse" data-v="${p.id}" type="button">Refuser et supprimer</button></div></div></section>`).join(''):seule(ico('valide'),'Aucun compte en attente','Envoie le lien d’inscription à tes joueurs : leurs demandes arriveront ici.'))
 :v.length>1||!E.neufClub?cherche('Chercher un joueur')+bul(s(v.filter(p=>p.dans&&!p.sans).length,'joueur'),v.filter(p=>p.dans&&!p.sans))+bul('Dans l’effectif, sans compte',v.filter(p=>p.dans&&p.sans))+bul('Hors de l’effectif',v.filter(p=>!p.dans))+rien
 :bul('1 joueur',v)+seule(ico('groupe'),'Tu es seul pour l’instant','Envoie le lien d’inscription à tes joueurs.'))}};
PF.geste('onglet',b=>{if(E.o===b.dataset.v)return;E.o=b.dataset.v;PF.redessine()});
PF.geste('lien',()=>PF.toast('Lien d’inscription copié. Partage-le sur WhatsApp.'));
/* ajouter à la main */
PF.geste('neuf',()=>{feuille('Ajouter un joueur sans compte','Pour un joueur qui n’utilise pas l’appli.',PF.champ({id:'prenom',nom:'Prénom',remplir:'off'})+inter('bascule','gardien','Gardien','',0)+inter('bascule','coach','Coach','Reste hors de la composition et de la liste d’attente.',0),pied('neufOk','Ajouter le joueur'))});
const doublon=(n,sauf)=>E.l.some(p=>p!==sauf&&pour(p.n)===pour(n));
const nomFaux=(n,sauf)=>!n?'Le prénom est obligatoire.':doublon(n,sauf)?`Un joueur « ${n} » existe déjà. Ajoute une initiale, par exemple « ${n} B. ».`:'';
PF.geste('neufOk',()=>{const n=PF.net(PF.valeur('prenom')),f=nomFaux(n);PF.faute('prenom',f);if(f)return;E.l.push({n,dans:1,sans:1,gardien:mis('gardien'),coach:mis('coach'),tel:''});E.l.sort((a,b)=>a.n.localeCompare(b.n));E.o='v';PF.ferme();PF.redessine();PF.toast(`${n} ajouté à l’effectif.`)});
/* valider, refuser */
PF.geste('valide',b=>{const p=E.p=E.a.find(x=>x.id===b.dataset.v),l=E.l.filter(x=>x.sans);
 feuille(`Valider ${p.n}${NB}?`,l.length?'Ce membre rejoint l’effectif de la saison. Si tu l’avais déjà ajouté à la main, choisis-le ici pour ne pas l’avoir deux fois.':'Ce membre rejoint l’effectif de la saison.',l.length?`<div class="ef-choix" role="radiogroup" aria-label="Déjà dans l’effectif">${[['','Nouveau joueur',''],...l.map(x=>[x.n,x.n,'Déjà dans l’effectif, sans compte'])].map(([v,n,d])=>`<button class="coche" role="radio" data-f="fiche" data-v="${v}" aria-checked="${!v}" type="button"><i>${ico('check')}</i><span>${n}${d&&`<small>${d}</small>`}</span></button>`).join('')}</div>`:'',pied('valideOk','Valider ce compte'))});
PF.geste('fiche',b=>$$('.coche',b.parentNode).forEach(n=>n.setAttribute('aria-checked',n===b)));
PF.geste('valideOk',b=>{const c=$('.boite .coche[aria-checked=true]',stage()),v=c&&c.dataset.v,p=E.p;patiente(b,'Validation…',()=>{E.a=E.a.filter(x=>x!==p);const x=v&&E.l.find(y=>y.n===v);if(x){delete x.sans;x.u=p.u}else{E.l.push({n:p.n.split(' ')[0],u:p.u,dans:1,tel:''});E.l.sort((a,b)=>a.n.localeCompare(b.n))}if(!E.a.length)E.o='v';PF.ferme();PF.redessine();PF.toast(x?`${p.n} est validé et relié à ${x.n}.`:`${p.n} peut maintenant se connecter.`)})});
PF.geste('refuse',b=>{const p=E.a.find(x=>x.id===b.dataset.v);PF.question(`Refuser ${p.n}${NB}?`,'Son compte sera supprimé définitivement.','Refuser et supprimer',()=>{E.a=E.a.filter(x=>x!==p);PF.redessine();PF.toast('Compte supprimé.')})});

/* ================= un membre ================= */
const L=(f,nom,etat='',d='')=>PF.ligne({nom,dit:d,etat,f});
const membre=()=>{const p=E.p;return{titre:p.n,retour:()=>PF.page(membres,-1),corps:`<section class="bloc bu"><div class="dans ef-t">${tete(p.n)}<div><h2 class="ef-n">${p.n}</h2><p>${p.sans?'Aucun compte lié':`Identifiant : ${p.u}`}</p>${p.archive||p.neuf?`<p>${p.archive?'Compte archivé':'Première connexion en attente'}</p>`:''}</div></div>${p.tel?`<div class="dans" style="padding-top:0"><button class="noir" data-f="appel" type="button">${ico('appeler')}Appeler</button></div>`:''}</section>`
 +PF.bulle('Rôle',`<div class="gr2 ef-r">${[['dans','Effectif'],p.sans?0:['admin','Admin'],['gardien','Gardien'],['coach','Coach']].filter(Boolean).map(([k,n])=>`<button class="noir" data-f="role" data-v="${k}" aria-pressed="${!!p[k]}"${k==='admin'&&p.moi?' disabled':''} type="button">${n}</button>`).join('')}</div>`)
 +PF.bulle('Informations',`<ul class="lignes">${L('prenom','Prénom',p.n)}${L('photo','Photo')}${p.sans?'':L('tel','Téléphone',p.tel||'Aucun numéro')}${p.moi||p.sans?'':L('hist','Historique du club',p.hist?p.hist.split(',')[0]:'Aucun')}</ul>`)
 +(p.moi?'':PF.bulle(p.sans?'Fiche':'Compte',`<ul class="lignes">${p.sans?L('relier','Relier à un compte'):p.archive?L('reactive','Réactiver le compte'):L('passe','Réinitialiser le mot de passe')+L('archive','Archiver le compte')}${L('supprime',p.sans?'Supprimer le joueur':'Supprimer le compte')}</ul>`))}};
PF.geste('membre',b=>{E.p=E.l.find(p=>p.n===b.dataset.v);PF.page(membre,1)});
PF.geste('appel',()=>PF.toast(`Appelle ${E.p.n}, comme aujourd’hui.`));
PF.geste('role',b=>{const p=E.p,k=b.dataset.v,met=()=>{p[k]=!p[k];if(p[k]&&k==='gardien')p.coach=0;if(p[k]&&k==='coach')p.gardien=0;if(k==='dans'&&!p.dans)p.gardien=p.coach=0;$$('[data-f=role]',stage()).forEach(n=>n.setAttribute('aria-pressed',!!p[n.dataset.v]))};
 if(k==='admin')return p.admin?PF.question('Retirer les droits d’administrateur'+NB+'?',`${p.n} ne pourra plus gérer le club.`,'Retirer les droits',met):PF.question('Donner les droits d’administrateur'+NB+'?',`${p.n} pourra modifier les réglages, les matchs et les comptes du club.`,'Donner les droits',met);
 if(k==='dans'&&p.dans)return PF.question(`Retirer ${p.n} de l’effectif${NB}?`,`${p.n} ne fera plus partie de l’effectif de la saison. ${p.sans?'Ses':'Son compte, ses'} statistiques et son historique sont conservés.`,'Retirer de l’effectif',met);
 met()});
PF.geste('prenom',()=>feuille('Prénom','',PF.champ({id:'prenom',nom:'Le nom affiché dans l’appli',valeur:E.p.n}),pied('prenomOk','Enregistrer')));
PF.geste('prenomOk',()=>{const n=PF.net(PF.valeur('prenom')),f=nomFaux(n,E.p);PF.faute('prenom',f);if(f)return;E.p.n=n;PF.ferme();PF.redessine();PF.toast('Prénom enregistré.')});
PF.geste('photo',()=>PF.ouvre(`<h2>Photo de ${E.p.n}</h2><div class="ef-f"><button class="rouge" data-f="image" type="button">${ico('photo')}Insérer une image</button><button class="noir" data-f="non" type="button">Annuler</button></div>`,1));
PF.geste('image',()=>{PF.ferme();PF.toast('Ouvre les photos du téléphone, comme aujourd’hui.')});
PF.geste('tel',()=>feuille(`Téléphone de ${E.p.n}`,'Visible seulement par ce membre et par les administrateurs du club.',PF.champ({id:'tel',nom:'Numéro',type:'tel',valeur:E.p.tel,clavier:'tel'}),pied('telOk','Enregistrer')));
PF.geste('telOk',()=>{const v=PF.net(PF.valeur('tel')),f=v&&!/^\+?[0-9 ]{6,20}$/.test(v)?'Numéro invalide : chiffres, espaces et « + » uniquement.':'';PF.faute('tel',f);if(f)return;E.p.tel=v;PF.ferme();PF.redessine();PF.toast(v?'Numéro enregistré.':'Numéro effacé.')});
const choisis=(titre,texte,l,v,f)=>PF.ouvre(`<h2>${titre}</h2>${texte?`<p>${texte}</p>`:''}<div class="ef-choix" role="radiogroup">${l.map(([k,n,d])=>`<button class="coche" role="radio" data-f="${f}" data-v="${k}" aria-checked="${k===v}" type="button"><i>${ico('check')}</i><span>${n}${d?`<small>${d}</small>`:''}</span></button>`).join('')}</div><div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`,1);
const pris=(b,fait)=>{PF.gestes.fiche(b);setTimeout(()=>{PF.ferme();fait();PF.redessine()},PF.still?0:220)};
PF.geste('hist',()=>choisis('Historique du club',`Relie ${E.p.n} aux matchs joués avant son inscription.`,[['','Aucun',''],['Baptiste, 41 matchs, 6 buts','Baptiste','41 matchs, 6 buts'],['Karim B., 63 matchs, 28 buts','Karim B.','63 matchs, 28 buts'],['Rayan, 12 matchs, 1 but','Rayan','12 matchs, 1 but']],E.p.hist,'histOk'));
PF.geste('histOk',b=>pris(b,()=>{E.p.hist=b.dataset.v;PF.toast(b.dataset.v?'Historique relié.':'Historique détaché.')}));
PF.geste('relier',()=>choisis('Relier à un compte',`Choisis le compte de ${E.p.n}.`,E.a.length?E.a.map(p=>[p.id,p.n,'Identifiant : '+p.u]):[['','Aucun compte à relier','']],E.a.length?null:'','relierOk'));
PF.geste('relierOk',b=>pris(b,()=>{const a=E.a.find(x=>x.id===b.dataset.v);if(!a)return;E.a=E.a.filter(x=>x!==a);delete E.p.sans;E.p.u=a.u;PF.toast(`${E.p.n} est relié à ${a.n}.`)}));
PF.geste('passe',()=>PF.question('Réinitialiser le mot de passe'+NB+'?',`Un lien à usage unique sera créé pour ${E.p.n}. Il expire au bout d’une heure.`,'Créer le lien',()=>PF.ouvre(`<h2>Lien créé</h2><p>Envoie-le à ${E.p.n}. Il expire au bout d’une heure et ne sert qu’une fois.</p><div class="choix"><button class="noir" data-f="non" type="button">Fermer</button><button class="rouge" data-f="copie" type="button">Copier le lien</button></div>`)));
PF.geste('copie',()=>{PF.ferme();PF.toast('Lien copié.')});
PF.geste('archive',()=>PF.question('Archiver ce compte'+NB+'?',`${E.p.n} ne pourra plus se connecter. Ses données seront conservées.`,'Archiver le compte',()=>{E.p.archive=1;PF.redessine();PF.toast('Compte archivé.')}));
PF.geste('reactive',()=>{E.p.archive=0;PF.redessine();PF.toast('Compte réactivé.')});
PF.geste('supprime',()=>{const p=E.p,ok=()=>{E.l=E.l.filter(x=>x!==p);PF.page(membres,-1);PF.toast(p.sans?'Joueur supprimé.':'Compte supprimé.')};
 p.sans?PF.question(`Supprimer ${p.n}${NB}?`,'Impossible s’il a déjà des matchs ou des statistiques : retire-le alors de l’effectif, rien n’est perdu.','Supprimer le joueur',ok)
 :PF.question('Supprimer ce compte'+NB+'?',`${p.n} perd son compte et quitte l’effectif, définitivement. Ses matchs et ses statistiques restent, sous le nom « Ancien joueur ». Pour bloquer seulement la connexion, archive le compte.`,'Supprimer le compte',ok)});

/* ================= la liste d'attente : celui qui a le moins attendu passe devant ================= */
const FILE=()=>[['Théo',14,0],['Driss',19,0],['Margaux',25,0],['Samba',null,0],['Pierre-Emmanuel',21,1],['Hugo',24,1],['Karim',27,2],['Baptiste',18,3]].map(([n,p,f])=>({n,p,f}));
const trie=()=>E.f.sort((a,b)=>a.f-b.f||(a.p===null)-(b.p===null)||a.p-b.p);
const file=()=>{const l=trie();return{titre:'Liste d’attente',retour:1,centre:!l.length,corps:!l.length?seule(ico('groupe'),'Aucun joueur dans la saison',E.admin?'Ajoute des joueurs à l’effectif pour construire l’ordre de la liste d’attente.':'La liste apparaîtra dès que l’effectif sera prêt.')
 :`<p class="ef-dit">S’il y a trop de présents, les premiers de la liste attendent. Coach : Franck.</p><section class="bloc bu" aria-label="Liste d’attente"><div class="ef-e"><span>Joueur</span><span>Fois en attente cette saison</span></div><ul class="lignes ef-w">${l.map((p,i)=>`<li data-cle="${p.n}"><div class="ef-l"><span class="ef-rg">${i+1}</span>${tete(p.n)}<span>${p.n}<small>${p.p===null?'Pas là la saison passée':s(p.p,'présence')+' la saison passée'}</small></span>${E.admin?`<div class="ef-pas" role="group" aria-label="Fois en attente, ${p.n}"><button data-f="pas" data-v="${p.n}" data-s="-1" aria-label="Moins"${p.f?'':' disabled'} type="button">${ico('moins')}</button><output>${p.f}</output><button data-f="pas" data-v="${p.n}" data-s="1" aria-label="Plus" type="button">${ico('plus')}</button></div>`:`<b class="ef-n1">${p.f}</b>`}</div></li>`).join('')}</ul></section>`}};
let glisse=0;
PF.geste('pas',b=>{const p=E.f.find(x=>x.n===b.dataset.v),d=+b.dataset.s;p.f=Math.max(0,p.f+d);const g=b.parentNode;PF.mot($('output',g),String(p.f),d);$('button',g).disabled=!p.f;
 /* on laisse finir les touches avant de reclasser : le bouton ne part pas sous le doigt */
 clearTimeout(glisse);glisse=setTimeout(()=>{if(E.ecran===file&&$('.ef-w',stage()))PF.redessine()},700)});

/* ================= les invités ================= */
const MATCHS=[['5','AS Montcornu','10 janvier, 10h00'],['7','Olympique de Saint-Aubin-les-Tilleuls','17 janvier, 10h00'],['9','Racing Corvenoire','7 février, 10h00']];
const G=()=>[{n:'Léo Martel',la:1,etat:'À placer dans la composition'},{n:'Sacha Morin',g:1},{n:'Enzo Vidal'},{n:'Noé Castel',arch:1}];
const invites=()=>{const m=MATCHS.find(x=>x[0]===E.m),la=E.g.filter(g=>g.la),cat=E.g.filter(g=>!g.arch||E.arch);
 if(E.m===null)return{titre:'Invités',retour:1,menu:'calendrier',centre:1,corps:seule(ico('calendar_month'),'Aucun match à venir','Crée un match pour y ajouter un invité.')};
 return{titre:'Invités',retour:1,menu:'calendrier',corps:`<section class="bloc bu match"><button class="ligne ef-q" data-f="match" type="button"><span>${m[1]}<small>${m[2]}</small></span>${ico('suiv','va')}</button></section>`
 +PF.bulle('Invités du match',`${la.length?`<ul class="lignes">${la.map(g=>`<li data-cle="m${g.n}"><div class="ef-l">${tete(g.n)}<span>${g.n}<small>${g.etat}</small></span><button class="noir" data-f="retire" data-v="${g.n}" type="button">Retirer</button></div></li>`).join('')}</ul>`:'<p class="dans">Aucun invité ajouté à ce match.</p>'}<div class="dans" style="padding-top:${la.length?4:0}px"><button class="noir" data-f="ailleurs" data-v="la composition" type="button">Ouvrir la composition</button></div>`,'vert')
 +PF.bulle('Déjà venus',`${cat.length?`<ul class="lignes">${cat.map(g=>`<li data-cle="c${g.n}"><div class="ef-l">${tete(g.n)}<span>${g.n}${g.g||g.arch?`<small>${[g.g&&'Gardien',g.arch&&'Archivé'].filter(Boolean).join(' · ')}</small>`:''}</span>${g.arch?`<button class="noir" data-f="restaure" data-v="${g.n}" type="button">Restaurer</button>`:g.la?'':`<button class="noir" data-f="ajoute" data-v="${g.n}" type="button">Ajouter</button>`}${g.arch?'':`<button class="rond" data-f="plus" data-v="${g.n}" aria-label="Options de ${g.n}" type="button">${ico('plus_de')}</button>`}</div></li>`).join('')}</ul>`:'<p class="dans">Aucun invité pour l’instant.</p>'}${E.g.some(g=>g.arch)?inter('voirArch','arch','Montrer les invités archivés','',E.arch):''}`),
 bas:'<button class="rouge" data-f="cree" type="button">Créer un invité</button>'}};
const G1=b=>E.g.find(g=>g.n===b.dataset.v);
PF.geste('voirArch',()=>{E.arch=!E.arch;PF.redessine()});
PF.geste('match',()=>choisis('Quel match'+NB+'?','',MATCHS,E.m,'matchOk'));
PF.geste('matchOk',b=>pris(b,()=>{if(E.m!==b.dataset.v){E.m=b.dataset.v;E.g.forEach(g=>g.la=0)}}));
PF.geste('ajoute',b=>{const g=G1(b);g.la=1;g.etat='À placer dans la composition';PF.redessine();PF.toast(`${g.n} ajouté au match.`)});
PF.geste('retire',b=>{const g=G1(b);PF.question('Retirer cet invité du match'+NB+'?',`${g.n} quitte la composition en cours. Celles déjà publiées ne changent pas.`,'Retirer du match',()=>{g.la=0;PF.redessine();PF.toast(`${g.n} retiré du match.`)})});
PF.geste('plus',b=>{const g=E.x=G1(b);PF.ouvre(`<h2>${g.n}</h2><div class="ef-f"><button class="noir" data-f="image" type="button">${ico('photo')}Changer la photo</button><button class="noir" data-f="arch" type="button">Archiver</button><button class="noir" data-f="non" type="button">Fermer</button></div>`,1)});
PF.geste('arch',()=>{E.x.arch=1;PF.ferme();PF.redessine();PF.toast(`${E.x.n} archivé.`)});
PF.geste('restaure',b=>{const g=G1(b);g.arch=0;PF.redessine();PF.toast(`${g.n} restauré.`)});
PF.geste('cree',()=>feuille('Créer un invité','',PF.champ({id:'pre',nom:'Prénom'})+PF.champ({id:'nomf',nom:'Nom, facultatif'})+inter('bascule','gardien','Gardien','',0),pied('creeOk','Créer et ajouter')));
PF.geste('creeOk',()=>{const n=PF.net(PF.valeur('pre'));PF.faute('pre',n?'':'Le prénom est obligatoire.');if(!n)return;const t=[n,PF.net(PF.valeur('nomf'))].filter(Boolean).join(' ');E.g.unshift({n:t,la:1,g:mis('gardien'),etat:'À placer dans la composition'});PF.ferme();PF.redessine();PF.toast(`${t} ajouté au match.`)});

/* ================= le compte pas encore validé ================= */
const attend=()=>({titre:'',menu:null,centre:1,corps:seule(ico('hourglass'),'Compte en attente de validation','Un responsable doit encore accepter ton inscription.'),bas:'<div class="ef-b" style="margin:0"><button class="rouge" data-f="verifie" type="button">Vérifier maintenant</button><button class="noir" data-f="sort" type="button">Se déconnecter</button></div>'});
PF.geste('verifie',b=>patiente(b,'Vérification…',()=>{PF.redessine();PF.toast('Pas encore validé. Relance un responsable si ça tarde.')}));
PF.geste('sort',()=>PF.question('Se déconnecter'+NB+'?','','Se déconnecter',()=>PF.toast('L’écran Connexion s’ouvre, comme aujourd’hui.')));

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){clearTimeout(attente);clearTimeout(glisse);const x=typeof plus==='function'?plus():plus;E={l:MEMBRES(),a:VENIR(),o:'v',f:FILE(),g:G(),m:'5',ecran,...x}}});
const qui=n=>()=>{const l=MEMBRES();return{l,p:l.find(p=>p.n===n)}};
const J='Un joueur',R='Un responsable',W='Liste d’attente',I='Invités';
S(J,'effectif','Effectif','effectif',effectif,()=>({l:joueurs()}),['Le nombre de joueurs et une recherche : pratique à trente.','Deux joueurs du même prénom ne se confondent plus.']);
S(J,'effectif-vide','Effectif vide','effectif',effectif,{l:[]},[]);
S(J,'effectif-panne','Pas de réseau','effectif',effectif,{l:[],panne:1},[]);
S(J,'attente-compte','Compte en attente','compte-attente',attend,{},['Les mots d’aujourd’hui.']);
S(R,'demandes','Deux comptes à valider','membres-attente',membres,{o:'a'},['L’onglet « En attente » s’ouvre tout seul quand quelqu’un attend.']);
S(R,'membres','Les membres','membres',membres,{},['Toucher un joueur ouvre sa page, au lieu de déplier un long tiroir.','Une recherche, et le rôle sous chaque nom.']);
S(R,'membre','Un membre','membre',membre,qui('Baptiste'),['Tout ce qui le concerne tient sur une page.','Un bouton rouge partout attirait l’œil pour rien : il n’en reste que pour ses rôles.']);
S(R,'membre-sans','Un joueur sans compte','membres',membre,qui('Samba'),['La même page que les autres.']);
S(R,'membre-moi','Ma propre page','membre',membre,qui('Franck'),['Impossible de te retirer tes propres droits ou de supprimer ton compte, comme aujourd’hui.']);
S(R,'membres-seul','Club tout neuf','membres',membres,()=>({l:MEMBRES().filter(p=>p.moi),a:[],neufClub:1}),[]);
S(W,'file','Vue par un joueur','attente',file,{},['Les noms ne sont plus coupés.','Une phrase dit à quoi sert l’ordre.']);
S(W,'file-admin','Vue par un responsable','attente-admin',file,{admin:1},['Quand le nombre change, le joueur glisse à sa nouvelle place.']);
S(W,'file-vide','Liste vide','attente-admin',file,{admin:1,f:[]},[]);
S(I,'invites','Un invité au match','invites',invites,{},['« Ajouter » est écrit : ce n’était qu’un petit rond.','« Catalogue réutilisable » devient « Déjà venus ».']);
S(I,'invites-aucun','Aucun invité','invites',invites,()=>({g:G().map(g=>({...g,la:0}))}),[]);
S(I,'invites-sans-match','Aucun match à venir','invites',invites,{m:null},[]);
})();
