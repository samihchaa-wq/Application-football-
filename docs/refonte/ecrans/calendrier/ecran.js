/* Le Calendrier (8) : un rendez-vous par bulle, rangés par mois. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage'),NB='\u00a0';
let E={};
const CLUB='Étoile Sportive de Valbrume-Tilleuls',CHEZ='Stade des Tilleuls, 4 rue du Lavoir',LOIN='Stade municipal, 12 chemin des Peupliers',LONG='Olympique de Saint-Aubin-les-Tilleuls';
const J=['Dimanche','Lundi','Mardi','Mercredi','Jeudi','Vendredi','Samedi'],M=['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'];
const maj_=t=>t[0].toUpperCase()+t.slice(1);
/* t : ch championnat, am amical, en entre nous, ev événement. b : nos buts, c : les leurs. ext : à l'extérieur */
const LISTE=[
 {id:'h1',d:[2026,5,17],t:'ch',j:22,adv:'FC Pont-Merlan',b:2,c:2},
 {id:'h2',d:[2026,5,31],h:'10h00',t:'ch',j:23,adv:'AS Montcornu',ext:1,b:4,c:1,ou:'Stade de la Gare, 3 avenue des Platanes'},
 {id:'1',d:[2026,12,6],h:'10h00',t:'am',adv:LONG,b:0,c:2,ou:CHEZ},
 {id:'2',d:[2026,12,13],h:'10h00',t:'ch',j:9,adv:'US Clairval',ext:1,b:1,c:1,ou:LOIN},
 {id:'3',d:[2026,12,20],h:'10h00',t:'ch',j:10,adv:'Racing Corvenoire',b:3,c:1,ou:CHEZ},
 {id:'4',d:[2027,1,3],h:'10h00',t:'ch',j:11,adv:'FC Pont-Merlan',b:3,c:1,ou:CHEZ},
 {id:'5',d:[2027,1,10],h:'10h00',t:'ch',j:12,adv:'AS Montcornu',ou:CHEZ,ouvert:1,direct:1},
 {id:'6',d:[2027,1,13],h:'20h00',t:'en',ou:CHEZ,ouvert:1},
 {id:'7',d:[2027,1,17],h:'10h00',t:'ch',j:13,adv:LONG,ext:1,ou:LOIN},
 {id:'e1',d:[2027,1,23],h:'19h30',t:'ev',nom:'Repas du club',ou:'Salle des fêtes, place du Marché'},
 {id:'8',d:[2027,1,24],h:'10h00',t:'ch',j:14,adv:'US Clairval',ou:CHEZ,annule:1},
 {id:'9',d:[2027,2,7],h:'10h00',t:'am',adv:'Racing Corvenoire',ou:CHEZ}];
const de=id=>E.l.find(m=>m.id===id),jour=m=>{const [a,b,c]=m.d;return`${J[new Date(a,b-1,c).getDay()]} ${c===1?'1er':c} ${M[b-1]}`};
const phase=m=>m.b!==undefined?'fini':m.attente?'attente':'avenir',saison=m=>{const a=m.d[1]>6?m.d[0]:m.d[0]-1;return a+'-'+(a+1)};

/* ================= une bulle ================= */
const equipes=m=>{const c=[`<span class="cote">${window.ECU}<span class="nom">${CLUB}</span></span>`,`<span class="cote"><span class="nom">${m.adv}</span></span>`];if(m.ext){c.reverse();c[1]=`<span class="cote"><span class="nom">${CLUB}</span>${window.ECU}</span>`}
 let k='<span class="vs">VS</span>';
 if(m.b!==undefined){const r=m.b>m.c?'gagne':m.b<m.c?'perdu':'nul';k=`<span class="ca-s" data-r="${r}"><b>${m.ext?m.c+' – '+m.b:m.b+' – '+m.c}</b><em>${{gagne:'Victoire',nul:'Nul',perdu:'Défaite'}[r]}</em></span>`}
 if(m.annule)k='<span class="ca-an">Annulé</span>';
 return c[0]+k+c[1]};
const reponse=m=>{if(m.live)return`<div class="ca-r"><button class="rouge" data-f="match" data-v="${m.id}" type="button">En direct</button></div>`;if(!m.ouvert||m.annule)return'';
 if(E.indispo)return`<p class="ca-n">${ico('evenement_non')}<span>Indisponibilité déclarée</span></p>`;
 return`<div class="pa">${[['present','oui','check','Présent'],['absent','non','close','Absent']].map(([k,c,i,t])=>`<button class="p ${c}" data-f="${k}" data-v="${m.id}" aria-pressed="${E.rep[m.id]===k}" type="button">${ico(i)}<span>${t}</span></button>`).join('')}</div>`};
/* ce qu'un responsable peut encore faire, comme aujourd'hui */
const options=m=>{const p=phase(m);if(!E.admin)return[];
 if(m.t==='ev')return['modifie'];
 if(p==='fini')return E.joue&&m.id==='4'?['supprime']:[];
 if(m.annule)return['supprime'];
 return p==='attente'?['stats','annule']:['modifie','annule','supprime']};
const carte=m=>{const mort=m.annule||m.t==='ev',b=mort?'div':'button',p=phase(m),type={ch:'Championnat · J'+m.j,am:'Amical',en:'',ev:'Événement'}[m.t],o=options(m),cloche=m.direct&&!m.annule;
 return`<section class="bloc bu ca ${m.annule?'an':m.t}" data-cle="m${m.id}" data-id="${m.id}" aria-label="${jour(m)}">
<${b} class="ca-m"${mort?'':` data-f="match" data-v="${m.id}" type="button"`}><span class="ca-t"><b>${jour(m)}</b>${m.h?`<b>${m.h}</b>`:''}<i>${type}</i>${mort?'':ico('suiv','va')}</span><span class="qui">${m.adv?equipes(m):`<span class="seul">${m.nom||'Match entre nous'}</span>`}</span></${b}>
${p==='attente'?(E.admin?`<div class="ca-r"><button class="rouge" data-f="saisir" type="button">Saisir le résultat</button></div>`:`<p class="ca-n">${ico('sablier')}<span>Résultat en attente</span></p>`):reponse(m)}
${m.ou||o.length?`<div class="ca-p">${m.ou?`<button class="ou" data-f="ailleurs" data-v="l’adresse dans Plans" type="button">${ico('location_on')}<span>${m.ou}</span></button>`:'<span></span>'}${cloche?`<button class="ca-i" data-f="cloche" data-v="${m.id}" aria-pressed="${!!E.cloche[m.id]}" type="button" aria-label="Alertes du direct" title="Alertes du direct">${ico('notifications')}</button>`:''}${o.length?`<button class="ca-i" data-f="options" data-v="${m.id}" type="button" aria-label="Options" title="Options">${ico('crayon')}</button>`:''}</div>`:''}</section>`};

/* ================= la page ================= */
const ACTS=()=>[...(E.admin?[{f:'nouveau',nom:'Nouvel événement',ico:'plus'}]:[]),{f:'h-badges',nom:'Armoire à badges',ico:'workspace_premium'},{f:'h-cloche',nom:'Notifications',ico:'notifications'},{f:'h-reglages',nom:'Paramètres',ico:'settings'}];
const TITRE={fini:'Terminés',attente:()=>E.admin?'Résultat à saisir':'Résultat en attente',avenir:'À venir'};
const vide=()=>`<section class="bloc seule">${ico('ballon')}<h2 class="ca-v">Aucun match</h2><p>Le premier match apparaîtra ici dès qu’il sera créé.</p></section>`;
const ETAPES=[['Logo et couleurs du club','Réglages du club, puis Identité et maillots.',1],['Créer la saison','Sans saison ouverte, aucun match ne peut être créé.',1],['Ajouter le prochain match','Adversaire, date, heure et lieu.',0,'nouveau'],['Inviter les joueurs','Envoie le lien d’inscription, puis valide les comptes.',0,'inviter']];
const guide=()=>`<section class="bloc bu" aria-label="Bien démarrer"><div class="tete"><h3>Bien démarrer</h3><span>2 sur 4</span></div><div class="dans ca-g"><p>Quatre étapes pour lancer ton club, dans cet ordre.</p></div><ul class="lignes ca-e">${ETAPES.map(([n,d,ok,f],i)=>`<li>${ok?`<div class="ligne fait"><i>${ico('check')}</i><span>${n}</span></div>`:`<button class="ligne" data-f="${f}" type="button"><i>${i+1}</i><span>${n}<small>${d}</small></span>${ico('suiv','va')}</button>`}</li>`).join('')}</ul><div class="ca-x"><button class="lien" data-f="masque" type="button">Masquer le guide</button></div></section>`;
const page=()=>{let h='',cle='',s='';
 if(E.panne)h=`<section class="bloc seule">${ico('wifi_off')}<h2 class="ca-v">Matchs indisponibles</h2><p>Pas de connexion. Vérifie ton réseau, puis réessaie.</p><button class="noir" data-f="reessaie" type="button">Réessayer</button></section>`;
 else if(!E.l.length)h=(E.guide?guide():'')+vide();
 else{const ordre=['fini','attente','avenir'],l=E.l.slice().sort((a,b)=>ordre.indexOf(phase(a))-ordre.indexOf(phase(b)));
  for(const m of l){const p=phase(m),k=p+m.d[0]+m.d[1];
   if(k!==cle){if(cle)h+='</div>';if(saison(m)!==s){s=saison(m);h+=`<p class="ca-sa">Saison ${s}</p>`}
    cle=k;const t=TITRE[p];h+=`<div class="ca-mo"><h2 class="ca-h"><span>${maj_(M[m.d[1]-1])} ${m.d[0]}</span><small>${typeof t==='function'?t():t}</small></h2>`}
   h+=carte(m)}
  h+='</div>'}
 return{titre:'Calendrier',menu:'calendrier',actions:ACTS(),corps:h,apres(F){if(E.pose)return;E.pose=1;const c=$(`[data-id="${E.sur}"]`,F),f=$('.fc',F);if(c)f.scrollTop=c.offsetTop-$('.ca-h',c.parentNode).offsetHeight-f.offsetTop}}};

/* ================= les gestes ================= */
const MOT={present:'Présent',absent:'Absent'};
const repond=(id,k)=>{E.rep[id]=k;$$(`.p[data-v="${id}"]`,stage()).forEach(b=>b.setAttribute('aria-pressed',b.dataset.f===k));PF.toast(MOT[k]+' enregistré.')};
['present','absent'].forEach(k=>PF.geste(k,b=>{const id=b.dataset.v,a=E.rep[id];if(a===k)return;
 if(a)PF.question(`Passer de «${NB}${MOT[a]}${NB}» à «${NB}${MOT[k]}${NB}»${NB}?`,'',`Passer à ${MOT[k]}`,()=>repond(id,k));else repond(id,k)}));
PF.geste('match',b=>{const m=de(b.dataset.v);PF.toast(m.live?'Ouvre le direct, déjà dessiné.':phase(m)==='fini'?'Ouvre le compte rendu, déjà dessiné.':'Ouvre la fiche du match, déjà dessinée.')});
PF.geste('cloche',b=>{const id=b.dataset.v,v=E.cloche[id]=!E.cloche[id];b.setAttribute('aria-pressed',v);PF.toast(v?'Alertes du direct activées pour ce match.':'Alertes du direct désactivées pour ce match.')});
PF.geste('nouveau',()=>PF.toast('Ouvre la création d’un match ou d’un événement, comme aujourd’hui.'));
PF.geste('inviter',()=>PF.toast('Ouvre l’administration du club, comme aujourd’hui.'));
PF.geste('saisir',()=>{PF.ferme();PF.toast('Ouvre la saisie du compte rendu, déjà dessinée.')});
PF.geste('stats',()=>PF.gestes.saisir());
PF.geste('masque',()=>{E.guide=0;PF.redessine()});
PF.geste('reessaie',()=>{E.panne=0;E.l=LISTE.map(m=>({...m}));E.pose=0;PF.redessine()});
[['badges','l’armoire à badges'],['cloche','les notifications'],['reglages','les paramètres']].forEach(([k,n])=>PF.geste('h-'+k,()=>PF.toast(`Ouvre ${n}, comme aujourd’hui.`)));
const OPT={modifie:['crayon','Modifier'],stats:['bar_chart','Saisir les stats'],annule:['evenement_non','Annuler le match'],supprime:['corbeille','Supprimer']};
const nomDe=m=>m.nom||m.adv||'Match entre nous';
PF.geste('options',b=>{const m=de(b.dataset.v);E.m=m;PF.ouvre(`<h2>${nomDe(m)}</h2><p>${jour(m)}</p><ul class="lignes">${options(m).map(o=>`<li><button class="ligne${o==='supprime'?' ca-su':''}" data-f="${o}" type="button">${ico(OPT[o][0])}<span>${o==='supprime'&&phase(m)==='fini'?'Supprimer définitivement':OPT[o][1]}</span></button></li>`).join('')}</ul><div class="choix un ca-f"><button class="noir" data-f="non" type="button">Fermer</button></div>`,1)});
PF.geste('modifie',()=>{PF.ferme();PF.toast(`Ouvre la modification ${E.m.t==='ev'?'de l’événement':'du match'}, comme aujourd’hui.`)});
PF.geste('annule',()=>PF.question(`Annuler ce match${NB}?`,'Il reste visible dans le calendrier, marqué annulé.','Annuler le match',()=>{E.m.annule=1;E.m.attente=0;PF.redessine();PF.toast('Match annulé.')},'Retour'));
const enleve=()=>{E.l=E.l.filter(m=>m!==E.m);PF.redessine();PF.toast('Match supprimé.')};
PF.geste('supprime',()=>{const m=E.m;
 if(phase(m)==='fini'){PF.ouvre(`<h2>Supprimer ce match joué${NB}?</h2><p>Le match, ses pronostics, ses buteurs et ses statistiques seront définitivement supprimés. Les classements seront recalculés.</p><div class="ca-c">${PF.champ({id:'mot',nom:'Pour confirmer, tape SUPPRIMER.'})}</div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="efface" type="button" disabled>Supprimer</button></div>`);return}
 PF.question(`Supprimer ce match${NB}?`,'Le match, les réponses des joueurs et leurs pronostics seront définitivement supprimés.'+(m.id==='5'&&!m.annule?`<br><br>Les joueurs ne seront pas prévenus. Pour les prévenir, choisis plutôt «${NB}Annuler le match${NB}».`:''),'Supprimer',enleve)});
PF.geste('efface',()=>{PF.ferme();enleve()});
addEventListener('input',e=>{if(e.target.id==='c-mot')$('[data-f=efface]',stage()).disabled=e.target.value.trim().toUpperCase()!=='SUPPRIMER'});

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,plus,dit,sur='4',change)=>PF.situation({id,groupe,nom,avant,ecran:page,dit,debut(){E={l:LISTE.map(m=>({...m})),rep:{6:'present'},cloche:{},sur,...plus};if(change)change(de)}});
const U='Un joueur',R='Un responsable',A='Autres cas',saisir=d=>{const m=d('4');delete m.b;delete m.c;m.attente=1};
S(U,'calendrier','Le lendemain du match','calendrier',{},["Un seul cadre par rendez-vous. La date est en toutes lettres, et l'heure s'écrit 10h00 comme partout.","Le mois reste écrit en haut pendant qu'on défile, avec « Terminés » ou « À venir ».","Le résultat est dit en couleur et en mot. Les noms longs passent à la ligne, rien n'est coupé.","La cloche du direct est un vrai bouton, loin de la date."]);
S(U,'calendrier-prochain','Plus tard dans la semaine','calendrier-suite',{},["Deux jours après le match, le calendrier s'ouvre sur le prochain, comme aujourd'hui.","Les couleurs restent : bleu pour le championnat, bleu clair pour un amical, violet entre nous, or pour un événement, bordeaux pour un match annulé."],'5');
S(U,'calendrier-attente','Résultat en attente','calendrier-admin',{},["Les mots d'aujourd'hui."],'4',saisir);
S(U,'calendrier-direct','Match en direct','calendrier',{},["« En direct » est un bouton rouge : il ouvre le direct, et la bulle aussi."],'5',d=>{d('5').live=1});
S(U,'calendrier-indispo','Je suis indisponible','calendrier',{indispo:1},["Aujourd'hui, il n'y a qu'une petite icône. Le mot est maintenant écrit."],'5');
S(R,'calendrier-admin','Un résultat à saisir','calendrier-admin',{admin:1},["« Saisir le résultat » est un vrai bouton : c'est la chose à faire.","« Nouvel événement » devient le + en haut : toujours là, mais il ne prend plus toute une ligne.","Le crayon est toujours au même endroit, en bas à droite."],'4',saisir);
S(R,'calendrier-joue','Supprimer un match joué','calendrier-menu',{admin:1,joue:1},["Possible seulement le jour même, comme aujourd'hui. Il faut taper le mot SUPPRIMER."]);
S(A,'calendrier-passe','Les anciens matchs','calendrier-passe',{},["Chaque mois a son titre, et un trait sépare les saisons."],'1');
S(A,'calendrier-neuf','Club tout neuf','calendrier-neuf',{admin:1,l:[],guide:1},["Les quatre étapes sont numérotées. Ce qui est fait est coché."]);
S(A,'calendrier-vide','Aucun match','calendrier-vide',{l:[]},["Les mots d'aujourd'hui."]);
S(A,'calendrier-panne','Pas de réseau','calendrier-panne',{l:[],panne:1},["Un bouton pour réessayer, au lieu de devoir tirer l'écran vers le bas."]);
})();
