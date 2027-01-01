/* Saison (20) : la saison en cours, le récap de l'année, le Ballon d'or, puis une catégorie avec ses nominés. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={};
const s=(n,m)=>`${n} ${m}${n>1?'s':''}`,ini=n=>{const m=n.split(' ');return m[0][0]+m[m.length-1].split('-')[0][0]};
const GENS=['Adam Keller','Driss Amrani','Hugo Lefort','Karim Benali','Lucas Perrin','Maximilien de la Roche-Vauvert','Théo Marchand','Yanis Costa'];
const STATS=[['Matchs joués','Participations pendant l’année'],['Victoires, nuls, défaites','Bilan collectif pendant tes matchs'],['Pourcentage de victoires','Taux de victoire et classement'],['Buts','Nombre de buts marqués'],['Homme du match','Récompenses de l’équipe'],['Matchs sans encaisser','Rencontres avec zéro but encaissé'],['Postes et polyvalence','Postes occupés et diversité'],['Réactivité','Temps de réponse aux disponibilités'],['Badges','Badges obtenus pendant l’année'],['Passes décisives','Passes décisives de l’année'],['Plus longue série','Matchs d’affilée avec l’équipe'],['Duo gagnant','Le coéquipier avec qui tu gagnes le plus'],['Pronostics','Bons pronostics et scores exacts'],['Ton Homme du match','Celui pour qui tu as le plus voté'],['Ton premier supporter','Celui qui a le plus voté pour toi'],['Onze type','L’équipe de l’année du club']];
/* ================= un nombre avec moins et plus, un oui ou non (comme dans Réglages du club) ================= */
const NB={jours:{nom:'Durée du vote',dit:v=>`Le vote reste ouvert ${s(v,'jour')}.`,min:1,max:30,montre:v=>v},heure:{nom:'Fin du vote',dit:v=>`Les résultats sont dévoilés à ${v}h00.`,min:0,max:23,montre:v=>v+'h'}};
const nb=k=>{const n=NB[k],v=E[k];return`<li data-cle="${k}"><div class="rc-ligne"><span>${n.nom}<small data-dit="${k}">${n.dit(v)}</small></span><div class="rc-pas" role="group" aria-label="${n.nom}"><button data-f="pas" data-v="${k}" data-s="-1" aria-label="Moins"${v<=n.min?' disabled':''} type="button">${ico('moins')}</button><output>${n.montre(v)}</output><button data-f="pas" data-v="${k}" data-s="1" aria-label="Plus"${v>=n.max?' disabled':''} type="button">${ico('plus')}</button></div></div></li>`};
PF.geste('pas',b=>{const k=b.dataset.v,n=NB[k],d=+b.dataset.s,v=E[k]+=d,g=b.parentNode;PF.mot($('output',g),String(n.montre(v)),d);$(`[data-dit=${k}]`,stage()).textContent=n.dit(v);const[m,p]=$$('button',g);m.disabled=v<=n.min;p.disabled=v>=n.max});
const oui=(k,nom,dit)=>`<li data-cle="${k}"><button class="gard" role="switch" data-f="bascule" data-v="${k}" aria-checked="${!!E[k]}" type="button"><span>${nom}<small>${dit}</small></span><i></i></button></li>`;
PF.geste('bascule',b=>{const k=b.dataset.v;E[k]=!E[k];b.setAttribute('aria-checked',E[k]);if(k==='ballon'){E.ordre=0;PF.redessine()}});

/* ================= la page ================= */
const FIN={loin:'Fin prévue le 30 juin 2027. Elle se termine toute seule le lendemain.',proche:'Fin de saison dans 9 jours, le 30 juin 2027. Elle se termine toute seule le lendemain.',passee:'La saison est finie depuis le 30 juin 2027. Elle se ferme toute seule. Un match joué sans résultat est attendu 14 jours, puis annulé.'};
const saison=()=>!E.saison?PF.bulle('Saison',`<div class="dans sa-t"><h2>Aucune saison ouverte</h2><p>Ouvre une saison pour ajouter l’effectif et les matchs.</p><button class="rouge" data-f="cree" type="button">Créer une saison</button></div>`,'or')
 :PF.bulle('Saison en cours',`<div class="dans sa-t"><h2>${E.saison}</h2><p>${FIN[E.fin]}</p><button class="noir" data-f="finir"${E.bloque?' disabled':''} type="button">Finir la saison</button>${E.bloque?`<p class="sa-non">${E.bloque}</p>`:''}</div>`,E.fin==='loin'?'':'or');
const cat=(c,i)=>{const der=i===E.c.length-1&&i;return E.ordre?`<li data-cle="${c.id}"><div class="sa-o"><span>${c.nom}${der?'<small>Dévoilée en finale</small>':''}</span><button data-f="deplace" data-v="${i}" data-s="-1" aria-label="Monter ${c.nom}"${i?'':' disabled'} type="button">${ico('monte')}</button><button data-f="deplace" data-v="${i}" data-s="1" aria-label="Descendre ${c.nom}"${i<E.c.length-1?'':' disabled'} type="button">${ico('descend')}</button></div></li>`
 :PF.ligne({nom:c.nom,dit:(c.n.length?s(c.n.length,'nominé'):'Aucun nominé pour l’instant')+(der?', dévoilée en finale':''),f:'categorie',v:c.id}).replace('<li>',`<li data-cle="${c.id}">`)};
const page=()=>({titre:'Saison',retour:1,corps:saison()
 +PF.bulle('Récap de l’année',`<ul class="lignes">${oui('recap','Ouvrir dès maintenant','Sinon, il s’ouvre du 20 au 31 décembre.')}${oui('musique','Musique','Chaque joueur peut toujours couper le son.')}${PF.ligne({nom:'Statistiques affichées',dit:`${E.st.filter(Boolean).length} sur ${STATS.length}`,f:'stats'})}</ul>`)
 +PF.bulle('Ballon d’or',`<ul class="lignes">${oui('ballon','Cérémonie de fin d’année',E.ballon?'Les joueurs votent pour les nominés.':'Choisis les nominés, puis active-la pour ouvrir le vote.')}${PF.ligne({nom:'Catégories et nominés',dit:E.c.length?s(E.c.length,'catégorie'):'Aucune catégorie',f:'categories'})}${PF.ligne({nom:'Vote',dit:`${s(E.jours,'jour')}, résultats à ${E.heure}h00`,f:'vote'})}</ul>`)});
const categories=()=>({titre:'Catégories du Ballon d’or',retour:()=>PF.page(page,-1),corps:PF.bulle('Catégories',(E.c.length?`<ul class="lignes">${E.c.map(cat).join('')}</ul>`:`<div class="dans sa-intro"><p>Crée une première catégorie, puis choisis ses nominés.</p></div>`)+`<div class="dans sa-deux">${E.ordre?`<button class="noir" data-f="ordre" type="button">${ico('check')}Terminer</button>`:`<button class="noir" data-f="nouvelle" type="button">${ico('ajouter')}Ajouter une catégorie</button>${E.c.length>1?`<button class="noir" data-f="ordre" type="button">Changer l’ordre</button>`:''}`}</div>`)});
const vote=()=>({titre:'Vote du Ballon d’or',retour:()=>PF.page(page,-1),corps:PF.bulle('Vote',`<ul class="lignes">${nb('jours')+nb('heure')}${E.ballon?PF.ligne({nom:'Clôturer le vote maintenant',dit:'Les résultats sont dévoilés aussitôt',f:'clot'}):''}</ul>`)});
PF.geste('categories',()=>{E.ordre=0;PF.page(categories,1)});
PF.geste('vote',()=>PF.page(vote,1));
PF.geste('finir',()=>PF.question('Finir la saison&nbsp;?',`La saison ${E.saison} sera archivée tout de suite et le classement final figé. C’est définitif. Tu pourras ensuite créer une nouvelle saison.`,'Finir la saison',()=>{E.saison='';E.fin='loin';PF.redessine();$('.fc',stage()).scrollTop=0;PF.toast('Saison terminée.')}));
PF.geste('cree',()=>PF.ouvre(`<h2>Nouvelle saison</h2>${PF.champ({id:'nom',nom:'Nom de la saison',valeur:'2027-2028',remplir:'off'})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="creeOk" type="button">Créer la saison</button></div>`,1));
PF.geste('creeOk',()=>{const n=PF.net(PF.valeur('nom'));PF.faute('nom',n?'':'Donne un nom à la saison.');if(!n)return;PF.ferme();PF.toast(`Saison ${n} ouverte. L’appli passe ensuite à l’effectif.`);E.saison=n;E.neuve=1;PF.redessine();$('.sa-t p',stage()).textContent='Ajoute maintenant ton effectif.'});
PF.geste('clot',()=>PF.question('Clôturer le vote&nbsp;?','Les votes sont figés et les joueurs reçoivent les résultats.','Clôturer le vote',()=>PF.toast(E.vote?'Vote clôturé.':'Aucun vote n’est ouvert pour le moment.')));
PF.geste('ordre',()=>{E.ordre=!E.ordre;PF.redessine()});
PF.geste('deplace',b=>{const i=+b.dataset.v,j=i+ +b.dataset.s;[E.c[i],E.c[j]]=[E.c[j],E.c[i]];PF.redessine()});

/* ================= les statistiques du récap ================= */
const stats=()=>({titre:'Statistiques du récap',retour:()=>PF.page(page,-1),corps:PF.bulle('Affichées aux joueurs',`<ul class="lignes sa-stats">${STATS.map(([n,d],i)=>`<li><button class="coche" role="checkbox" data-f="stat" data-v="${i}" aria-checked="${!!E.st[i]}" type="button"><span>${n}<small>${d}</small></span><i>${ico('check')}</i></button></li>`).join('')}</ul>`)});
PF.geste('stats',()=>PF.page(stats,1));
PF.geste('stat',b=>{const i=+b.dataset.v;if(E.st[i]&&E.st.filter(Boolean).length===1){PF.toast('Garde au moins une statistique.');return}E.st[i]=!E.st[i];b.setAttribute('aria-checked',E.st[i])});

/* ================= une catégorie : son nom, ses nominés, son badge ================= */
const net=c=>JSON.stringify([c.nom.trim(),c.dit.trim(),[...c.n].sort()]);
const change=()=>E.t.neuve?E.t.nom.trim()!==''||E.t.n.length>0:net(E.t)!==net(E.c.find(c=>c.id===E.t.id));
const sort=()=>change()?PF.question('Quitter sans enregistrer&nbsp;?','Tes changements seront perdus.','Quitter',()=>PF.page(categories,-1),'Rester'):PF.page(categories,-1);
const compte=()=>E.t.n.length?s(E.t.n.length,'nominé'):'Aucun nominé';
const categorie=()=>({titre:E.t.neuve?'Nouvelle catégorie':E.c.find(c=>c.id===E.t.id).nom,retour:sort,
 corps:PF.bulle('Catégorie',`<div class="dans sa-champs">${PF.champ({id:'cnom',nom:'Nom',valeur:E.t.nom,remplir:'off'})}${PF.champ({id:'cdit',nom:'Description',valeur:E.t.dit,remplir:'off',aide:'Facultatif.'})}</div>`)
 +`<section class="bloc bu" aria-label="Nominés"><div class="tete"><h3>Nominés${E.t.neuve?'':' 2026'}</h3><span data-compte>${compte()}</span></div>${E.clos?'<div class="dans"><p>Le vote 2026 est terminé : ses nominés ne changent plus.</p></div>':''}<ul class="lignes gens">${(E.clos?E.t.n:GENS).map(g=>E.clos?`<li class="ligne">${PHOTO(g,ini(g))}<span>${g}</span></li>`:`<li><button class="coche" role="checkbox" data-f="nomine" data-v="${g}" aria-checked="${E.t.n.includes(g)}" type="button">${PHOTO(g,ini(g))}<span>${g}</span><i>${ico('check')}</i></button></li>`).join('')}</ul></section>`
 +(E.t.neuve?'':PF.bulle('Badge du vainqueur',window.EMBLEMES[E.t.id]?`<div class="sa-b"><img src='${window.EMBLEMES[E.t.id]}' alt=""><div><p>Il reprend le nom et la description de la catégorie.</p><button class="noir" data-f="ailleurs" data-v="le choix de l’image et son recadrage" type="button">Changer l’image</button></div></div>`:`<div class="dans"><p>L’appli le dessine avec le nom de la catégorie.</p></div>`)+`<div class="sa-suppr"><button class="noir" data-f="supprime" type="button">Supprimer cette catégorie</button></div>`),
 bas:`<button class="rouge" data-f="garde"${change()?'':' disabled'} type="button">Enregistrer</button>`});
const bouton=()=>{const b=$('.rep .rouge',stage());if(b)b.disabled=!change()};
PF.geste('categorie',b=>{const c=E.c.find(c=>c.id===b.dataset.v);E.t={...c,n:[...c.n]};PF.page(categorie,1)});
PF.geste('nouvelle',()=>{E.t={id:'c'+Date.now(),nom:'',dit:'',n:[],neuve:1};PF.page(categorie,1)});
addEventListener('input',e=>{const c=e.target.closest&&e.target.closest('.sa-champs .champ');if(!c)return;E.t[c.dataset.c==='cnom'?'nom':'dit']=e.target.value;bouton()});
PF.geste('nomine',b=>{const g=b.dataset.v,i=E.t.n.indexOf(g);i<0?E.t.n.push(g):E.t.n.splice(i,1);b.setAttribute('aria-checked',i<0);$('[data-compte]',stage()).textContent=compte();bouton()});
PF.geste('garde',()=>{const n=PF.net(E.t.nom),f=!n?'Donne un nom à la catégorie.':n.length>60?'60 caractères au plus.':'';PF.faute('cnom',f);if(f)return;E.t.nom=n;const neuve=E.t.neuve;delete E.t.neuve;neuve?E.c.push(E.t):E.c=E.c.map(c=>c.id===E.t.id?E.t:c);PF.page(categories,-1);PF.toast(neuve?'Catégorie créée.':'Catégorie enregistrée.')});
PF.geste('supprime',()=>{const v=E.votes||0;PF.question(`Supprimer «&nbsp;${E.t.nom}&nbsp;»&nbsp;?`,`${v?`${v} votes donnés dans cette catégorie seront perdus.`:'Aucun vote n’a été donné dans cette catégorie.'} Ses nominés seront aussi supprimés. C’est définitif.`,'Supprimer la catégorie',()=>{E.c=E.c.filter(c=>c.id!==E.t.id);PF.page(categories,-1);PF.toast('Catégorie supprimée.')})});

/* ================= les situations ================= */
const C=()=>[{id:'but',nom:'But de l’année',dit:'Le plus beau but marqué cette année',n:['Hugo Lefort','Karim Benali','Yanis Costa']},{id:'revelation',nom:'Révélation',dit:'Celui qu’on n’attendait pas',n:['Adam Keller','Driss Amrani']},{id:'joueur',nom:'Joueur de l’année',dit:'',n:['Hugo Lefort','Karim Benali','Théo Marchand','Lucas Perrin']}];
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){E={saison:'2026-2027',fin:'loin',recap:0,musique:1,st:STATS.map(()=>1),ballon:1,jours:7,heure:20,c:C(),...plus};if(E.cat){const c=E.c.find(c=>c.id===E.cat);E.t={...c,n:[...c.n]}}}});
S('La saison','saison','Saison en cours','saison',page,{},['Une bulle par sujet : la saison, le récap, le Ballon d’or.']);
S('La saison','bientot-finie','Bientôt finie','saison',page,{fin:'proche'},['La bulle passe en or deux semaines avant la fin.']);
S('La saison','bloquee','Impossible de finir','saison',page,{bloque:'Impossible pour l’instant : 2 matchs ne sont pas terminés.'},['La raison est écrite sous le bouton.']);
S('La saison','aucune','Aucune saison','saison-aucune',page,{saison:'',ballon:0},['Un seul bouton rouge : créer une saison.']);
S('Le Ballon d’or','sans-ballon','Cérémonie coupée','saison',page,{ballon:0},['Les nominés se préparent avant d’ouvrir le vote.']);
S('Le Ballon d’or','categories','Ses catégories','saison-categories',categories,{},['Les catégories et leurs nominés ont leur page.']);
S('Le Ballon d’or','vote','Son vote','saison-vote',vote,{},['La durée, l’heure de fin et la clôture ont leur page.']);
S('Le Ballon d’or','categorie','Une catégorie','saison-categorie',categorie,{cat:'joueur',votes:14},['Le nom, les nominés et le badge sont sur la même page, au lieu de deux fenêtres.','Les nominés ont leur photo.']);
S('Le Ballon d’or','vote-termine','Vote terminé','saison-categorie',categorie,{cat:'joueur',votes:14,clos:1},['On dit pourquoi les nominés ne changent plus.']);
})();
