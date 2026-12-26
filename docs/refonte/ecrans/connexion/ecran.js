/* Connexion (24), Inscription et e-mail à confirmer (25), Mot de passe (26) : les trois partagent les mêmes champs. */
(function(){
const {ico,$,$$}=PF;
const CLUB='Étoile Sportive de Valbrume-Tilleuls',stage=()=>$('#stage');
const VIDE={mode:'join',code:'',lien:0,club:'',court:'',prenom:'',nom:'',email:'',mdp:'',mdp2:'',age:'',cgu:0,contrat:0,id:'',refus:'',message:'',mail:'ok',membre:0,recup:0,perime:0,code2:0};
let E={},attente=0;
const net=t=>String(t).replace(/&/g,'&amp;').replace(/"/g,'&quot;').replace(/</g,'&lt;').trim();
const mail=t=>/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(t);
const nc=t=>t.replace(/e-mail|ouvre-le|connecte-toi|Connecte-toi|Demandes-en|Demande-le/g,m=>`<span class="cx-nc">${m}</span>`);
const logo=(c='')=>`<div class="cx-logo ${c}" role="img" aria-label="Petit Filet"></div>`;
/* le bouton rouge pendant que le serveur répond */
const patiente=(b,mot,puis)=>{b.disabled=true;b.classList.add('cx-occupe');b.innerHTML=`<i class="cx-tour"></i>${mot}`;clearTimeout(attente);attente=setTimeout(puis,900)};
/* le clavier du téléphone : pas de majuscule d'office dans un e-mail ou un identifiant */
const clavier=()=>{$$('#c-id,#c-email,#c-oubli',stage()).forEach(i=>i.autocapitalize='none');const c=$('#c-code',stage());if(c)c.autocapitalize='characters'};

/* ================= Connexion ================= */
const connexion=()=>({menu:null,apres:clavier,
 corps:`<div class="cx-haut">${logo()}<p>L’application de gestion sportive de ton équipe.</p></div>`
 +(E.message?`<section class="bloc av2 gr" role="status">${ico('check')}<p>${E.message}</p></section>`:'')
 +PF.bulle('',`<div class="dans">${PF.champ({id:'id',nom:'E-mail ou identifiant',valeur:net(E.id),remplir:'username',clavier:'email'})}${PF.champ({id:'mdp',nom:'Mot de passe',type:'password',remplir:'current-password'})}<div class="cx-oubli"><button class="lien" data-f="oubli" type="button">Mot de passe oublié&nbsp;?</button></div><div class="cx-deux"><button class="rouge" data-f="connecte" type="button">Se connecter</button><button class="noir" data-f="inscrire" type="button">Créer mon compte</button></div></div>`)});
PF.geste('connecte',b=>{
 E.id=PF.valeur('id').trim();const m=PF.valeur('mdp');PF.faute('id');PF.faute('mdp');
 if(!m)PF.faute('mdp','Écris ton mot de passe.');if(!E.id)PF.faute('id','Écris ton e-mail ou ton identifiant.');
 if(!E.id||!m)return;
 patiente(b,'Connexion…',()=>{b.disabled=false;b.classList.remove('cx-occupe');b.textContent='Se connecter';if(E.refus)PF.faute('mdp',E.refus);else PF.toast('Ouvre l’accueil, comme aujourd’hui.')})});
PF.geste('inscrire',()=>{const id=E.id;E={...VIDE,id};PF.page(etape1,1)});

/* ================= Mot de passe oublié ================= */
PF.geste('oubli',()=>{PF.ouvre(`<h2>Mot de passe oublié</h2><p>${nc(`Saisis l’adresse e-mail confirmée sur ton compte&nbsp;: tu recevras un lien. Sans adresse confirmée, demande à un administrateur de réinitialiser ton mot de passe.`)}</p><div class="cx-suite">${PF.champ({id:'oubli',nom:'Adresse e-mail',remplir:'email',clavier:'email'})}</div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="envoie" type="button">Envoyer le lien</button></div>`);clavier()});
const envoye=()=>PF.ouvre('<h2>Mot de passe oublié</h2><p>Si cette adresse est confirmée sur un compte, un lien vient d’être envoyé. Il est valable une heure.</p><p class="cx-suite">Rien reçu&nbsp;? Regarde dans les courriers indésirables.</p><div class="choix un"><button class="rouge" data-f="non" type="button">Compris</button></div>');
PF.geste('envoie',b=>{if(!mail(PF.valeur('oubli').trim()))PF.faute('oubli','Saisis une adresse e-mail valide.');else patiente(b,'Envoi…',envoye)});

/* ================= Inscription, en quatre étapes ================= */
const cree=()=>E.mode==='create';
const pas=n=>`<p class="cx-pas">Étape ${n} sur 4</p><div class="pas-a-pas" aria-hidden="true">${[1,2,3,4].map(i=>`<i${i<=n?' class="fait"':''}></i>`).join('')}</div>`;
const page=(n,corps,recule,bouton='Continuer',geste='suite'+n)=>({menu:null,titre:cree()?'Créer mon club':'Créer mon compte',retour:recule,corps:pas(n)+corps,bas:`<button class="rouge" data-f="${geste}" type="button">${bouton}</button>`,
 apres(F){clavier();const t=$$('.pas-a-pas .fait',F).pop();if(E.pas!==n&&n>1&&E.pas<n)PF.anime(t,[{transform:'translateX(-50%) scaleX(0)'},{transform:'none'}],{duration:450});E.pas=n;if(E.apres){const f=E.apres;E.apres=0;f()}}});
/* ce qui est écrit reste, qu'on avance ou qu'on revienne */
const garde=()=>{for(const k of ['code','club','court','prenom','nom','email','mdp','mdp2']){const i=$(`#c-${k}`,stage());if(i)E[k]=k.startsWith('mdp')?i.value:i.value.trim()}};
const va=(ecran,sens)=>{garde();PF.page(ecran,sens)};
const sortir=()=>{garde();const f=()=>{E={...VIDE};PF.page(connexion,-1)};
 if(['club','court','prenom','nom','email','mdp'].some(k=>E[k]))PF.question('Quitter l’inscription&nbsp;?','Ce que tu as saisi sera perdu.','Quitter',f,'Continuer la saisie');else f()};
/* un message sous un choix, comme sous un champ */
const manque=(k,t)=>{const c=$(`[data-g=${k}]`,stage());if(!c)return;const v=$('.faute',c);if(v)v.remove();if(!t)return;const n=document.createElement('p');n.className='faute';n.setAttribute('role','alert');n.textContent=t;c.append(n);PF.anime(n,[{opacity:0,translate:'0 -6px'},{opacity:1,translate:'0 0'}],{duration:260});c.scrollIntoView({block:'nearest'})};

const etape1=()=>page(1,logo('petit')+PF.bulle('Ton club',`<div class="dans">${PF.onglets([['join','Rejoindre un club'],['create','Créer un club']],E.mode,'mode','seg','Rejoindre ou créer')}`
 +(cree()?`<p>Tu deviens l’administrateur du club et tu invites tes joueurs.</p>${PF.champ({id:'club',nom:'Nom du club',valeur:net(E.club)})}${PF.champ({id:'court',nom:'Nom court (facultatif)',valeur:net(E.court)})}`
  :`<div class="cx-suite">${PF.champ({id:'code',nom:'Code d’invitation du club',valeur:net(E.code),aide:E.lien?'':'Un responsable du club te le donne, ou t’envoie le lien d’inscription.'})}</div>`)+'</div>')
 +'<div class="cx-centre"><button class="lien" data-f="deja" type="button">J’ai déjà un compte</button></div>',sortir);
PF.geste('mode',b=>{garde();E.mode=b.dataset.v;PF.redessine()});
PF.geste('deja',sortir);
PF.geste('suite1',()=>{garde();
 if(cree()){PF.faute('club');PF.faute('court');let ok=1;
  if(E.court.length>12){PF.faute('court','Le nom court ne doit pas dépasser 12 caractères.');ok=0}
  if(E.club.length<2||E.club.length>80){PF.faute('club',E.club?'Le nom du club doit compter entre 2 et 80 caractères.':'Écris le nom du club.');ok=0}if(!ok)return}
 else{E.code=E.code.toUpperCase().replace(/[\s-]/g,'');PF.faute('code');if(!/^[A-Z2-9]{8,12}$/.test(E.code)){PF.faute('code','Saisis le code d’invitation de ton club : 8 à 12 lettres ou chiffres.');return}}
 PF.page(etape2,1)});

const etape2=()=>page(2,PF.bulle('Toi',`<div class="dans">${PF.champ({id:'prenom',nom:'Prénom',valeur:net(E.prenom),remplir:'given-name'})}${PF.champ({id:'nom',nom:'Nom',valeur:net(E.nom),remplir:'family-name'})}${PF.champ({id:'email',nom:'Adresse e-mail',valeur:net(E.email),remplir:'email',clavier:'email',aide:cree()?'Obligatoire pour créer un club : abonnement et récupération du compte.':'Sert à retrouver ton compte. Un lien de confirmation te sera envoyé.'})}</div>`),()=>va(etape1,-1));
PF.geste('suite2',()=>{garde();let ok=1;const dit=(k,t)=>{PF.faute(k,t);ok=0};['prenom','nom','email'].forEach(k=>PF.faute(k));
 if(!E.email)dit('email','Indique ton adresse e-mail.');else if(!mail(E.email))dit('email','Cette adresse e-mail n’est pas valide.');
 for(const [k,t] of [['nom','ton nom'],['prenom','ton prénom']])if(!E[k])dit(k,`Écris ${t}.`);else if(!/^[\p{L} '’.-]+$/u.test(E[k]))dit(k,'Seulement des lettres.');
 if(ok)PF.page(etape3,1)});

const REGLES=[['12 caractères minimum',v=>v.length>=12,'Le mot de passe doit contenir entre 12 et 72 caractères.'],['Une majuscule (A à Z)',v=>/[A-Z]/.test(v),'Ajoute au moins une majuscule de A à Z.'],['Un chiffre',v=>/[0-9]/.test(v),'Ajoute au moins un chiffre.'],['Une minuscule (a à z)',v=>/[a-z]/.test(v),'Ajoute au moins une minuscule de a à z.']];
const secret=(a,b)=>`${PF.champ({id:'mdp',nom:a,type:'password',valeur:net(E.mdp),remplir:'new-password'})}<ul class="cx-regles">${REGLES.map(([t,f])=>`<li class="${f(E.mdp)?'ok':''}"><i>${ico('check')}</i><span>${t}<span class="vh">${f(E.mdp)?', c’est bon':', à faire'}</span></span></li>`).join('')}</ul>${PF.champ({id:'mdp2',nom:b,type:'password',valeur:net(E.mdp2)})}`;
addEventListener('input',e=>{const l=e.target.id==='c-mdp'&&$('.cx-regles',stage());if(l)$$('li',l).forEach((n,i)=>{const ok=REGLES[i][1](e.target.value);n.classList.toggle('ok',ok);$('.vh',n).textContent=ok?', c’est bon':', à faire'})});
const secretOk=()=>{garde();PF.faute('mdp');PF.faute('mdp2');const r=REGLES.find(x=>!x[1](E.mdp));
 if(r||E.mdp.length>72){PF.faute('mdp',r?r[2]:REGLES[0][2]);return false}
 if(E.mdp!==E.mdp2){PF.faute('mdp2','Les deux mots de passe ne correspondent pas.');return false}return true};
const etape3=()=>page(3,PF.bulle('Ton mot de passe',`<div class="dans">${secret('Mot de passe','Répète le mot de passe')}</div>`),()=>va(etape2,-1));
PF.geste('suite3',()=>{if(secretOk())PF.page(etape4,1)});

const radio=(v,t)=>`<button class="coche" data-f="age" data-v="${v}" role="radio" aria-checked="${E.age===v}" type="button"><span>${t}</span><i>${ico('check')}</i></button>`;
const case_=(k,t)=>`<button class="coche" data-f="accepte" data-v="${k}" role="checkbox" aria-checked="${!!E[k]}" type="button"><span>${t}</span><i>${ico('check')}</i></button>`;
const lire=(...L)=>`<div class="cx-lire">${L.map(t=>`<button class="lien" data-f="ailleurs" data-v="le texte" type="button">${t}</button>`).join('')}</div>`;
const etape4=()=>page(4,PF.bulle('Ton âge',`<div class="dans"><div class="cx-choix" data-g="age" role="radiogroup" aria-label="Ton âge">${radio('15','J’ai 15 ans ou plus')}${radio('13','J’ai 13 ou 14 ans. J’atteste que mon parent (ou tuteur légal) m’autorise à utiliser l’appli et a lu les conditions')}</div><p>L’appli est interdite aux moins de 13 ans.</p></div>`)
 +PF.bulle('Les conditions',`<div class="dans"><div class="cx-choix" data-g="cgu">${case_('cgu','J’accepte les conditions d’utilisation et la politique de confidentialité')}</div>${lire('Lire les conditions','Lire la politique de confidentialité')}</div>`)
 +(cree()?PF.bulle('Au nom du club',`<div class="dans"><div class="cx-choix" data-g="contrat">${case_('contrat','J’agis au nom du club, j’ai le pouvoir de l’engager, et j’accepte pour lui les conditions d’abonnement et l’accord sur les données des membres')}</div>${lire('Lire les conditions d’abonnement','Lire l’accord sur les données')}</div>`)
  :`<section class="bloc av2 gr">${ico('info')}<p>Le compte sera accessible après validation par un admin du club.</p></section>`),
 ()=>PF.page(etape3,-1),cree()?'Créer mon club':'Créer mon compte','creer');
PF.geste('age',b=>{E.age=b.dataset.v;$$('[role=radio]',b.parentNode).forEach(n=>n.setAttribute('aria-checked',n===b));manque('age')});
PF.geste('accepte',b=>{const k=b.dataset.v;E[k]=E[k]?0:1;b.setAttribute('aria-checked',!!E[k]);manque(k)});
PF.geste('creer',b=>{['age','cgu','contrat'].forEach(k=>manque(k));let ok=1;
 if(cree()&&!E.contrat){manque('contrat','Coche cette case pour créer le club.');ok=0}
 if(!E.cgu){manque('cgu','Coche cette case pour créer ton compte.');ok=0}
 if(!E.age){manque('age','Indique si tu as 15 ans ou plus.');ok=0}
 if(ok)patiente(b,'Création en cours…',()=>{if(E.refus){E.refus='';E.apres=codeRefuse;PF.page(etape1,-1)}else PF.page(cree_,1)})});
const codeRefuse=()=>PF.faute('code','Code d’invitation invalide. Demande-le à ton club.');

/* le compte est créé : une page, pour qu'un doigt à côté ne la ferme pas avant d'avoir noté l'identifiant */
const cree_=()=>({menu:null,titre:cree()?'Équipe créée':'Compte créé',
 corps:PF.bulle('Ton identifiant',`<div class="dans"><p>Retiens bien ton identifiant, tu en auras besoin pour te connecter&nbsp;:</p><p class="cx-id">karim.benali</p><button class="noir" data-f="copie" type="button">${ico('copier')}Copier mon identifiant</button></div>`)
 +(cree()?`<section class="bloc av2 gr">${ico('groupe')}<p>Tu es l’administrateur de l’équipe ${net(E.club)||CLUB}. <span class="cx-nc">Connecte-toi,</span> puis ouvre Paramètres, Effectif, Lien d’inscription pour inviter tes joueurs.</p></section>`
  :`<section class="bloc av2">${ico('hourglass')}<p>Ton compte chez ${CLUB} restera en attente jusqu’à sa validation par un admin.</p></section>`)
 +`<section class="bloc av2 gr">${ico('mail')}<p>${nc(`Un e-mail vient d’être envoyé à ton adresse&nbsp;: ouvre-le. S’il te donne un identifiant différent de celui-ci, c’est que cette adresse avait déjà un compte&nbsp;: connecte-toi avec cet autre identifiant.`)}</p></section>`,
 bas:'<button class="rouge" data-f="aConnexion" data-v="karim.benali" type="button">Se connecter</button>'});
PF.geste('copie',async()=>{try{await navigator.clipboard.writeText('karim.benali')}catch(_){}PF.toast('Identifiant copié.')});
PF.geste('aConnexion',b=>{E={...VIDE,id:b.dataset.v||''};PF.page(connexion,1)});

/* ================= le lien reçu par e-mail ================= */
const MAIL={
 attend:['','Confirmation en cours…','Un instant.'],
 ok:['check','Adresse confirmée','Tu pourras retrouver ton compte par e-mail si tu perds ton mot de passe.'],
 non:['lien','Lien invalide','Ce lien a déjà servi, a expiré ou est incomplet. Demande un nouveau lien depuis ton profil.'],
 panne:['erreur','Confirmation impossible','La confirmation n’a pas pu aboutir pour l’instant. Réessaie dans un moment.']};
const confirme=()=>{const [i,t,d]=MAIL[E.mail];return{menu:null,
 corps:`<div class="cx-haut">${logo()}</div><section class="bloc seule" role="status">${i?ico(i):'<i class="cx-tour" style="display:block"></i>'}<h2 class="cx-t">${t}</h2><p>${nc(d)}</p>${E.mail==='attend'?'':E.mail==='panne'?'<button class="rouge" data-f="reessaie" type="button">Réessayer</button>':E.membre?'<button class="rouge" data-f="ailleurs" data-v="l’appli" type="button">Retour à l’application</button>':'<button class="rouge" data-f="aConnexion" type="button">Se connecter</button>'}</section>`}};
PF.geste('reessaie',()=>{E.mail='attend';PF.redessine();clearTimeout(attente);attente=setTimeout(()=>{E.mail='ok';PF.redessine()},1300)});

/* ================= choisir un nouveau mot de passe ================= */
const nouveau=()=>({menu:null,titre:'Nouveau mot de passe',
 corps:(E.perime===2?`<section class="bloc av2" role="alert">${ico('alerte')}<p>${nc(`Ce lien a expiré ou a déjà été utilisé. Demandes-en un nouveau avec «&nbsp;Mot de passe oublié&nbsp;?&nbsp;», ou à un administrateur.`)}</p></section>`:'')
 +PF.bulle('',`<div class="dans"><p>${E.recup?'Choisis maintenant ton nouveau mot de passe.':'Tu es connecté avec un mot de passe temporaire. Choisis maintenant ton mot de passe définitif.'}</p>${secret('Nouveau mot de passe','Confirmer le mot de passe')}</div>`)
 +(E.recup?'<div class="cx-centre"><button class="lien" data-f="aConnexion" type="button">Retour à la connexion</button></div>':''),
 bas:'<button class="rouge" data-f="enregistre" type="button">Enregistrer mon mot de passe</button>'});
const fini=()=>PF.toast('Nouveau mot de passe enregistré.');
PF.geste('enregistre',b=>{if(!secretOk())return;
 patiente(b,E.recup?'Vérification du lien…':'Enregistrer mon mot de passe',()=>{if(E.perime){E.perime=2;PF.redessine();$('.fc',stage()).scrollTop=0;return}PF.redessine();if(E.code2)code();else fini()})});
const code=()=>PF.ouvre(`<h2>Code de sécurité</h2><p>Saisis le code à 6 chiffres de ton application d’authentification.</p><div class="cx-suite">${PF.champ({id:'code6',nom:'Code à 6 chiffres',remplir:'one-time-code',clavier:'numeric'})}</div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="code6" type="button">Valider</button></div>`);
PF.geste('code6',()=>{if(!/^\d{6}$/.test(PF.valeur('code6').replace(/ /g,'')))PF.faute('code6','Le code contient 6 chiffres.');else{PF.ferme();fini()}});

/* ================= les situations ================= */
const PLEIN={code:'ABCDEFGH',prenom:'Karim',nom:'Benali',email:'karim@example.com',mdp:'MotDePasse2026',mdp2:'MotDePasse2026',age:'15',cgu:1};
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){clearTimeout(attente);E={...VIDE,...plus}}});
const C='Connexion',I='Inscription',M='E-mail à confirmer',P='Mot de passe';
S(C,'connexion','Se connecter','connexion',connexion,{},[
 "Le logo prend la place qui était vide et les boutons descendent sous le pouce.",
 "Le nom de chaque champ est au-dessus, et le tour du champ se voit dehors.",
 "« Mot de passe oublié ? » est blanc et souligné : en rose, il ressemblait à une erreur.",
 "Touche « Se connecter » sans rien écrire : chaque champ dit ce qui lui manque."]);
S(C,'connexion-refusee','Mauvais mot de passe','connexion-erreur',connexion,{id:'karim.benali',refus:'Connexion impossible. Vérifie ton identifiant et ton mot de passe.'},[
 "Écris un mot de passe, puis « Se connecter ». Le message vient sous le champ et s'efface dès qu'on corrige."]);
S(C,'connexion-message','Compte supprimé','connexion-message',connexion,{message:'Ton compte a été supprimé.'},["Le même message qu'aujourd'hui, juste au-dessus des champs."]);
S(I,'inscription','Rejoindre un club','inscription',etape1,{},[
 "Tout était demandé d'un coup. Il y a maintenant quatre petites étapes, et on voit combien il en reste.",
 "Sous le code d'invitation, une phrase dit où le trouver.",
 "La flèche revient à l'étape d'avant, sans rien effacer. À la première étape, elle demande avant de tout perdre.",
 "L'attente de validation est annoncée à la fin, plus dans la première phrase."]);
S(I,'inscription-lien','Arrivé par le lien du club','inscription',etape1,{code:'ABCDEFGH',lien:1},["Le code est déjà rempli, comme aujourd'hui. La phrase qui dit où le trouver n'est plus utile."]);
S(I,'inscription-club','Créer un club','inscription-club',etape1,{mode:'create'},["Les mêmes quatre étapes. La dernière demande en plus l'accord au nom du club."]);
S(I,'inscription-toi','Étape 2 : toi','inscription',etape2,{...PLEIN,prenom:'',nom:'',email:''},["Trois champs, rien d'autre."]);
S(I,'inscription-secret','Étape 3 : mot de passe','inscription-erreur',etape3,{...PLEIN,mdp:'',mdp2:''},["Écris un mot de passe : chaque règle se coche dès qu'elle est respectée. On voit tout de suite laquelle manque."]);
S(I,'inscription-fin','Étape 4 : âge et conditions','inscription',etape4,{...PLEIN,age:'',cgu:0},[
 "Ce qui est choisi est un rond rouge plein avec une coche. Le texte reste blanc.",
 "Touche « Créer mon compte » sans rien cocher : le message vient sous ce qui manque.",
 "Le contrôle anti-robot reste invisible, comme aujourd'hui. S'il doit s'afficher un jour, il se placera ici."]);
S(I,'inscription-fin-club','Étape 4 : pour un club','inscription-club',etape4,{...PLEIN,mode:'create',club:CLUB,age:'',cgu:0},["Une bulle de plus : l'accord donné au nom du club."]);
S(I,'code-refuse','Code refusé','',etape4,{...PLEIN,refus:1},["Touche « Créer mon compte » : on revient au code, qui dit pourquoi. Le reste est gardé."]);
S(I,'compte-cree','Compte créé','compte-cree',cree_,PLEIN,[
 "C'était une fenêtre avec un long texte. Chaque information a maintenant sa bulle, et l'attente est en or.",
 "« Se connecter » remplace « Compris » : l'identifiant est déjà rempli sur la page suivante."]);
S(I,'club-cree','Club créé','club-cree',cree_,{...PLEIN,mode:'create',club:CLUB},["Le créateur du club n'attend pas : on lui dit comment inviter ses joueurs."]);
S(M,'email-confirme','Adresse confirmée','email-confirme',confirme,{},["La page ouverte par le lien reçu par e-mail. Mêmes mots qu'aujourd'hui."]);
S(M,'email-en-cours','Confirmation en cours','email-en-cours',confirme,{mail:'attend'},["Quelques secondes, sans bouton."]);
S(M,'email-invalide','Lien invalide','email-invalide',confirme,{mail:'non',membre:1},["Pour quelqu'un de déjà connecté, le bouton ramène à l'application."]);
S(M,'email-panne','Panne','email-panne',confirme,{mail:'panne'},["Touche « Réessayer »."]);
S(P,'oublie','Mot de passe oublié','mot-de-passe-oublie',()=>({...connexion(),apres(){clavier();E.ouvert||PF.gestes.oubli();E.ouvert=1}}),{},["Toujours une fenêtre par-dessus la connexion. Écris une adresse, puis « Envoyer le lien »."]);
S(P,'oublie-envoye','Lien envoyé','mot-de-passe-envoye',()=>({...connexion(),apres(){clavier();E.ouvert||envoye();E.ouvert=1}}),{},["La même réponse, que l'adresse soit connue ou non."]);
S(P,'nouveau','Mot de passe temporaire','nouveau-mot-de-passe',nouveau,{},["Les mêmes règles qui se cochent que dans l'inscription. Pas de retour possible : il faut le changer, comme aujourd'hui."]);
S(P,'nouveau-lien','Par le lien reçu','nouveau-lien',nouveau,{recup:1},["Avec une sortie vers la connexion."]);
S(P,'nouveau-perime','Lien périmé','nouveau-lien-perime',nouveau,{recup:1,perime:2,mdp:'MotDePasse2026',mdp2:'MotDePasse2026'},["Le message est en haut, en or : il y a quelque chose à faire."]);
S(P,'nouveau-code','Avec un code de sécurité','nouveau-code',nouveau,{code2:1,mdp:'MotDePasse2026',mdp2:'MotDePasse2026'},["Touche « Enregistrer mon mot de passe » : le code est demandé, comme aujourd'hui."]);
})();
