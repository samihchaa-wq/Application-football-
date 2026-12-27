/* Récap et Ballon d'or (6) : le bilan de l'année, écran par écran, puis la cérémonie (vote et résultats). */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage'),AN=2027;
let E={};
const s=(n,m)=>`${n} ${m}${n>1?'s':''}`,rang=(r,n)=>`${r===1?'1er':r+'e'} sur ${n}`;
/* le haut : où j'en suis, le titre, fermer. Le reste de la page défile dessous si besoin */
const haut=(F,barre,titre,son)=>{F.insertAdjacentHTML('afterbegin',`<header class="rc-haut">${barre}<div class="rc-t"><h1>${titre}</h1>${son?`<button class="act" data-f="son" type="button" aria-label="${E.muet?'Remettre la musique':'Couper la musique'}">${ico(E.muet?'rc-muet':'rc-son')}</button>`:''}<button class="act" data-f="ferme" type="button" aria-label="Fermer">${ico('rc-fermer')}</button></div></header>`)};
PF.geste('ferme',()=>PF.toast('Referme et revient en arrière, comme aujourd’hui.'));
PF.geste('son',b=>{E.muet=!E.muet;b.innerHTML=ico(E.muet?'rc-muet':'rc-son');b.setAttribute('aria-label',E.muet?'Remettre la musique':'Couper la musique');PF.toast(E.muet?'Musique coupée.':'Musique remise.')});

/* ================= le récap ================= */
const chiffre=t=>`<p class="rc-n${t.length>3?' long':''}" aria-label="${t}">${[...t].map(c=>`<span aria-hidden="true"><i>${c===' '?'&nbsp;':c}</i></span>`).join('')}</p>`;
const bas=(phrase,r)=>`<div class="rc-b">${r?`<b class="rc-r">${r}</b>`:''}<p>${phrase}</p></div>`;
const nombre=(titre,ic,n,phrase,r)=>({titre,ic,h:chiffre(n)+bas(phrase,r)});
const rien=(titre,ic,quoi,phrase)=>({titre,ic,h:`<p class="rc-v">${quoi}</p>`+bas(phrase)});
const joueur=(titre,L,nom,phrase)=>({titre,h:`<div class="rc-j n${L.length}">${L.map(([n,i])=>PHOTO(n,i)).join('')}</div><p class="rc-nom">${nom}</p>`+bas(phrase)});
const KA=['Karim','KA'],GA=['Gaël','GA'],HU=['Hugo','HU'],CO=['Corentin','CO'];
const terrain=`<svg viewBox="0 0 250 333" aria-hidden="true"><path d="M1 1h248v331H1zM1 166.500h248M53 1v52h144V1M53 332v-52h144v52"/><circle cx="125" cy="166.500" r="33"/></svg>`;
const POSTES=[[62,50,9,'Attaquant'],[24,14,20,'Ailier'],[14,50,26.5,'Milieu offensif']];
const poste={titre:'Ton poste',h:`<div class="rc-p">${terrain}${POSTES.map(([p,x,y,n])=>`<b class="${p>50?'gd':''}" style="left:${x}%;top:${y}%" aria-label="${n} : ${p} %">${p} %</b>`).join('')}</div><p class="rc-plus"><small>Le plus souvent</small>Attaquant</p>`+bas('3 postes différents. Couteau suisse.',rang(2,19))};
const BADGES=[['gachette','Première gâchette'],['fidele','Fidèle'],['triple','Triplé'],['confirme','Buteur confirmé']];
const badges={titre:'Tes badges',h:chiffre('4')+`<ul class="rc-bg">${BADGES.map(([k,n])=>`<li><img src=${EMBLEMES[k]} alt="">${n}</li>`).join('')}</ul>`+bas('Décrochés cette année, du premier au dernier.')};
const ONZE=[[['Rayan','RA',75],['Karim','KA',77],['Corentin','CO',71]],[['Hugo','HU',70],['Margaux','MA',71]],[['Pierre-Emmanuel','PI',71]],[['Théo','TH',67],['Gaël','GA',67],['Samba','SA',64],['Tiago','TI',63]],[['Yanis','YA',61]]];
const onze={titre:'Onze type, 4-3-3',h:`<div class="rc-o">${terrain.replace('<svg','<svg preserveAspectRatio="none"')}${ONZE.map(l=>`<div>${l.map(([n,i,p])=>`<p class="${n==='Karim'?'moi':''}">${PHOTO(n,i)}<span>${n}</span><b>${p} %</b></p>`).join('')}</div>`).join('')}</div><div class="rc-b"><p>L’équipe de l’année<small>Basée sur les taux de victoire</small></p></div>`};
const FICHE=[['Matchs joués','21','3e'],['Réactivité','6 h 30','2e'],['Poste','Attaquant'],['Buts','9','4e'],['Homme du match','2','3e'],['Polyvalence','3 postes','2e'],['Bilan','12 V, 4 N, 5 D'],['Pourcentage de victoires','57 %','5e'],['Sans encaisser','8','1er'],['Badges','4'],['Plus longue série','9 matchs','2e'],['Duo gagnant','Gaël'],['Ton Homme du match','Corentin'],['Ton premier supporter','Hugo'],['Onze type','Attaquant']];
const fiche={titre:'Ta fiche de l’année',h:`<section class="rc-f"><header><small>Étoile Sportive de Valbrume-Tilleuls, ${AN}</small><h2>Mon année</h2></header><dl>${FICHE.map(([a,b,c=''])=>`<div><dt>${a}</dt><dd>${b}</dd><dd class="rg">${c}</dd></div>`).join('')}</dl><p>Karim</p></section>`,bas:`<button class="rouge" data-f="ailleurs" data-v="le partage du téléphone" type="button">${ico('rc-partage')}Partager mon année</button>`};
const PLEIN=[
 ['debut',{titre:'Ton année',h:`<div class="rc-j n1">${PHOTO(...KA)}</div>${chiffre(String(AN))}`+bas('Karim, c’est l’heure du bilan.')}],
 ['matchs',nombre('Matchs joués','rc-feuille','21','Autant de feuilles de match à ton nom.',rang(3,19))],
 ['victoires',nombre('Victoires avec toi','rc-coupe','12','4 nuls, 5 défaites. Quand tu es là, ça se joue.')],
 ['pourcentage',nombre('Pourcentage de victoires','rc-courbe','57 %','De victoires quand tu joues.',rang(5,14))],
 ['buts',nombre('Buts','rc-ballon','9','Autant de fois où tu as fait lever le banc.',rang(4,19))],
 ['passes',nombre('Passes décisives','rc-passe','6','Le but, c’est lui. La passe, c’est toi.',rang(2,19))],
 ['homme',nombre('Homme du match','rc-etoile','2','Ça se remarque, quand tu joues.',rang(3,19))],
 ['cage',nombre('Matchs sans encaisser','rc-bouclier','8','La cage est restée fermée. Merci le mur.',rang(1,19))],
 ['poste',poste],
 ['delai',nombre('Délai moyen de réponse','','6 h 30','En moyenne, entre l’ouverture des disponibilités et ta réponse.',rang(2,16))],
 ['serie',nombre('Ta plus longue série','rc-feu','9','Matchs d’affilée. 88 % de présence sur l’année.',rang(2,19))],
 ['duo',joueur('Ton duo gagnant',[KA,GA],'Gaël','10 victoires en 15 matchs ensemble. Le tandem qui fait gagner.')],
 ['pronos',nombre('Bons pronostics','rc-tete','12','Sur 18, dont 3 scores exacts. Tu lis le jeu.')],
 ['vote-pour',joueur('Ton Homme du match',[CO],'Corentin','Celui pour qui tu as le plus voté : 5 fois, sur les 19 matchs avec vote.')],
 ['supporter',joueur('Ton premier supporter',[HU],'Hugo','Il a voté 4 fois pour toi, sur les 19 matchs avec vote. Un vrai.')],
 ['badges',badges],['onze',onze],['fiche',fiche]];
const PEU=[
 ['sans-match',rien('Pourcentage de victoires','rc-courbe','Aucun match joué','Il faut au moins une feuille de match pour en calculer un.')],
 ['sans-but',nombre('Buts','rc-ballon','0','Toujours à la recherche du premier.')],
 ['sans-poste',rien('Ton poste','','Jamais aligné au coup d’envoi','Tu n’apparais dans aucune composition de départ.')],
 ['sans-reponse',rien('Réactivité','','Aucune réponse enregistrée','Les disponibilités ouvrent six jours avant chaque match. Réponds vite pour figurer ici.')],
 ['deux-duos',joueur('Tes duos gagnants',[KA,GA,HU],'Gaël et Hugo','Chacun : 10 victoires en 15 matchs ensemble. Les tandems qui font gagner.')],
 ['sans-badge',rien('Tes badges','','Aucun badge cette année','Ils se décrochent en jouant, en marquant, en gardant ta cage inviolée.')]];
const TOUR=['bleu','feu','pelouse','rose','ambre'];
const recap=()=>{const L=E.L,n=L.length,x=L[E.i][1],c=L===PLEIN?(E.i===0||E.i===n-1?'violet':TOUR[(E.i-1)%5]):TOUR[(E.i+2)%5];return{menu:null,
 corps:`<div class="rc-h ${c}" data-f="touche">${x.ic?ico(x.ic,'rc-fond'):''}${E.apercu?'<p class="rc-ap">Aperçu, chiffres d’exemple</p>':''}${x.h}</div>`,bas:x.bas||'',
 apres(F){haut(F,`<div class="rc-seg" role="img" aria-label="Écran ${E.i+1} sur ${n}">${L.map((_,i)=>`<i class="${i<=E.i?'vu':''}"></i>`).join('')}</div>`,x.titre,1);
  /* le chiffre arrive de bas en haut, l'un après l'autre */
  $$('.rc-n i',F).forEach((e,i)=>PF.anime(e,[{transform:'translateY(105%)'},{transform:'none'}],{duration:520,delay:90+i*70,fill:'backwards'}))}}};
const va=d=>{const j=E.i+d;if(j<0||j>=E.L.length)return;E.i=j;PF.page(recap,d)};
/* à droite : la suite. Dans le tiers gauche : l'écran d'avant. Comme aujourd'hui */
PF.geste('touche',(b,e)=>{const r=stage().getBoundingClientRect();va(e.clientX&&e.clientX-r.left<r.width/3?-1:1)});
addEventListener('keydown',e=>{if($('#stage .rc-h')&&!$('#stage .voile')){if(e.key==='ArrowRight')va(1);if(e.key==='ArrowLeft')va(-1)}});
const seul=(ic,t,d)=>()=>({menu:null,centre:1,corps:`<div class="bloc seule">${ic?ico(ic):'<i class="rc-tourne"></i>'}<p>${t}</p>${d?`<p>${d}</p>`:''}</div>`,apres(F){haut(F,'','Mon année')}});

/* ================= la cérémonie ================= */
const G={Yanis:'YA',Hugo:'HU',Théo:'TH',Margaux:'MA',Gaël:'GA',Corentin:'CO',Karim:'KA','Pierre-Emmanuel':'PI'};
const CAT=[['gardien','Meilleur gardien','Celui qui a sauvé le plus de points.',['Yanis','Hugo']],['espoir','Révélation de l’année','La bonne surprise de l’année.',['Théo','Margaux','Gaël']],['ballon','Ballon d’or','Le meilleur joueur de l’année.',['Corentin','Hugo','Karim','Gaël','Pierre-Emmanuel']]];
const RES={gardien:[['Yanis',12,1],['Hugo',4,2]],espoir:[['Théo',6,1],['Margaux',6,1],['Gaël',4,3]],ballon:[['Karim',9,1],['Corentin',5,2],['Gaël',2,3]]};
const barre=f=>`<div class="rc-seg or" role="img" aria-label="${f} sur ${CAT.length}">${CAT.map((_,i)=>`<i class="${i<f?'vu':''}"></i>`).join('')}</div>`;
const nuit=(p,b,t)=>({menu:null,...p,corps:`<div class="rc-c">${p.corps}</div>`,apres(F){haut(F,b,t);p.apres&&p.apres(F)}});
const entree=(t,L,bouton)=>nuit({centre:1,corps:`<div class="rc-i">${ico('rc-coupe')}<h2>${t}</h2>${L.map(x=>`<p>${x}</p>`).join('')}</div>`,bas:bouton},'','');
const accueil=()=>entree(`La cérémonie ${AN}`,E.reserve?['Le vote est réservé aux joueurs qui ont pris part à l’année. Reviens aux résultats !','Vote ouvert jusqu’au 7 janvier']:['3 trophées. Un joueur par catégorie. Ton vote reste secret.','Vote ouvert jusqu’au 7 janvier'],E.reserve?'':'<button class="rouge" data-f="commence" type="button">Voter</button>');
const vote=()=>{const[k,nom,dit,L]=CAT[E.n];return nuit({corps:`<div class="rc-dit"><p>${dit}</p>${L.includes('Karim')?'<p>Tu es nominé : tu ne peux pas voter pour toi.</p>':''}</div>${L.length&&!E.vide?`<div class="rc-g" role="group" aria-label="Nominés">${L.map(n=>`<button data-f="nomme" data-v="${n}" aria-pressed="${E.sel===n}"${n==='Karim'?' disabled':''} type="button">${PHOTO(n,G[n])}<span>${n}${n==='Karim'?' (toi)':''}</span></button>`).join('')}</div>`:'<p class="rc-rien">Aucun candidat dans cette catégorie.</p>'}${E.panne?'<p class="rc-ko" role="alert">Le vote n’a pas pu être enregistré. Réessaie.</p>':''}`,
 bas:`<button class="rouge" data-f="valide" type="button"${E.sel?'':' disabled'}>Valider</button><button class="noir" data-f="passe" type="button">Passer cette catégorie</button>`},barre(E.n+1),nom)};
const fini=()=>{const n=Object.values(E.v).filter(Boolean).length;return nuit({corps:`<div class="rc-dit"><p class="gd">Résultats le 7 janvier.</p><p>${n?12:11} votants sur 19</p></div>`+PF.bulle('Tes votes',`<ul class="lignes">${CAT.map(([k,nom],i)=>`<li><button class="ligne" data-f="modifie" data-v="${i}" type="button">${E.v[k]?PHOTO(E.v[k],G[E.v[k]]):'<i class="av rc-0"></i>'}<span><small>${nom}</small>${E.v[k]||'Pas de vote'}</span>${ico('suiv','va')}</button></li>`).join('')}</ul>`),bas:'<button class="rouge" data-f="ferme" type="button">Terminer</button>'},barre(3),n?'Tu as voté !':'Aucun vote')};
const etape=(n,sens)=>{E.n=n;E.panne=0;if(n>=CAT.length||E.modif){E.modif=0;PF.page(fini,sens);return}E.sel=E.v[CAT[n][0]]||'';PF.page(vote,sens)};
Object.assign(PF.gestes,{
 commence:()=>etape(0,1),
 nomme(b){E.sel=b.dataset.v;E.panne=0;$$('.rc-g button',stage()).forEach(x=>x.setAttribute('aria-pressed',x===b));$('.rouge',stage()).disabled=false},
 valide(){E.v[CAT[E.n][0]]=E.sel;etape(E.n+1,1)},
 passe(){etape(E.n+1,1)},
 modifie(b){E.n=+b.dataset.v;E.sel=E.v[CAT[E.n][0]]||'';E.modif=1;PF.page(vote,-1)},
 resultats(){E.n=0;E.dev=0;PF.page(resultat,1)},
 devoile(){E.dev=1;PF.page(resultat);$$('.rc-w .av,.rc-w h2',stage()).forEach((e,i)=>PF.anime(e,[{opacity:0,transform:'scale(.7)'},{opacity:1,transform:'none'}],{duration:480,delay:i*60,fill:'backwards',easing:'cubic-bezier(.3,1.4,.5,1)'}))},
 suivante(){E.n++;E.dev=0;PF.page(resultat,1)}});
const lesResultats=()=>entree('Les résultats',['16 joueurs ont voté. Place au dévoilement.'],'<button class="rouge" data-f="resultats" type="button">Commencer</button>');
const resultat=()=>{const[k,nom]=CAT[E.n],R=RES[k],W=R.filter(x=>x[2]===1),A=R.filter(x=>x[2]>1),moi=W.some(x=>x[0]==='Karim'),der=E.n===CAT.length-1;
 return nuit({centre:1,corps:E.dev?`<div class="rc-w n${W.length}">${W.map(([n,v])=>`<div>${PHOTO(n,G[n])}<h2>${n}</h2><p>${s(v,'vote')}</p></div>`).join('')}</div>${moi?`<div class="rc-gagne"><img src=${TROPHEES[k]} alt="Badge ${nom} ${AN}"><p>Badge obtenu !</p></div>`:''}${A.length?`<section class="bloc bu rc-a"><ul class="lignes">${A.map(([n,v,r])=>`<li><div class="ligne"><i>${r}</i>${PHOTO(n,G[n])}<span>${n}</span><em>${s(v,'vote')}</em></div></li>`).join('')}</ul></section>`:''}`
  :`<div class="rc-att"><img src=${TROPHEES[k]} alt="Badge ${nom} ${AN}"><p>Le vainqueur est…</p></div>`,
  bas:!E.dev?'<button class="rouge" data-f="devoile" type="button">Dévoiler</button>':der?'<button class="rouge" data-f="ferme" type="button">Terminer</button>':'<button class="rouge" data-f="suivante" type="button">Catégorie suivante</button>'},barre(E.n+1),nom)};
const message=(t)=>()=>nuit({centre:1,corps:`<p class="rc-rien">${t}</p>`},'','Cérémonie');

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){E={i:0,L:PLEIN,muet:0,n:0,sel:'',v:{},...plus}}});
const DIT={debut:['On touche à droite pour avancer, à gauche pour revenir, comme aujourd’hui.','Les couleurs changent toujours d’un écran à l’autre, en plus sombre et unies.'],matchs:['Le titre remonte à côté de la croix : le chiffre a toute la place.','Le classement est écrit normalement, sans majuscules.'],poste:['Les pourcentages se lisent : ils étaient minuscules.'],duo:['Les photos sont grandes, sans rond ni fond.'],badges:['Les vrais badges, et leur nom n’est plus coupé.'],onze:['Chaque joueur a sa photo, son nom et son taux.','Ton taux est sur fond blanc.'],fiche:['Toutes les lignes ont la même taille, lisible une fois partagée.']};
const AV={debut:'opening',matchs:'matches',victoires:'results',pourcentage:'winRate',buts:'goals',passes:'assists',homme:'motm',cage:'cleanSheets',poste:'position',delai:'responsiveness',serie:'streak',duo:'duo',pronos:'predictions','vote-pour':'votedFor',supporter:'fan',badges:'badges',onze:'xi',fiche:'closing'};
PLEIN.forEach(([id,x],i)=>S('Récap',id,x.titre,'recap-'+AV[id],recap,{i},DIT[id]||['Même habit que les autres chiffres.']));
const R='Récap, cas particuliers';
[['sans-match','debut-winRate'],['sans-but',''],['sans-poste','debut-position'],['sans-reponse','debut-responsiveness'],['deux-duos','debut-duo'],['sans-badge','debut-badges']].forEach(([id,a],i)=>S(R,id,['Aucun match','Aucun but','Jamais titulaire','Aucune réponse','Deux duos à égalité','Aucun badge'][i],a?'recap-'+a:'recap-goals',recap,{L:PEU,i},['Les mots d’aujourd’hui.']));
S(R,'apercu','Aperçu du responsable','recap-matches',recap,{i:1,apercu:1},['Le rappel « chiffres d’exemple » reste sur chaque écran.']);
S(R,'attente','Chargement','recap-vide',seul('','Préparation de ton bilan'),{},['Les mots d’aujourd’hui.']);
S(R,'pas-encore','Pas encore de bilan','recap-vide',seul('rc-doc','Pas encore de bilan','Ton bilan apparaîtra à la fin de l’année.'),{},['Les mots d’aujourd’hui.']);
S(R,'panne','Bilan indisponible','recap-panne',seul('rc-nuage','Bilan indisponible','Ton bilan n’a pas pu être chargé. Réessaie plus tard.'),{},['Les mots d’aujourd’hui.']);
const V='Ballon d’or, le vote';
S(V,'vote-accueil','L’entrée','vote-accueil',accueil,{},['Le noir et l’or restent. Le bouton principal est rouge, comme partout.']);
S(V,'vote','Je choisis','vote-ballon',vote,{n:2,v:{espoir:'Théo'}},['Les nominés ont leur photo, sans rond.']);
S(V,'vote-choisi','J’ai choisi','vote-choisi',vote,{n:2,sel:'Corentin',v:{espoir:'Théo'}},['Le choix est en rouge plein, comme partout. Les autres restent bien visibles.']);
S(V,'vote-echec','Pas enregistré','vote-choisi',vote,{n:2,sel:'Corentin',v:{espoir:'Théo'},panne:1},['Le choix est gardé, il suffit de valider à nouveau.']);
S(V,'vote-vide','Aucun nominé','vote-ballon',vote,{n:0,vide:1},['Les mots d’aujourd’hui.']);
S(V,'vote-fini','J’ai voté','vote-fini',fini,{v:{espoir:'Théo',ballon:'Corentin'}},['On touche une ligne pour changer son vote.']);
S(V,'vote-reserve','Je ne peux pas voter','vote-reserve',accueil,{reserve:1},['Les mots d’aujourd’hui.']);
S(V,'aucune','Pas de cérémonie','ceremonie-aucune',message('Pas de cérémonie pour l’instant.'),{},['Les mots d’aujourd’hui.']);
const T='Ballon d’or, les résultats';
S(T,'resultats','L’entrée','resultats-accueil',lesResultats,{},['Même entrée que le vote.']);
S(T,'suspense','Avant de dévoiler','resultats-attente',resultat,{n:2},['Le vrai badge du trophée, tel quel.']);
S(T,'gardien','Un vainqueur','resultats-gardien',resultat,{n:0,dev:1},['La photo du vainqueur est grande, les suivants sont dans une liste.']);
S(T,'egalite','Une égalité','resultats-egalite',resultat,{n:1,dev:1},['Les deux vainqueurs sont côte à côte, à égalité.']);
S(T,'gagne','J’ai gagné','resultats-gagne',resultat,{n:2,dev:1},['Le badge gagné est juste sous ton nom.']);
})();
