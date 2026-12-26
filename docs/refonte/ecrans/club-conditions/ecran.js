/* Choix du club (27), Nouvelles conditions (28), Textes légaux (32). Le choix du club reprend les étapes validées de l'inscription. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
const CLUB='Étoile Sportive de Valbrume-Tilleuls';
const VIDE={mode:'join',code:'',lien:0,club:'',court:'',prenom:'Karim',nom:'Benali',age:'',cgu:0,contrat:0,refus:0,jamais:0,texte:'cgu',seul:1};
let E={},attente=0;
const net=t=>String(t).replace(/&/g,'&amp;').replace(/"/g,'&quot;').replace(/</g,'&lt;').trim();
const nc=t=>t.replace(/lis-les|accepte-les|e-mail|crée-le/g,m=>`<span class="cx-nc">${m}</span>`);
const jour=v=>{const [a,m,j]=v.split('-');return`${+j} ${['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'][m-1]} ${a}`};
const patiente=(b,mot,puis)=>{b.disabled=true;b.classList.add('cx-occupe');b.innerHTML=`<i class="cx-tour"></i>${mot}`;clearTimeout(attente);attente=setTimeout(puis,900)};
const manque=(k,t)=>{const c=$(`[data-g=${k}]`,stage());if(!c)return;const v=$('.faute',c);if(v)v.remove();if(!t)return;const n=document.createElement('p');n.className='faute';n.setAttribute('role','alert');n.textContent=t;c.append(n);PF.anime(n,[{opacity:0,translate:'0 -6px'},{opacity:1,translate:'0 0'}],{duration:260});c.scrollIntoView({block:'nearest'})};
const garde=()=>{for(const k of ['code','club','court','prenom','nom']){const i=$(`#c-${k}`,stage());if(i)E[k]=i.value.trim()}};

/* ================= l'âge et l'accord : les mêmes bulles que dans l'inscription ================= */
const radio=(v,t)=>`<button class="coche" data-f="age" data-v="${v}" role="radio" aria-checked="${E.age===v}" type="button"><span>${t}</span><i>${ico('check')}</i></button>`;
const case_=(k,t)=>`<button class="coche" data-f="accepte" data-v="${k}" role="checkbox" aria-checked="${!!E[k]}" type="button"><span>${t}</span><i>${ico('check')}</i></button>`;
const lire=(...L)=>`<div class="cx-lire">${L.map(([k,t])=>`<button class="lien" data-f="lire" data-v="${k}" type="button">${t}</button>`).join('')}</div>`;
const age=()=>PF.bulle('Ton âge',`<div class="dans"><div class="cx-choix" data-g="age" role="radiogroup" aria-label="Ton âge">${radio('15','J’ai 15 ans ou plus')}${radio('13','J’ai 13 ou 14 ans. J’atteste que mon parent (ou tuteur légal) m’autorise à utiliser l’appli et a lu les conditions')}</div><p>L’appli est interdite aux moins de 13 ans.</p></div>`);
const accord=()=>PF.bulle('Les conditions',`<div class="dans"><div class="cx-choix" data-g="cgu">${case_('cgu','J’accepte les conditions d’utilisation et la politique de confidentialité')}</div>${lire(['cgu','Lire les conditions'],['confidentialite','Lire la politique de confidentialité'])}</div>`);
PF.geste('age',b=>{E.age=b.dataset.v;$$('[role=radio]',b.parentNode).forEach(n=>n.setAttribute('aria-checked',n===b));manque('age')});
PF.geste('accepte',b=>{const k=b.dataset.v;E[k]=E[k]?0:1;b.setAttribute('aria-checked',!!E[k]);manque(k)});
const complet=mot=>{['age','cgu','contrat'].forEach(k=>manque(k));let ok=1;
 if($('[data-g=contrat]',stage())&&!E.contrat){manque('contrat','Coche cette case pour créer le club.');ok=0}
 if(!E.cgu){manque('cgu',mot);ok=0}if(!E.age){manque('age','Indique si tu as 15 ans ou plus.');ok=0}return ok};

/* ================= Choix du club, en trois étapes ================= */
const cree=()=>E.mode==='create';
const etape=(n,corps,retour,bouton='Continuer')=>({menu:null,titre:'Ton club',retour,
 corps:`<p class="cx-pas">Étape ${n} sur 3</p><div class="pas-a-pas" aria-hidden="true">${[1,2,3].map(i=>`<i${i<=n?' class="fait"':''}></i>`).join('')}</div>${corps}`,
 bas:`<button class="rouge" data-f="suite${n}" type="button">${bouton}</button>`,
 apres(F){const c=$('#c-code',F);if(c)c.autocapitalize='characters';if(E.pas<n)PF.anime($$('.fait',F).pop(),[{transform:'translateX(-50%) scaleX(0)'},{transform:'none'}],{duration:450});E.pas=n}});
const sortie=()=>'<div class="cx-centre"><button class="lien" data-f="sortir" type="button">Se déconnecter</button></div>';
const etape1=()=>etape(1,'<div class="cx-logo petit" role="img" aria-label="Petit Filet"></div>'
 +PF.bulle('',`<div class="dans"><p>${nc('Rejoins ton club ou crée-le.')} Un compte = un seul club&nbsp;: pour jouer dans un autre club, crée un second compte.</p><div class="cx-suite">${PF.onglets([['join','Rejoindre un club'],['create','Créer un club']],E.mode,'mode','seg','Rejoindre ou créer')}</div><div class="cx-suite">`
 +(cree()?PF.champ({id:'club',nom:'Nom du club',valeur:net(E.club)})+PF.champ({id:'court',nom:'Nom court (facultatif)',valeur:net(E.court)})
  :PF.champ({id:'code',nom:'Code d’invitation du club',valeur:net(E.code),aide:E.lien?'':'Un responsable du club te le donne, ou t’envoie le lien d’inscription.'}))+'</div></div>')+sortie());
PF.geste('mode',b=>{garde();E.mode=b.dataset.v;PF.redessine()});
PF.geste('sortir',()=>PF.toast('Tu es déconnecté : l’écran Connexion s’ouvre, comme aujourd’hui.'));
PF.geste('suite1',()=>{garde();let ok=1;const dit=(k,t)=>{PF.faute(k,t);ok=0};
 if(cree()){PF.faute('club');PF.faute('court');if(E.court.length>12)dit('court','Le nom court ne doit pas dépasser 12 caractères.');if(E.club.length<2||E.club.length>80)dit('club',E.club?'Le nom du club doit compter entre 2 et 80 caractères.':'Écris le nom du club.')}
 else{E.code=E.code.toUpperCase().replace(/[\s-]/g,'');PF.faute('code');if(!/^[A-Z2-9]{8,12}$/.test(E.code))dit('code','Saisis le code d’invitation de ton club : 8 à 12 lettres ou chiffres.')}
 if(ok)PF.page(etape2,1)});
const etape2=()=>etape(2,PF.bulle('Toi',`<div class="dans">${PF.champ({id:'prenom',nom:'Prénom',valeur:net(E.prenom),remplir:'given-name'})}${PF.champ({id:'nom',nom:'Nom',valeur:net(E.nom),remplir:'family-name'})}</div>`),()=>{garde();PF.page(etape1,-1)});
PF.geste('suite2',()=>{garde();let ok=1;for(const [k,t] of [['nom','ton nom'],['prenom','ton prénom']]){PF.faute(k);if(E[k].length<2){PF.faute(k,`Écris ${t}.`);ok=0}}if(ok)PF.page(etape3,1)});
const etape3=()=>etape(3,age()+accord()+(cree()?PF.bulle('Au nom du club',`<div class="dans"><div class="cx-choix" data-g="contrat">${case_('contrat','J’agis au nom du club, j’ai le pouvoir de l’engager, et j’accepte pour lui les conditions d’abonnement et l’accord sur les données des membres')}</div>${lire(['cgv','Lire les conditions d’abonnement'],['donnees-club','Lire l’accord sur les données'])}</div>`):''),()=>PF.page(etape2,-1),cree()?'Créer mon club':'Rejoindre le club');
PF.geste('suite3',b=>{if(!complet('Coche cette case pour continuer.'))return;
 patiente(b,'En cours…',()=>{if(E.refus){E.refus=0;PF.page(etape1,-1);PF.faute('code','Code d’invitation inconnu.')}else{PF.redessine();PF.toast(cree()?'Ouvre l’accueil de ton club, comme aujourd’hui.':'Ouvre l’écran d’attente, le temps qu’un admin valide, comme aujourd’hui.')}})});

/* ================= Nouvelles conditions ================= */
const conditions=()=>({menu:null,titre:E.jamais?'Avant de commencer':'Les conditions ont changé',
 corps:PF.bulle('',`<div class="dans"><p>${nc(E.jamais?'Pour utiliser l’application, lis les conditions d’utilisation et la politique de confidentialité, puis accepte-les.':'Les conditions d’utilisation ou la politique de confidentialité ont été mises à jour. Pour continuer à utiliser l’application, lis-les et accepte la nouvelle version.')}</p><p class="tl-d">Version du ${jour('2026-12-11')}</p></div>`)
 +age()+accord()
 +PF.bulle('Tu ne veux pas accepter&nbsp;?',`<div class="dans"><p>Tu peux supprimer ton compte, ou simplement te déconnecter.</p><div class="gr2"><button class="noir" data-f="sortir" type="button">Me déconnecter</button><button class="noir" data-f="supprime" type="button">Supprimer mon compte</button></div></div>`),
 bas:'<button class="rouge" data-f="accepter" type="button">Accepter et continuer</button>'});
PF.geste('accepter',b=>{if(complet('Coche cette case pour continuer.'))patiente(b,'Accepter et continuer',()=>{PF.redessine();PF.toast('Ouvre l’accueil, comme aujourd’hui.')})});
PF.geste('supprime',()=>{PF.ouvre(`<h2>Supprimer ton compte&nbsp;?</h2><p>Ton compte, ta photo, tes pronostics et tes préférences seront effacés. Dans l’historique des matchs déjà joués, ton nom est remplacé par «&nbsp;Ancien joueur&nbsp;»&nbsp;; tes statistiques restent. Cette action est définitive.</p><div class="cx-suite">${PF.champ({id:'mot',nom:'Écris SUPPRIMER'})}</div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="efface" type="button" disabled>Supprimer mon compte</button></div>`);$('#c-mot',stage()).autocapitalize='characters'});
addEventListener('input',e=>{if(e.target.id==='c-mot')$('.voile .rouge',stage()).disabled=e.target.value.trim().toUpperCase()!=='SUPPRIMER'});
PF.geste('efface',()=>{PF.ferme();PF.toast('Ton compte est supprimé : l’écran Connexion s’ouvre, comme aujourd’hui.')});

/* ================= Textes légaux ================= */
/* les lignes qui commencent par « • » deviennent une vraie liste */
const paras=L=>{let h='',ul=0;for(const p of L){const pt=p.startsWith('• ');if(pt!==!!ul){h+=pt?'<ul>':'</ul>';ul=pt}const t=nc(net(pt?p.slice(2):p)).replace(/ ([:;!?»])/g,'&nbsp;$1').replace(/« /g,'«&nbsp;').replace('+1 650 319 8930','+1&nbsp;650&nbsp;319&nbsp;8930').replace(/\n/g,'<br>');h+=pt?`<li>${t}</li>`:`<p>${t}</p>`}return h+(ul?'</ul>':'')};
const texte=()=>{const d=TEXTES.find(x=>x.k===E.texte),retour=E.seul?1:()=>{const [e,y]=E.dou;E.seul=1;PF.page(e,-1);$('.fc',stage()).scrollTop=y};
 if(!d)return{menu:null,titre:'Document introuvable',retour,centre:1,corps:`<section class="bloc seule">${ico('document')}<p>Ce document n’existe pas.</p><button class="noir" data-f="retour" type="button">Revenir</button></section>`};
 return{menu:null,titre:d.t,retour,corps:d.s.map(([t,L])=>PF.bulle(net(t),`<div class="dans tl">${paras(L)}</div>`)).join('')
 +`<p class="tl-v">Version du ${jour(d.v)}</p>`+PF.bulle('Les autres textes',`<ul class="lignes">${TEXTES.filter(x=>x!==d).map(x=>PF.ligne({nom:x.t,f:'autre',v:x.k})).join('')}</ul>`)}};
PF.geste('lire',b=>{E.dou=[E.ecran,$('.fc',stage()).scrollTop];E.seul=0;E.texte=b.dataset.v;PF.page(texte,1)});
PF.geste('autre',b=>{E.texte=b.dataset.v;PF.page(texte,1)});

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){clearTimeout(attente);E={...VIDE,...plus,ecran}}});
const A='Choix du club',B='Nouvelles conditions',C='Textes légaux',P={code:'ABCDEFGH'};
S(A,'choix','Rejoindre un club','choix',etape1,{},["On arrive ici quand on est connecté sans avoir de club.","Les mêmes petites étapes que l'inscription déjà validée : ton club, ton nom, les conditions.","« Se déconnecter » reste la seule façon de sortir, comme aujourd'hui."]);
S(A,'choix-lien','Arrivé par le lien du club','choix',etape1,{...P,lien:1},["Le code est déjà rempli."]);
S(A,'choix-creer','Créer un club','choix-creer',etape1,{mode:'create'},["Le nom du club remplace le code."]);
S(A,'choix-toi','Étape 2 : toi','choix',etape2,P,["Le nom est repris du compte quand on le connaît. Il reste à vérifier."]);
S(A,'choix-fin','Étape 3 : âge et conditions','choix',etape3,P,["Touche « Rejoindre le club » sans rien cocher : le message vient sous ce qui manque."]);
S(A,'choix-fin-club','Étape 3 : pour un club','choix-creer',etape3,{mode:'create',club:CLUB},["Une bulle de plus : l'accord donné au nom du club."]);
S(A,'choix-refuse','Code refusé','choix-erreur',etape3,{...P,age:'15',cgu:1,refus:1},["Touche « Rejoindre le club » : on revient au code, qui dit pourquoi."]);
S(B,'conditions','Les conditions ont changé','conditions',conditions,{age:'15'},["Quatre sujets, quatre bulles : ce qui change, ton âge, l'accord, et le refus.","L'âge déjà donné est repris, comme aujourd'hui.","Le bouton n'est plus gris : si on le touche trop tôt, il dit ce qui manque.","« Lire les conditions » ouvre le vrai texte, et la flèche ramène ici sans rien perdre."]);
S(B,'premiere-fois','Première connexion','premiere-fois',conditions,{jamais:1},["Le même écran, avec les mots de la première fois."]);
S(B,'supprimer','Supprimer mon compte','supprimer',()=>({...conditions(),apres(){E.vu||PF.gestes.supprime();E.vu=1}}),{},["Le bouton rouge ne s'allume qu'une fois SUPPRIMER écrit, comme aujourd'hui. Il dit maintenant ce qu'il supprime."]);
for(const [k,t,av,d] of [['cgu','Conditions d’utilisation','texte-cgu',["Chaque chapitre a sa bulle, son titre reste visible. Les mots n'ont pas changé.","La date de version s'écrit en entier, en bas. Les autres textes sont dans une liste."]],['confidentialite','Confidentialité','texte-confidentialite',["Le texte le plus long. Les points deviennent de vraies listes."]],['cgv','Abonnement des clubs','',["Même présentation."]],['donnees-club','Accord sur les données','texte-donnees-club',["Le titre le plus long passe à la ligne au lieu de rapetisser."]],['mentions','Mentions légales','',["Les coordonnées sont fausses dans cette maquette, exprès."]]])S(C,'texte-'+k,t,av,texte,{texte:k},d);
S(C,'texte-rien','Texte introuvable','texte-rien',texte,{texte:'?'},["Un lien mort : une phrase et un bouton pour revenir."]);
/* savoir d'où on vient quand on ouvre un texte */
const page=PF.page;PF.page=(e,s)=>{if(e!==texte)E.ecran=e;return page(e,s)};
})();
