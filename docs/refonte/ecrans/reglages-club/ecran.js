/* Réglages du club (14) : les 13 réglages gardés sur 70 (voir decisions.md), tous visibles, plus ce qui n'est pas un réglage : coordonnées, terrain, badges, invitation. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={};
const s=(n,mot)=>`${n} ${mot}${n>1?'s':''}`;
/* ================= les nombres : la valeur, ses bornes d'aujourd'hui, et la phrase qui l'explique ================= */
const HEURES=[6,12,24,48,72,96,120,144,168],duree=h=>h<48?s(h,'heure'):s(h/24,'jour');
const NB={
 places:{nom:'Convoqués par défaut',dit:v=>`${s(v,'joueur')} par match. Se change aussi pour un seul match.`,va:(v,d)=>v+d,min:1,max:30},
 jours:{nom:'Ouverture avant le match',dit:v=>`Les réponses ouvrent ${s(v,'jour')} avant, à midi.`,va:(v,d)=>v+d,min:1,max:21},
 minutes:{nom:'Durée d’un match',dit:v=>`${v} minutes, soit deux mi-temps de ${String(v/2).replace('.',',')}. Se change aussi pour un seul match.`,va:(v,d)=>v+5*d,min:20,max:120},
 vote:{nom:'Durée du vote',dit:v=>`Le vote se ferme ${duree(v)} après le résultat.`,montre:v=>v<48?v+'h':v/24+'j',va:(v,d)=>HEURES[HEURES.indexOf(v)+d],min:6,max:168}};
const nb=k=>{const n=NB[k],v=E[k];return`<li data-cle="${k}"><div class="rc-ligne"><span>${n.nom}<small data-dit="${k}">${n.dit(v)}</small></span><div class="rc-pas" role="group" aria-label="${n.nom}"><button data-f="pas" data-v="${k}" data-s="-1" aria-label="Moins"${v<=n.min?' disabled':''} type="button">${ico('moins')}</button><output>${n.montre?n.montre(v):v}</output><button data-f="pas" data-v="${k}" data-s="1" aria-label="Plus"${v>=n.max?' disabled':''} type="button">${ico('plus')}</button></div></div></li>`};
PF.geste('pas',b=>{const k=b.dataset.v,n=NB[k],d=+b.dataset.s,v=E[k]=n.va(E[k],d),g=b.parentNode;PF.mot($('output',g),String(n.montre?n.montre(v):v),d);$(`[data-dit=${k}]`,stage()).textContent=n.dit(v);const[m,p]=$$('button',g);m.disabled=v<=n.min;p.disabled=v>=n.max});
/* ================= les oui ou non ================= */
const oui=(k,nom,dit)=>`<li data-cle="${k}"><button class="gard" role="switch" data-f="bascule" data-v="${k}" aria-checked="${!!E[k]}" type="button"><span>${nom}<small>${dit}</small></span><i></i></button></li>`;
/* ce qui dépend d'un réglage coupé disparaît, au lieu de rester grisé */
PF.geste('bascule',b=>{const k=b.dataset.v;E[k]=!E[k];b.setAttribute('aria-checked',E[k]);if(['live','motm','badges'].includes(k))PF.redessine()});
/* ================= les choix ================= */
const ATTENTE=[['Historique','Le classement historique de l’équipe départage les joueurs.'],['Ordre d’arrivée','Les premiers présents prennent les places.'],['Par choix','Tous les présents sont convoqués. L’admin décide lui-même qui attend.']];
const PILOTE=[['Coach seulement',''],['Coach et administrateurs',''],['Administrateurs seulement',''],['Coach et personnes choisies','']];
const CH={attente:['Qui passe en premier&nbsp;?',ATTENTE],pilote:['Qui pilote le live&nbsp;?',PILOTE]};
PF.geste('choisir',b=>{const k=b.dataset.v,[t,L]=CH[k];PF.ouvre(`<h2>${t}</h2><div class="rc-choix" role="radiogroup">${L.map(([n,d],i)=>`<button class="coche" role="radio" data-f="pris" data-k="${k}" data-v="${i}" aria-checked="${E[k]===i}" type="button"><i>${ico('check')}</i><span>${n}${d&&`<small>${d}</small>`}</span></button>`).join('')}</div><div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`,1)});
PF.geste('pris',b=>{const k=b.dataset.k,i=+b.dataset.v;E[k]=i;$$('.rc-choix .coche',stage()).forEach(n=>n.setAttribute('aria-checked',n===b));if(k==='pilote'&&i===3){personnes();return}setTimeout(()=>{PF.ferme();PF.redessine()},PF.still?0:220)});
const MONDE=['Baptiste Lorrain','Corentin Faure','Karim Benali','Margaux Petit','Rayan Amar'];
const personnes=()=>{PF.redessine();PF.ouvre(`<h2>Qui peut piloter le live&nbsp;?</h2><p>En plus du coach.</p><div class="rc-choix plusieurs">${MONDE.map(n=>`<button class="coche" role="checkbox" data-f="coche" data-v="${n}" aria-checked="${E.qui.includes(n)}" type="button">${PHOTO(n,n.split(' ').map(x=>x[0]).join(''))}<span>${n}</span><i>${ico('check')}</i></button>`).join('')}</div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="qui" type="button">Enregistrer</button></div>`,1)};
PF.geste('personnes',personnes);
PF.geste('qui',()=>{E.qui=$$('.rc-choix .coche[aria-checked=true]',stage()).map(n=>n.dataset.v);PF.ferme();PF.redessine();PF.toast('Liste enregistrée.')});
/* ================= l'adresse du terrain ================= */
PF.geste('terrain',()=>PF.ouvre(`<h2>Adresse du terrain</h2><p>Proposée pour les matchs à domicile.</p>${PF.champ({id:'terrain',nom:'Adresse',valeur:E.terrain,remplir:'street-address'})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="terrainOk" type="button">Enregistrer</button></div>`,1));
PF.geste('terrainOk',()=>{E.terrain=PF.net(PF.valeur('terrain'));PF.ferme();PF.redessine();PF.toast(E.terrain?'Adresse du terrain enregistrée.':'Adresse du terrain effacée.')});
/* ================= l'invitation ================= */
PF.geste('lien',()=>E.perime?PF.question('Ce code a expiré','Le lien ne marche plus. Change le code pour en obtenir un nouveau.','Changer le code',nouveau,'Fermer'):PF.toast('Lien d’inscription copié. Partage-le à tes joueurs.'));
const nouveau=()=>{E.code='K7PMR4TX';E.fin='23 janvier 2027';E.perime=0;PF.redessine();PF.toast('Nouveau code créé.')};
PF.geste('code',()=>PF.question('Changer le code d’invitation&nbsp;?','L’ancien code et l’ancien lien ne fonctionneront plus. Les joueurs déjà inscrits ne sont pas concernés.','Changer le code',nouveau));
const invitation=()=>PF.bulle('Inviter des joueurs',`<div class="dans"><p class="rc-code">${E.code}</p>${E.perime?`<p class="rc-perime">Ce code a expiré le ${E.fin}. Les nouveaux joueurs ne peuvent plus s’inscrire.</p>`:`<p>Valable jusqu’au ${E.fin}. Tu acceptes ensuite chaque inscription.</p>`}<div class="rc-boutons">${E.perime?`<button class="rouge" data-f="code" type="button">Changer le code</button>`:`<button class="noir" data-f="lien" type="button">${ico('copier')}Copier le lien d’inscription</button><button class="noir" data-f="code" type="button">Changer le code</button>`}</div></div>`);

/* ================= la page ================= */
const reglages=()=>({titre:'Réglages du club',retour:1,corps:(E.perime?invitation():'')
 +PF.bulle('Le club',`<ul class="lignes">${PF.ligne({ico:'bouclier',nom:'Identité et maillots',dit:'Nom, écusson, tenues',f:'ailleurs',v:'l’identité du club et les maillots'})}${PF.ligne({ico:'telephone',nom:'Coordonnées du club',dit:'Contact, adresse, factures',f:'coord'})}${PF.ligne({ico:'location_on',nom:'Adresse du terrain',dit:E.terrain||'Aucune adresse',f:'terrain'})}</ul>`)
 +PF.bulle('Convocations',`<ul class="lignes">${nb('places')}${nb('jours')}${PF.ligne({nom:'Liste d’attente',dit:'Qui passe en premier quand c’est complet',etat:ATTENTE[E.attente][0],f:'choisir',v:'attente'})}${oui('plus','Priorité des +1','Un présent non retenu gagne +1 et passe devant la fois suivante.')}</ul>`)
 +PF.bulle('Matchs',`<ul class="lignes">${nb('minutes')}${oui('video','Animation de la composition','La vidéo qui présente l’équipe avant le match.')}${oui('live','Match en direct','Le score et les buteurs, suivis pendant le match.')}${E.live?PF.ligne({nom:'Qui pilote le live',dit:PILOTE[E.pilote][0],f:'choisir',v:'pilote'}).replace('<li>','<li data-cle="pilote">')+(E.pilote===3?PF.ligne({nom:'Personnes choisies',dit:E.qui.length?E.qui.join(', '):'Personne pour l’instant',f:'personnes'}).replace('<li>','<li data-cle="qui">'):''):''}</ul>`)
 +PF.bulle('Jeux et récompenses',`<ul class="lignes">${oui('pronos','Pronostics','Les membres devinent le score, avec un classement.')}${oui('motm','Homme du match','Les joueurs votent après chaque match.')}${E.motm?nb('vote'):''}${oui('badges','Badges','Des récompenses à débloquer et à garder.')}${E.badges?PF.ligne({nom:'Catalogue des badges',f:'ailleurs',v:'le catalogue des badges'}).replace('<li>','<li data-cle="cat">'):''}${oui('bilan','Bilan de fin de saison','Un résumé personnel pour chaque joueur.')}</ul>`)
 +(E.perime?'':invitation())+'<p class="rc-dit">Chaque réglage s’enregistre dès que tu le changes.</p>'});

/* ================= les coordonnées ================= */
const CO=[['contact','Personne à contacter','text','name',''],['mail','E-mail du club','email','email',''],['tel','Téléphone','tel','tel',''],['adresse','Adresse postale du club (siège)','text','street-address',''],['site','Site internet ou page du club','url','url',''],['numero','N° RNA ou SIRET','text','off','Facultatif. Il apparaît sur les factures.']];
const change=()=>CO.some(([k])=>E.s[k].trim()!==E.c[k]);
const quitte=()=>change()?PF.question('Quitter sans enregistrer&nbsp;?','Tes changements seront perdus.','Quitter',()=>{E.s={...E.c};PF.page(reglages,-1)},'Rester'):PF.page(reglages,-1);
const coord=()=>({titre:'Coordonnées du club',retour:quitte,corps:PF.bulle('Contact',`<div class="dans pf-champs">${CO.map(([id,nom,type,remplir,aide])=>PF.champ({id,nom,type,remplir,aide,valeur:E.s[id]})).join('')}</div>`),bas:`<button class="rouge" data-f="coordOk"${change()?'':' disabled'} type="button">Enregistrer</button>`});
PF.geste('coord',()=>{E.s={...E.c};PF.page(coord,1)});
addEventListener('input',e=>{const c=e.target.closest&&e.target.closest('.pf-champs .champ');if(!c)return;E.s[c.dataset.c]=e.target.value;$('.rep .rouge',stage()).disabled=!change()});
PF.geste('coordOk',()=>{const v={};for(const[k]of CO)v[k]=PF.net(E.s[k]);const F={
  numero:v.numero&&!/^(W\d{9}|\d{9}|\d{14})$/i.test(v.numero.replace(/ /g,''))?'RNA (W et 9 chiffres), SIREN (9 chiffres) ou SIRET (14 chiffres).':'',
  site:/ /.test(v.site)?'L’adresse du site n’est pas valide.':'',
  adresse:v.adresse&&(v.adresse.length<5||v.adresse.length>300)?'Entre 5 et 300 caractères.':'',
  tel:v.tel&&!/^\+?[0-9][0-9 .()-]{5,24}$/.test(v.tel)?'Le numéro de téléphone n’est pas valide.':'',
  mail:v.mail&&!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v.mail)?'L’adresse e-mail n’est pas valide.':''};
 let ko=0;for(const k in F){PF.faute(k,F[k]);if(F[k])ko=1}if(ko)return;E.c=v;E.s={...v};PF.page(reglages,-1);PF.toast('Coordonnées du club enregistrées.')});

/* ================= les situations ================= */
const C={contact:'Franck Morel',mail:'club@exemple.fr',tel:'',adresse:'',site:'',numero:''};
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){E={places:14,jours:6,minutes:90,vote:24,attente:0,pilote:1,qui:['Karim Benali'],plus:1,video:1,live:1,pronos:1,motm:1,badges:1,bilan:1,terrain:'Stade des Tilleuls, 4 rue du Lavoir',code:'ABCDEFGH',fin:'23 janvier 2027',c:C,s:{...C},...plus}}});
const vers=t=>()=>({...reglages(),apres(F){if(E.vu)return;E.vu=1;const n=$$('.bu',F).find(n=>n.getAttribute('aria-label')===t);if(n)$('.fc',F).scrollTop=n.offsetTop-$('.fc',F).offsetTop}});
const A='Réglages',B='Le club';
S(A,'reglages','Toute la page','reglages',reglages,{},["13 réglages au lieu de 70 : ceux que tu as gardés, un par un.","Plus de tiroirs ni de recherche : tout se lit sur une seule page.","Chaque réglage dit en une phrase ce qu'il change."]);
S(A,'reglages-convocations','Convocations','reglages-convocations',vers('Convocations'),{},["La phrase change avec le nombre : on voit tout de suite l'effet."]);
S(A,'reglages-matchs','Matchs et live','reglages-live',vers('Matchs'),{},["Avant : deux tiroirs, « Matchs et Live » et « Live : outils du coach », qui se marchaient dessus."]);
S(A,'reglages-jeux','Jeux et récompenses','reglages-recompenses',vers('Jeux et récompenses'),{},["Les pronostics tiennent en un seul bouton."]);
S(A,'reglages-minimum','Un club qui coupe tout','reglages',vers('Matchs'),{plus:0,video:0,live:0,pronos:0,motm:0,badges:0,bilan:0},["Ce qui dépend d'un réglage coupé disparaît, au lieu de rester grisé."]);
S(B,'coordonnees','Coordonnées','reglages-coordonnees',coord,{},["Elles ont leur propre page. L'erreur s'écrit sous le champ concerné."]);
S(B,'invitation','Code d’invitation','reglages-invitation',vers('Inviter des joueurs'),{},["Le code, sa date de fin et le lien à partager."]);
S(B,'invitation-perimee','Code d’invitation expiré','reglages-invitation',reglages,{perime:1,fin:'2 novembre 2026'},["Un code expiré bloque les nouveaux joueurs : il remonte tout en haut de la page.","Un seul bouton : le changer."]);
})();
