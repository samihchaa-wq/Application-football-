/* Le catalogue des morceaux communs, et un exemple de la façon d'écrire un écran.
   Une fonction par page ; l'état dans un seul objet ; un geste change l'état, puis PF.redessine(). */
(function(){
const {ico}=PF;
let E={}; /* l'état de la situation : tout est dedans, « debut » le remet à zéro */
const revient=()=>PF.toast('Revient en arrière, comme aujourd’hui.');

/* ---------- boutons et choix ---------- */
const boutons=()=>({titre:'Boutons et choix',retour:revient,
 corps:PF.onglets([['un','Un'],['deux','Deux'],['trois','Trois']],E.onglet)
 +PF.bulle('Des boutons',`<div class="dans gr2"><button class="noir" data-f="ailleurs" data-v="un autre écran" type="button">${ico('ajouter')}Ajouter</button><button class="noir" type="button" disabled>${ico('modifier')}Modifier</button></div>`)
 +PF.bulle('Un choix dans une bulle',`<div class="dans">${PF.onglets([['toutes','Toutes'],['moi','Pour moi']],E.seg,'segment','seg','Lesquelles')}</div>`)
 +PF.bulle('Ta réponse',`<div class="dans pa"><button class="p oui" data-f="repond" data-v="oui" aria-pressed="${E.rep==='oui'}" type="button">${ico('check')}<span>Présent</span></button><button class="p non" data-f="repond" data-v="non" aria-pressed="${E.rep==='non'}" type="button">${ico('close')}<span>Absent</span></button></div>`,'vert')
 +PF.bulle('Oui ou non',`<div class="dans"><button class="gard" data-f="coche" role="switch" aria-checked="true" type="button"><span>Rappel la veille du match</span><i></i></button><button class="coche" data-f="coche" role="checkbox" aria-checked="false" type="button"><span>J’accepte les conditions d’utilisation</span><i>${ico('check')}</i></button></div>`)
 +PF.bulle('Une seule réponse possible',`<div class="dans" role="radiogroup" aria-label="Une seule réponse possible">${[['rejoindre','Rejoindre mon club'],['creer','Créer mon club']].map(([k,n])=>`<button class="coche" data-f="un" data-v="${k}" role="radio" aria-checked="${E.un===k}" type="button"><span>${n}</span><i>${ico('check')}</i></button>`).join('')}</div>`),
 bas:'<button class="rouge" data-f="enregistre" type="button">Enregistrer</button>'});
PF.geste('onglet',b=>{E.onglet=b.dataset.v;PF.choisit(b)});
PF.geste('segment',b=>{E.seg=b.dataset.v;PF.choisit(b)});
PF.geste('repond',b=>{E.rep=b.dataset.v;PF.$$('.p',b.parentNode).forEach(n=>n.setAttribute('aria-pressed',n===b))});
PF.geste('un',b=>{E.un=b.dataset.v;PF.$$('[role=radio]',b.parentNode).forEach(n=>n.setAttribute('aria-checked',n===b))});
/* un travail en cours : le bouton garde sa place, il tourne, il ne se touche plus */
PF.geste('enregistre',b=>{b.disabled=true;b.classList.add('occupe');b.innerHTML='<i class="attend"></i>Enregistrement';setTimeout(()=>{if(!b.isConnected)return;b.disabled=false;b.classList.remove('occupe');b.textContent='Enregistrer';PF.toast('C’est enregistré.')},1400)});

/* ---------- bulles et listes ---------- */
const petite=(t,h,c)=>`<section class="bu ${c||''}" aria-label="${t}"><div class="tete"><h3>${t}</h3></div>${h}</section>`;
const listes=()=>({titre:'Bulles et listes',retour:revient,
 corps:PF.bulle('',`<ul class="lignes">${PF.ligne({ico:'notifications',nom:'Notifications',etat:'Activées',f:'ailleurs',v:'les notifications'})}${PF.ligne({ico:'absence',nom:'Indisponibilités',dit:'Du 8 au 14 janvier',f:'ailleurs',v:'les indisponibilités'})}${PF.ligne({ico:'personne',nom:'Mon profil',f:'ailleurs',v:'ton profil'})}</ul>`)
 +`<section class="bloc av2">${ico('alerte')}<p>Ton adresse e-mail n’est pas confirmée.</p><button class="rouge" data-f="ailleurs" data-v="ta boîte mail" type="button">Confirmer</button></section>`
 +`<section class="bloc bu match"><button class="tete" data-f="deplie" aria-expanded="true" type="button"><h3>Une bulle qui se déplie</h3>${ico('bas')}</button><div class="pli"><div><ul class="lignes">${PF.ligne({nom:'Une ligne sans bouton',etat:'son état'})}${PF.ligne({nom:'Une autre',dit:'et sa précision',etat:'3 – 1'})}</ul></div></div></section>`
 +`<div class="duo">${petite('Rendez-vous','<p class="dans">09h15</p>')}${petite('À compléter','<p class="dans">Or</p>','or')}</div>`
 +`<div class="duo">${petite('Absents','<p class="dans">Bordeaux</p>','bord')}${petite('Météo','<p class="dans">Bleu nuit</p>','ciel')}</div>`
 +PF.bulle('Des joueurs',`<ul class="lignes co-j">${[['Corentin','CO','Une photo, découpée : ni rond ni fond'],['Samba','SA','Pas de photo : ses initiales'],['Thomas Pe.','TP','Une image fournie avec un fond']].map(([n,i,d])=>`<li><div class="ligne">${PHOTO(n,i)}<span>${n}<small>${d}</small></span></div></li>`).join('')}</ul>`)
 +`<button class="bloc voir" data-f="ailleurs" data-v="la suite" type="button"><span>Une seule ligne, dans sa bulle</span>${ico('suiv')}</button>`});

/* ---------- un formulaire, avant la connexion : ni menu, ni titre ---------- */
const REGLES=[[/.{12}/,'12 caractères'],[/[a-z]/,'Une minuscule'],[/[A-Z]/,'Une majuscule'],[/\d/,'Un chiffre']];
const regles=()=>`<ul class="regles">${REGLES.map(([x,n])=>`<li><i>${ico('check')}</i>${n}</li>`).join('')}</ul>`;
document.addEventListener('input',e=>{if(e.target.id==='c-mdp')REGLES.forEach(([x],i)=>PF.$$('.regles li')[i].classList.toggle('ok',x.test(e.target.value)))});
const formulaire=()=>({menu:null,centre:1,
 corps:'<p class="etape-n">Étape 1 sur 3</p><div class="pas-a-pas" aria-hidden="true"><i class="fait"></i><i></i><i></i></div>'
 +PF.bulle('',`<div class="dans">${PF.champ({id:'nom',nom:'E-mail ou identifiant',valeur:E.nom,remplir:'username',clavier:'email'})}${PF.champ({id:'mdp',nom:'Mot de passe',type:'password',remplir:'new-password'})}${regles()}<button class="lien" data-f="ailleurs" data-v="la page « Mot de passe oublié »" type="button">Mot de passe oublié&nbsp;?</button><div class="choix un"><button class="rouge" data-f="connecte" type="button">Se connecter</button></div></div>`)});
PF.geste('connecte',()=>{PF.faute('nom');PF.faute('mdp');E.nom=PF.net(PF.valeur('nom'));const m=PF.valeur('mdp');if(!m)PF.faute('mdp','Écris ton mot de passe.');if(!E.nom)PF.faute('nom','Écris ton e-mail ou ton identifiant.');if(E.nom&&m)PF.page(bravo,1)});
const bravo=()=>({menu:null,centre:1,corps:`<section class="bloc seule">${ico('check')}<p>C’est bon.</p><p>La page suivante arrive de la droite. Quand on revient, de la gauche.</p><button class="noir" data-f="revient" type="button">Revenir</button></section>`});
PF.geste('revient',()=>PF.page(formulaire,-1));

/* ---------- messages, questions et feuilles ---------- */
const TOUS=['Corentin','Margaux','Tiago'];
const messages=()=>({titre:'Messages',actions:[{f:'ailleurs',nom:'Notifications',ico:'notifications',n:'9+'},{f:'ailleurs',nom:'Paramètres',ico:'settings'}],
 corps:(E.liste.length?PF.bulle('Une liste',`<ul class="lignes">${E.liste.map(n=>`<li data-cle="${n}"><div class="ligne"><i class="av">${n.slice(0,2).toUpperCase()}</i><span>${n}</span><button class="act" data-f="retire" data-v="${n}" type="button" aria-label="Retirer ${n}">${ico('close')}</button></div></li>`).join('')}</ul>`):`<section class="bloc seule">${ico('groupe')}<p>La liste est vide.</p><button class="noir" data-f="remet" type="button">Remettre</button></section>`)
 +PF.bulle('Ce qui s’ouvre','<div class="dans gr2"><button class="noir" data-f="mot" type="button">Un mot en bas</button><button class="noir" data-f="feuille" type="button">Une feuille</button></div>')
 +`<section class="bloc av2 gr">${ico('info')}<p>Une information, sans rien à faire.</p></section>`});
PF.geste('retire',b=>{const n=b.dataset.v;PF.question(`Retirer ${n} ?`,'Le bouton rouge dit toujours ce qui va se passer.',`Retirer ${n}`,()=>{E.liste=E.liste.filter(x=>x!==n);PF.redessine();annule(`${n} est retiré.`)})});
/* un mot en bas, avec un bouton : on peut revenir en arrière */
const annule=m=>{PF.toast(m);const t=PF.$('.toast');t.classList.add('barre');t.insertAdjacentHTML('beforeend','<button data-f="remet" type="button">Annuler</button>')};
PF.geste('remet',()=>{E.liste=TOUS;PF.$('.toast').classList.remove('la','barre');PF.redessine()});
PF.geste('mot',()=>PF.toast('C’est enregistré.'));
PF.geste('feuille',()=>PF.ouvre(`<h2>Choisir une équipe</h2><ul class="lignes">${['Équipe A','Équipe B'].map(n=>PF.ligne({nom:n,f:'choisie',v:n})).join('')}</ul>`,1));
PF.geste('choisie',b=>{PF.ferme();PF.toast(`${b.dataset.v} est choisie.`)});

/* ---------- les situations ---------- */
const debut=()=>{E={onglet:'un',seg:'toutes',rep:'',un:'rejoindre',nom:'',liste:TOUS}};
const S=(id,groupe,nom,ecran,dit)=>PF.situation({id,groupe,nom,debut,ecran,dit});
S('boutons','Déjà validé','Boutons et choix',boutons,[
 "Un seul bouton rouge à la fois : ce que la page sert à faire. Il reste en bas, sous le pouce. Les autres boutons sont noirs.",
 "Une seule façon de montrer ce qui est choisi : le rouge plein. Seule exception, Présent en vert et Absent en rouge clair.",
 "Un bouton éteint se voit : il est à moitié effacé."]);
S('listes','Déjà validé','Bulles et listes',listes,[
 "Une bulle par sujet, un bandeau plus clair en haut avec son titre, 10 px entre les bulles.",
 "Dans une liste : l'icône, le nom, la précision dessous, l'état à droite. Le chevron veut dire « ça ouvre quelque chose ». Sans chevron, la ligne ne se touche pas.",
 "Or : il y a quelque chose à faire. Ardoise : une simple information."]);
S('messages','Déjà validé','Messages, questions et feuilles',messages,[
 "Une question reprend les mots de l'appli. Son bouton rouge dit ce qui va se passer, jamais « OK ».",
 "Retire quelqu'un : la ligne s'en va et les autres glissent à leur place.",
 "Liste vide ou panne : une phrase, ce qu'on peut faire, un bouton."]);
S('formulaire','Déjà validé','Un formulaire',formulaire,[
 "Le nom du champ est au-dessus, jamais dedans. Le tour se voit dehors (contraste 4).",
 "Ce qui ne va pas est écrit sous le champ, et s'efface dès qu'on corrige. Essaie « Se connecter » sans rien écrire.",
 "Un lien est blanc et souligné : le rose ressemblait à une erreur.",
 "En plusieurs pages : les traits du haut disent combien il en reste."]);
})();
