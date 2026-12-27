/* Badges, côté administrateur (17) : les listes, la fiche d'un badge, son seuil, le décerner, en créer un. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={};
/* nom, ce qu'il faut faire, seuil */
const B0={boulette:['La Boulette','Envoyer involontairement le ballon dans les cages de sa propre équipe.'],boucher:['Le Boucher','Commettre une faute entraînant un penalty pour l’équipe adverse.'],plongeur:['Le Plongeur','Subir une faute dans la surface permettant à son équipe d’obtenir un penalty.'],
 clutch:['Clutch','Marquer dans les dernières minutes le but qui offre définitivement la victoire à son équipe.'],
 gardien:['Gardien','Exercer officiellement la fonction de gardien du club.'],
 gachette:['Première gâchette','Marquer 5 buts au cours d’une même saison.',5],finisseur:['Finisseur','Marquer 10 buts au cours d’une même saison.',10],artilleur:['Artilleur','Marquer 20 buts au cours d’une même saison.',20],goleador:['Goleador','Marquer 30 buts au cours d’une même saison.',30]};
const FAM=['gachette','finisseur','artilleur','goleador'];
const GENS=['Adam Keller','Driss Amrani','Hugo Lefort','Karim Benali','Lucas Perrin','Maximilien de la Roche-Vauvert','Théo Marchand','Yanis Costa'],GARDIENS=['Lucas Perrin'];
const ini=n=>{const m=n.split(' ');return m[0][0]+m[m.length-1].split('-')[0][0]};
const emb=(k,cl='')=>`<img class="bd ${cl}" src='${window.EMBLEMES[E.b[k].img||k]}' alt="">`;
const ligne=(k,ici)=>`<li><${ici===undefined?'button data-f="badge" data-v="'+k+'" type="button"':'div'} class="ligne${ici?' ici':''}">${emb(k)}<span><strong>${E.b[k][0]}</strong><small>${E.b[k][1]}</small></span>${ici===undefined?ico('suiv','va'):ici?'<em>Celui-ci</em>':''}</${ici===undefined?'button':'div'}></li>`;
const liste=(t,L)=>L.length?PF.bulle(t,`<ul class="lignes ba-l">${L.map(k=>ligne(k)).join('')}</ul>`):'';

/* ================= les trois onglets ================= */
const page=()=>({titre:'Badges',retour:()=>E.nom||E.desc||E.img?PF.question('Quitter sans créer le badge&nbsp;?','Ce que tu as saisi sera perdu.','Quitter',()=>{E.nom=E.desc='';E.img=0;PF.toast('Ouvre l’écran d’avant, comme aujourd’hui.')},'Rester'):PF.toast('Ouvre l’écran d’avant, comme aujourd’hui.'),
 corps:PF.onglets([['mysteres','Mystères'],['communs','Communs'],['creer','Créer']],E.o,'onglet','og','Badges')
 +(E.o==='mysteres'?liste('À décerner toi-même',E.main)+liste('Décernés automatiquement',['clutch'])
 :E.o==='communs'?liste('Rôle',['gardien'])+liste('Buts dans la saison',FAM)
 :PF.bulle('Image',`<div class="ba-d"><span class="ba-neuf">${emb('neuf')}${E.img?`<i>${ico('photo')}</i>`:''}<b></b></span><div><button class="noir" data-f="image" type="button">${E.img?'Changer l’image':'Choisir une image'}</button><p class="faute" id="f-image"></p></div></div>`)
  +PF.bulle('Texte',`<div class="dans ba-champs">${PF.champ({id:'nom',nom:'Nom du badge',valeur:E.nom,remplir:'off'})}${PF.champ({id:'desc',nom:'Description',valeur:E.desc,remplir:'off',aide:'Ce qu’il faut faire pour le gagner. Facultatif.'})}</div>`)),
 bas:E.o==='creer'?'<button class="rouge" data-f="cree" type="button">Créer le badge</button>':'',
 apres(F){if(E.o==='creer')ecrit()}});
const ecrit=()=>{const b=$('.ba-neuf b',stage()),n=PF.net(E.nom);b.textContent=n;b.classList.toggle('long',n.length>14)};
PF.geste('onglet',b=>{if(E.o===b.dataset.v)return;E.o=b.dataset.v;PF.redessine();$('.fc',stage()).scrollTop=0});
addEventListener('input',e=>{const c=e.target.closest&&e.target.closest('.ba-champs .champ');if(!c)return;E[c.dataset.c]=e.target.value;PF.faute(c.dataset.c,'');if(c.dataset.c==='nom')ecrit()});
PF.geste('image',()=>{E.img=1;PF.redessine();PF.toast('Tu choisis et recadres l’image, comme aujourd’hui.')});
PF.geste('cree',()=>{const n=PF.net(E.nom);PF.faute('nom',n?'':'Donne un nom au badge.');$('#f-image').textContent=E.img?'':'Choisis d’abord une image.';if(!n||!E.img)return;
 const k='neuf'+Object.keys(E.b).length;E.b[k]=Object.assign([n,PF.net(E.desc)||'Sans description.'],{img:'neuf'});E.main=[k,...E.main];E.nom=E.desc='';E.img=0;E.o='mysteres';PF.redessine();$('.fc',stage()).scrollTop=0;PF.toast(`Badge «&nbsp;${n}&nbsp;» créé.`.replace(/&nbsp;/g,'\u00a0'))});

/* ================= un badge ================= */
const n=()=>E.a[E.k]||[];
const combien=()=>{const c=n().length;return!c?'Encore décerné à personne.':c===1?'Déjà décerné à 1 personne.':`Déjà décerné à ${c} personnes.`};
const fiche=()=>{const b=E.b[E.k],fam=FAM.includes(E.k);return{titre:b[0],retour:()=>PF.page(page,-1),
 corps:`<section class="bloc bu ba-d">${emb(E.k,'grand_')}<div><p>${b[1]}</p><p>${combien()}</p></div></section>`
 +PF.bulle('Modifier',`<ul class="lignes">${PF.ligne({ico:'modifier',nom:'Nom et descriptif',f:'texte'})}${PF.ligne({ico:'photo',nom:'Image du badge',f:'ailleurs',v:'le choix de l’image et son recadrage'})}${fam?PF.ligne({ico:'trophy',nom:'Nombre à atteindre',etat:String(b[2]),f:'seuil'}):''}</ul>`)
 +(fam?PF.bulle('Tous les paliers',`<ul class="lignes ba-l">${FAM.map(k=>ligne(k,k===E.k)).join('')}</ul>`):''),
 bas:'<button class="rouge" data-f="decerne" type="button">Décerner ce badge</button>'}};
PF.geste('badge',b=>{E.k=b.dataset.v;PF.page(fiche,1)});
PF.geste('texte',()=>PF.ouvre(`<h2>Nom et descriptif</h2>${PF.champ({id:'tnom',nom:'Nom',valeur:E.b[E.k][0],remplir:'off'})}${PF.champ({id:'tdesc',nom:'Descriptif',valeur:E.b[E.k][1],remplir:'off'})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="texteOk" type="button">Enregistrer</button></div>`,1));
PF.geste('texteOk',()=>{const t=PF.net(PF.valeur('tnom'));PF.faute('tnom',t?'':'Donne un nom au badge.');if(!t)return;E.b[E.k][0]=t;E.b[E.k][1]=PF.net(PF.valeur('tdesc'));PF.ferme();PF.redessine();PF.toast('Badge mis à jour.')});
/* le seuil reste entre ses voisins : on le dit avant, pas après */
const bornes=()=>{const i=FAM.indexOf(E.k);return[i?E.b[FAM[i-1]][2]+1:1,i<FAM.length-1?E.b[FAM[i+1]][2]-1:10000]};
PF.geste('seuil',()=>{const[a,z]=bornes();PF.ouvre(`<h2>Nombre à atteindre</h2><p>Plus bas, ceux qui l’atteignent gagnent le badge tout de suite. Plus haut, personne ne perd un badge déjà gagné.</p>${PF.champ({id:'seuil',nom:'Buts dans la saison',valeur:String(E.b[E.k][2]),clavier:'numeric',remplir:'off',aide:z<10000?`Entre ${a} et ${z}, à cause des paliers voisins.`:`${a} ou plus, à cause du palier d’avant.`})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="seuilOk" type="button">Enregistrer</button></div>`,1)});
PF.geste('seuilOk',()=>{const[a,z]=bornes(),t=PF.valeur('seuil').trim(),v=/^\d+$/.test(t)?+t:0;const f=v>=a&&v<=z?'':z<10000?`Choisis un nombre entre ${a} et ${z}.`:`Choisis un nombre à partir de ${a}.`;PF.faute('seuil',f);if(f)return;E.b[E.k][2]=v;PF.ferme();PF.redessine();PF.toast(`Nouveau nombre à atteindre : ${v}.`)});

/* ================= le décerner ================= */
const reste=()=>(E.k==='gardien'?GARDIENS:GENS).filter(p=>!n().includes(p));
const plat=t=>t.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
const gens=()=>{const L=reste().filter(p=>plat(p).includes(plat(E.q||'')));return L.length?`<ul class="lignes ba-j">${L.map(p=>`<li><button class="ligne" data-f="donne" data-v="${p}" type="button">${PHOTO(p,ini(p))}<span>${p}</span><em>Décerner</em></button></li>`).join('')}</ul>`:`<div class="dans"><p>${E.k==='gardien'?'Aucun gardien trouvé.':'Aucune personne trouvée.'}</p></div>`};
const decerne=()=>({titre:`Décerner ${E.b[E.k][0]}`,retour:()=>PF.page(fiche,-1),centre:!reste().length,
 corps:!reste().length?`<section class="bloc seule">${ico('trophy')}<h2 class="cx-t">${E.k==='gardien'?'Tous les gardiens ont déjà ce badge':'Tout le monde a déjà ce badge'}</h2><p>Il n’y a plus personne à qui le décerner.</p></section>`
 :`<section class="bloc bu ba-d">${emb(E.k)}<div><p>${E.b[E.k][1]}</p><p>${combien()} La liste montre les autres.</p></div></section>`.replace(n().length?'':' La liste montre les autres.','')
 +PF.bulle('À qui&nbsp;?'.replace('&nbsp;','\u00a0'),`<div class="dans ba-q">${PF.champ({id:'q',nom:'Rechercher',valeur:E.q||'',remplir:'off'})}</div><div class="ba-g">${gens()}</div>`)});
PF.geste('decerne',()=>{E.q='';PF.page(decerne,1)});
addEventListener('input',e=>{if(e.target.closest&&e.target.closest('.ba-q')){E.q=e.target.value;$('.ba-g',stage()).innerHTML=gens()}});
PF.geste('donne',b=>{const p=b.dataset.v;PF.question(`Décerner «&nbsp;${E.b[E.k][0]}&nbsp;»&nbsp;?`,`${p} recevra ce badge. Une fois décerné, il ne pourra plus lui être retiré.`,'Décerner le badge',()=>{E.a[E.k]=[...n(),p];PF.redessine();PF.toast(`Badge décerné à ${p}.`)})});

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){E={o:'mysteres',nom:'',desc:'',main:['boulette','boucher','plongeur'],b:{...JSON.parse(JSON.stringify(B0)),neuf:['','']},a:{finisseur:['Karim Benali'],boulette:['Yanis Costa','Hugo Lefort'],gardien:GARDIENS},...plus}}});
S('Les listes','mysteres','Badges mystères','badges-mysteres',page,{},['Une seule rangée d’onglets : tes badges et les automatiques sont l’un sous l’autre.','Plus d’appareil photo sur chaque ligne : l’image se change dans la fiche du badge.']);
S('Les listes','communs','Badges communs','badges-communs',page,{o:'communs'},['Les badges qui comptent la même chose sont ensemble.']);
S('Un badge','badge','Fiche d’un badge','badges-fiche',fiche,{k:'finisseur'},['Un seul bouton rouge : décerner le badge. Le reste est rangé dans « Modifier ».','Les nombres permis sont écrits avant que tu te trompes.']);
S('Un badge','decerner','Décerner un badge','badges-decerner',decerne,{k:'boulette'},['La photo du joueur est à côté de son nom.','Tu confirmes toujours : un badge décerné ne se retire pas.']);
S('Un badge','decerne-a-tous','Tout le monde l’a déjà','badges-decerner',decerne,{k:'gardien'},['Une liste vide dit pourquoi elle est vide.']);
S('Créer','creer','Créer un badge','badges-creer',page,{o:'creer'},['Le nom s’écrit sur le badge pendant que tu le tapes.','S’il manque quelque chose, c’est écrit à l’endroit concerné.']);
})();
