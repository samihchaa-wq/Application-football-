/* Licences et dépenses (18) : le total par dépense, puis chaque joueur avec ses paiements. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={};
const ini=n=>{const m=n.split(' ');return m[0][0]+m[m.length-1].split('-')[0][0]};
/* chaque joueur : ce qu'il a payé, dans l'ordre des colonnes (0 = la licence) */
const J=()=>[['Adam Keller',[1,1,1]],['Driss Amrani',[1,1,0]],['Hugo Lefort',[0,0,0]],['Karim Benali',[1,0,0]],['Lucas Perrin',[1,1,1]],['Maximilien de la Roche-Vauvert',[0,0,0]],['Théo Marchand',[1,0,0]],['Yanis Costa',[1,1,0]]];
const ajour=j=>E.d.every((_,i)=>j[1][i]),paye=i=>E.j.filter(j=>j[1][i]).length;
const jauge=i=>`<span class="li-j" aria-hidden="true"><i style="--n:${E.j.length?paye(i)/E.j.length:0}"></i></span>`;
const total=(d,i)=>{const h=`<span>${d}${jauge(i)}</span><em><span data-n="${i}">${paye(i)}</span> sur ${E.j.length}</em>`;return`<li data-cle="d${E.id[i]}">${i?`<button class="ligne" data-f="depense" data-v="${i}" type="button">${h}${ico('suiv','va')}</button>`:`<div class="ligne">${h}<i class="vide_"></i></div>`}</li>`};
const joueur=j=>`<li data-cle="${j[0]}"><div class="li-n">${PHOTO(j[0],ini(j[0]))}<strong>${j[0]}</strong>${ajour(j)?'<em>À jour</em>':''}</div><div class="li-c">${E.d.map((d,i)=>`<button role="checkbox" data-f="paye" data-v="${j[0]}" data-i="${i}" aria-checked="${!!j[1][i]}" aria-label="${d}, ${j[0]}" type="button"><i>${ico('check')}</i>${d}</button>`).join('')}</div></li>`;
const impayes=()=>E.j.filter(j=>!ajour(j));
const page=()=>{if(E.saison===0)return{titre:'Licences et dépenses',retour:1,centre:1,corps:`<section class="bloc seule">${ico('calendar_month')}<h2 class="cx-t">Aucune saison ouverte</h2><p>Les licences se comptent saison par saison. Ouvre d’abord une saison.</p><div class="choix un"><button class="noir" data-f="ailleurs" data-v="les saisons" type="button">Voir les saisons</button></div></section>`};
 if(E.panne)return{titre:'Licences et dépenses',retour:1,centre:1,corps:`<section class="bloc seule">${ico('erreur')}<h2 class="cx-t">Impossible de charger les licences</h2><p>Vérifie ta connexion, puis réessaie.</p><div class="choix un"><button class="rouge" data-f="reessaie" type="button">Réessayer</button></div></section>`};
 const imp=impayes(),L=E.f?imp:E.j;
 return{titre:'Licences et dépenses',retour:1,
 corps:PF.bulle('Payé cette saison',`<ul class="lignes li-r">${E.d.map(total).join('')}</ul><div class="dans"><button class="noir" data-f="ajoute" type="button">${ico('ajouter')}Ajouter une dépense</button></div>`)
 +(E.j.length?PF.onglets([[0,`Tous (${E.j.length})`],[1,`Impayés (${imp.length})`]],E.f,'filtre','og','Joueurs affichés'):'')
 +(L.length?`<section class="bloc bu" aria-label="Joueurs"><ul class="lignes li-p">${L.map(joueur).join('')}</ul></section>`
  :E.j.length?`<section class="bloc seule">${ico('check')}<h2 class="cx-t">Tout le monde est à jour</h2><p>Plus aucun paiement n’est attendu.</p></section>`
  :`<section class="bloc seule">${ico('groupe')}<h2 class="cx-t">Aucun joueur dans l’effectif</h2><p>Ajoute les joueurs de la saison, ils apparaîtront ici.</p><div class="choix un"><button class="noir" data-f="ailleurs" data-v="l’effectif" type="button">Voir l’effectif</button></div></section>`)}};
PF.geste('reessaie',()=>{E.panne=0;PF.redessine()});
PF.geste('filtre',b=>{if(E.f===+b.dataset.v)return;E.f=+b.dataset.v;PF.redessine()});
PF.geste('paye',b=>{const j=E.j.find(j=>j[0]===b.dataset.v),i=+b.dataset.i,v=j[1][i]=j[1][i]?0:1;b.setAttribute('aria-checked',!!v);
 const fini=ajour(j);if(E.f&&fini){setTimeout(()=>{PF.redessine();PF.toast(`${j[0].split(' ')[0]} est à jour.`)},PF.still?0:380);return}PF.redessine()});
/* ================= les dépenses ================= */
const nomme=(titre,v,f,mot)=>PF.ouvre(`<h2>${titre}</h2>${PF.champ({id:'dep',nom:'Nom de la dépense',valeur:v,exemple:'Survêtement',remplir:'off'})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="${f}" type="button">${mot}</button></div>`,1);
const lit=()=>{const n=PF.net(PF.valeur('dep')),f=n.length<2?'Écris au moins 2 caractères.':n.length>60?'60 caractères au plus.':'';PF.faute('dep',f);return f?'':n};
PF.geste('ajoute',()=>nomme('Nouvelle dépense','','ajouteOk','Ajouter'));
PF.geste('ajouteOk',()=>{const n=lit();if(!n)return;E.d.push(n);E.id.push(++E.k);E.j.forEach(j=>j[1].push(0));PF.ferme();PF.redessine();PF.toast(`${n} ajouté pour tous les joueurs.`)});
PF.geste('depense',b=>{E.i=+b.dataset.v;PF.ouvre(`<h2>${E.d[E.i]}</h2><ul class="lignes">${PF.ligne({ico:'modifier',nom:'Renommer',f:'renomme'})}${PF.ligne({ico:'poubelle',nom:'Supprimer cette dépense',f:'supprime'})}</ul><div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`,1)});
PF.geste('renomme',()=>nomme('Renommer la dépense',E.d[E.i],'renommeOk','Enregistrer'));
PF.geste('renommeOk',()=>{const n=lit();if(!n)return;E.d[E.i]=n;PF.ferme();PF.redessine();PF.toast('Dépense renommée.')});
PF.geste('supprime',()=>{const i=E.i,n=paye(i);PF.question(`Supprimer «&nbsp;${E.d[i]}&nbsp;»&nbsp;?`,n?`${n>1?`Les ${n} paiements cochés seront effacés`:'Le paiement coché sera effacé'} pour cette dépense.`:'Personne ne l’a encore payée.','Supprimer la dépense',()=>{E.d.splice(i,1);E.id.splice(i,1);E.j.forEach(j=>j[1].splice(i,1));PF.redessine();PF.toast('Dépense supprimée.')})});
/* ================= les situations ================= */
const S=(groupe,id,nom,avant,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran:page,dit,debut(){E={d:['Licence','Survêtement','Repas de fin de saison'],id:[0,1,2],k:2,j:J(),f:0,...plus};if(E.tous)E.j.forEach(j=>j[1]=E.d.map(()=>1));if(E.seule){E.d=['Licence'];E.id=[0];E.j.forEach(j=>j[1]=j[1].slice(0,1))}}});
S('La saison','licences','Tous les joueurs','licences',{},['En haut, où en est chaque dépense. Dessous, chaque joueur.','Un paiement coché passe en vert, avec une coche.']);
S('La saison','impayes','Les impayés','licences',{f:1},['Seulement ceux qui doivent encore quelque chose. Un joueur à jour quitte la liste tout seul.']);
S('La saison','licence-seule','Sans autre dépense','licences',{seule:1},['La licence est toujours là : elle ne se renomme pas et ne se supprime pas.']);
S('Autres cas','a-jour','Tout le monde est à jour','licences',{f:1,tous:1},['La liste vide dit que c’est une bonne nouvelle.']);
S('Autres cas','vide','Aucun joueur','licences-vide',{j:[]},['La page dit quoi faire.']);
S('Autres cas','sans-saison','Aucune saison ouverte','licences-vide',{saison:0},['La page explique pourquoi, et mène aux saisons.']);
S('Autres cas','panne','Chargement impossible','licences-vide',{panne:1},['Un seul bouton : réessayer.']);
})();
