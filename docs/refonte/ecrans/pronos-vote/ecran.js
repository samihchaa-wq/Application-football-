/* L'onglet Prono d'un match (11), le vote de l'Homme du match (12), le classement des pronos (13). */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage'),D=window.DESSINS;
let E={};
const s_=(n,m)=>`${n} ${m}${n>1?'s':''}`,NB='\u00a0';

/* ================= l'en-tête du match : celui de la fiche validée ================= */
const CLUB='Étoile Sportive de Valbrume-Tilleuls';
const entete=(milieu,adv,jour,type,bas='')=>{const c=[`<p class="cote">${window.ECU}<span class="nom">${CLUB}</span></p>`,`<p class="cote"><span class="nom">${adv}</span></p>`];if(E.dehors)c.reverse();
 return`<section class="fw bloc" aria-label="Le match"><div class="qd"><p><b>${jour}</b><b>10h00</b></p><span class="ty">${type}</span></div><div class="qui">${c[0]}${milieu}${c[1]}</div>${bas}<button class="ou" data-f="ailleurs" data-v="l’adresse dans Plans" type="button">${ico('location_on')}<span>${E.dehors?'Stade municipal, 12 chemin des Peupliers':'Stade des Tilleuls, 4 rue du Lavoir'}</span>${ico('suiv')}</button></section>`};

/* ================= le prono ================= */
const COTE=()=>[['Victoire',E.dehors?210:124],['Match nul',E.dehors?305:933],['Défaite',E.dehors?188:1120]];
const change=()=>E.a!==E.sa||E.b!==E.sb,issue=()=>E.a>E.b?0:E.a===E.b?1:2;
const etat=()=>E.ferme?'Fermé':E.tot?'Pas encore ouvert':change()&&(E.fait||E.touche)?'À enregistrer':E.fait?'Enregistré':'À saisir';
const score=()=>E.dehors?`${E.b} – ${E.a}`:`${E.a} – ${E.b}`;
const montre=()=>E.touche||E.fait;/* rien n'est mis en avant tant qu'on n'a rien choisi */
const cotes=()=>{const l=COTE().map(([n,v],i)=>`<li class="${montre()&&i===issue()?'ici':''}">${n}<strong>${v} points</strong></li>`);return(E.dehors?l.reverse():l).join('')};
const LIMITE='Tu peux le changer jusqu’à 9h45, dimanche.';
const pied=()=>E.ferme?`<p>${E.ferme}</p>`:E.tot?'<p>Disponible à partir du lundi 4 janvier à 12h00.</p>'
 :E.fait&&!change()?`<p>${ico('check')}Prono enregistré</p>`:`<button class="rouge" data-f="enregistre" type="button">Enregistrer ${score().replace(/ /g,NB)}</button>`;
const compte=(q,nom)=>{const v=E[q],m=E.ferme||E.tot;return`<div class="pv-n"><button data-f="but" data-v="${q}-" type="button" aria-label="Retirer un but pour ${nom}"${m||!v?' disabled':''}>${ico('moins')}</button><b data-q="${q}">${v}</b><button data-f="but" data-v="${q}+" type="button" aria-label="Ajouter un but pour ${nom}"${m?' disabled':''}>${ico('plus')}</button></div>`};
const renc=()=>E.jamais?'<section class="bu bloc ren" aria-label="Dernières rencontres"><div class="tete"><h3>Dernières rencontres</h3></div><p>Aucune confrontation précédente.</p></section>'
 :`<section class="bu bloc ren" aria-label="Dernières rencontres"><div class="tete"><h3>Dernières rencontres</h3></div><ul class="cs">${[['20 septembre 2026','3 – 1','gagne','Victoire'],['22 mars 2026','4 – 1','gagne','Victoire'],['5 octobre 2025','0 – 0','nul','Nul']].map(([d,s,r,m])=>`<li><button class="rc" data-f="ailleurs" data-v="ce match" data-r="${r}" type="button"><span>${d}</span><b>${s}</b><em>${m}</em></button></li>`).join('')}</ul></section>`;
const prono=()=>{const adv=E.long||'AS Montcornu',n=[['a',CLUB],['b',adv]];if(E.dehors)n.reverse();
 return{titre:'Match',menu:'calendrier',retour:()=>sors(()=>PF.toast('Retour au calendrier, comme aujourd’hui.')),
 corps:entete('<span class="vs">VS</span>',adv,'Dimanche 10 janvier 2027','Championnat · J12')
 +PF.onglets([['info','Info'],['effectif','Effectif'],['compo','Compo'],['prono','Prono']],'prono','onglet','og','Le match')
 +`<section class="bloc bu" aria-label="Ton prono"><div class="tete"><h3>Ton prono</h3><span class="pv-e${etat()==='Enregistré'?' ok':''}">${etat()}</span></div>
<div class="pv-s"><span>${n[0][1]}</span><i></i><span>${n[1][1]}</span>${compte(...n[0])}<i>–</i>${compte(...n[1])}</div>
${E.sanscote?'':`<div class="pv-p"><p>Points à gagner selon le résultat</p><ul class="pv-o">${cotes()}</ul></div>`}<div class="pv-b">${pied()}</div>${E.ferme||E.tot?'':`<p class="pv-l">${LIMITE}</p>`}</section>`+renc()}};
const maj=()=>{const F=stage();['a','b'].forEach(q=>{const b=$(`[data-q=${q}]`,F);if(b.textContent!==String(E[q]))PF.mot(b,String(E[q]),E['s_'+q]);$(`[data-v="${q}-"]`,F).disabled=!E[q]});
 const o=$('.pv-o',F);if(o)$$('li',o).forEach((l,i)=>l.classList.toggle('ici',montre()&&(E.dehors?2-i:i)===issue()));
 const e=$('.pv-e',F);if(e.textContent!==etat())PF.mot(e,etat());e.classList.toggle('ok',etat()==='Enregistré');$('.pv-b',F).innerHTML=pied()};
PF.geste('but',b=>{const q=b.dataset.v[0],d=b.dataset.v[1]==='+'?1:-1,B=$('[data-q='+q+']',stage());if(B.dataset.v===undefined)B.dataset.v=B.textContent;E[q]=Math.max(0,Math.min(99,E[q]+d));E['s_'+q]=d;E.touche=1;maj()});
PF.geste('enregistre',()=>{if(E.coupe){E.coupe=0;PF.toast('Connexion interrompue : ton pronostic a peut-être été enregistré. Actualise la page avant de réessayer.');return}E.fait=1;E.sa=E.a;E.sb=E.b;maj();PF.toast('Pronostic enregistré.')});
const sors=f=>{if(!E.ferme&&!E.tot&&(E.touche&&change()))PF.question('Quitter sans enregistrer'+NB+'?','Ton prono '+score()+' n’est pas enregistré.','Quitter',()=>{E.a=E.sa;E.b=E.sb;E.touche=0;PF.redessine();f()},'Continuer la saisie');else f()};
PF.geste('onglet',b=>{const v=b.dataset.v;if(v!=='prono')sors(()=>PF.toast(`Ouvre l’onglet ${{info:'Info',effectif:'Effectif',compo:'Compo'}[v]}, déjà dessiné.`))});

/* ================= le vote ================= */
const J=[['Aurélien','AU'],['Corentin','CO',1,1],['Gaël','GA',1],['Hugo','HU'],['Margaux','MA'],['Nassim','NA'],['Pierre-Emmanuel','PI'],['Rayan','RA',1],['Samba','SA'],['Thomas Pe.','TP',0,0,1],['Thomas Ra.','TR'],['Tiago','TI',0,1],['Yanis','YA']];
const VOIX=[['Corentin','CO',6],['Gaël','GA',4],['Tiago','TI',2],['Yanis','YA',2],['Rayan','RA',1]];
const FERME='Le vote ferme lundi 4 janvier à 10h45.';
const match=()=>({titre:'Match',menu:'calendrier',retour:1,
 corps:entete('<b class="sc_">3<i>–</i>1</b>','FC Pont-Merlan','Dimanche 3 janvier 2027','Championnat · J11',E.clos||E.absent?'':`<div class="vo">${E.vote?`<button class="vf" data-f="vote" type="button">${ico('check')}Vote enregistré${ico('suiv')}</button>`:'<button class="rouge" data-f="vote" type="button">Voter pour l’Homme du match</button>'}</div>`)
 +PF.bulle('',`<div class="dans"><p>La suite de la page (composition, faits du match, pronos) ne change pas.</p></div>`),
 apres(){if(!E.vu){E.vu=1;feuille()}}});
const note=(t,b='')=>`<p class="pv-m">${t}</p>${b}<div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`;
const feuille=()=>{let h;
 if(E.panne)h=`<p class="pv-m">Vote indisponible pour le moment.</p><div class="choix"><button class="noir" data-f="non" type="button">Fermer</button><button class="rouge" data-f="reessaie" type="button">Réessayer</button></div>`;
 else if(E.pasouvert)h=note('Le vote s’ouvre après la validation du compte rendu.');
 else if(E.absent)h=note('Seuls les présents votent. Toi, tu regardes.');
 else if(E.clos){let r=0;h=`<ul class="lignes pv-v">${VOIX.map(([n,i,v],k)=>{if(!k||VOIX[k-1][2]!==v)r=k+1;return`<li><div class="ligne"><i class="rg">${r}</i><i class="av">${i}</i><span>${n}</span>${k?'':D.COURONNE.replace('<svg','<svg class="cou"')}<span class="vx">${v}${NB}voix</span></div></li>`}).join('')}</ul><div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`}
 else if(E.vote)h=note(`<b>${ico('check')}Vote enregistré</b>${FERME}`);
 else h=`<p>${FERME}</p><ul class="lignes pv-v">${J.map(([n,i,b,p,inv])=>`<li><button class="ligne" data-f="choisit" data-v="${n}" type="button"><i class="av">${i}</i><span>${n}${inv?'<small>Invité</small>':''}</span>${b||p?`<span class="pv-f">${b?`<span>${D.BALLE}${s_(b,'but')}</span>`:''}${p?`<span>${D.CRAMPON}${s_(p,'passe')}</span>`:''}</span>`:''}</button></li>`).join('')}</ul><div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`;
 PF.ouvre(`<h2>Homme du match</h2>${h}`,1)};
PF.geste('vote',()=>feuille());
PF.geste('reessaie',()=>{E.panne=0;feuille()});
PF.geste('choisit',b=>{const n=b.dataset.v,j=J.find(x=>x[0]===n);E.haut=$('.boite',stage()).scrollTop;PF.ouvre(`<div class="pv-w"><i class="av">${j[1]}</i><h2>Voter pour ${n}${NB}?</h2></div><p class="pv-m">Ton vote est définitif.</p><div class="choix"><button class="noir" data-f="reviens" type="button">Annuler</button><button class="rouge" data-f="vote-oui" type="button">Voter</button></div>`,1)});
PF.geste('reviens',()=>{feuille();$('.voile:last-of-type .boite',stage()).scrollTop=E.haut||0});
PF.geste('vote-oui',()=>{E.vote=1;PF.ferme();PF.redessine();PF.toast('Vote enregistré.')});

/* ================= le classement des pronos ================= */
/* nom, pronos remplis, bons, exacts, points */
const L={actuelle:[['Hugo',11,8,2,1435],['Samba',11,7,2,1280],['Karim',10,7,1,1142],['Margaux',9,6,2,1142],['Théo',11,6,1,965],['Pierre-Emmanuel',10,5,1,810],['Franck',8,5,0,672],['Yanis',11,4,1,630],['Driss',7,4,0,515],['Baptiste',6,2,0,248],['Adam',3,1,0,124]],
 toutes:[['Samba',58,34,9,6120],['Hugo',61,33,7,5874],['Karim',47,26,6,4630],['Théo',52,25,4,4205],['Margaux',30,17,5,3190],['Yanis',44,18,3,2966],['Franck',27,14,1,2130]],precedente:[]};
const COL=[['Joueur',0],['Pronos',1],['Bons',2],['Exacts',3],['Points',4]];
const pronos=()=>{const l=E.vide?[]:L[E.p],d=E.desc?-1:1,t=l.slice().sort((x,y)=>(E.tri?d*(x[E.tri]-y[E.tri]):d*x[0].localeCompare(y[0],'fr'))||y[4]-x[4]||x[0].localeCompare(y[0],'fr'));let r=0;
 const lig=(j,i)=>{if(!E.tri||!i||t[i-1][E.tri]!==j[E.tri])r=i+1;const moi=j[0]==='Karim';return`<li data-cle="${j[0]}"><button class="l${moi?' moi':''}" data-f="ailleurs" data-v="la fiche de ${j[0]}" type="button"><i>${r}</i><span>${j[0]}</span>${[1,2,3,4].map(k=>`<em class="${E.tri===k?'tri':''}">${j[k]}</em>`).join('')}</button></li>`};
 return{titre:'Stats',menu:'stats',actions:[{f:'ailleurs-badges',nom:'Armoire à badges',ico:'workspace_premium'},{f:'ailleurs-cloche',nom:'Notifications',ico:'notifications'},{f:'ailleurs-reglages',nom:'Paramètres',ico:'settings'}],
 corps:PF.onglets([['joueurs','Joueurs'],['equipe','Équipe'],['prono','Prono']],'prono','partie','og','Stats')
 +`<div class="pv-per">${PF.onglets([['actuelle','Actuelle'],['precedente','Précédente'],['toutes','Toutes']],E.p,'periode','seg','Période')}</div>`
 +(l.length?`<section class="bloc bu pv-c" aria-label="Classement des pronos"><div class="l t">${COL.map(([n,k])=>`<button data-f="trie" data-v="${k}" aria-pressed="${E.tri===k}" type="button">${n}</button>`).join('')}</div><ul class="lignes">${t.map(lig).join('')}</ul></section>`
 :`<section class="bloc seule">${ico('prono')}<h2 class="cx-t">${E.p==='precedente'?'Pas de pronostics la saison précédente':'Aucun point pour le moment'}</h2><p>${E.p==='precedente'?'Aucun match noté sur la saison précédente.':'Le classement se remplit dès les premiers matchs notés.'}</p></section>`)}};
PF.geste('periode',b=>{if(E.p!==b.dataset.v){E.p=b.dataset.v;PF.redessine()}});
PF.geste('partie',b=>{if(b.dataset.v!=='prono')PF.toast('Cet onglet sera montré avec les Statistiques.')});
PF.geste('trie',b=>{const k=+b.dataset.v;if(E.tri===k)E.desc=!E.desc;else{E.tri=k;E.desc=k>0}PF.redessine()});
[['badges','l’armoire à badges'],['cloche','les notifications'],['reglages','les paramètres']].forEach(([k,n])=>PF.geste('ailleurs-'+k,()=>PF.toast(`Ouvre ${n}, comme aujourd’hui.`)));

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){E={a:0,b:0,sa:0,sb:0,p:'actuelle',tri:4,desc:true,...plus};if(plus.fait){E.sa=E.a;E.sb=E.b}}});
const P='Pronostic',V='Homme du match',C='Classement des pronos';
S(P,'prono','À remplir','prono',prono,{},["Les boutons + et − sont presque trois fois plus grands, et tout tient sans défiler : les dernières rencontres passent sous le prono.","Rien n'est coloré tant que tu n'as rien touché.","« 124 points » : on comprend que ce sont des points à gagner.","L'heure limite est écrite, et le bouton dit le score qu'il enregistre."]);
S(P,'prono-fait','Déjà enregistré','prono-fait',prono,{a:2,b:1,fait:1},["Change le score : le bouton revient.","Si tu pars sans enregistrer, l'appli demande avant, comme aujourd'hui."]);
S(P,'prono-dehors','À l’extérieur, nom très long','prono',prono,{dehors:1,long:'Olympique de Saint-Aubin-les-Tilleuls',a:1,b:1,fait:1,jamais:1},["L'équipe qui reçoit est toujours à gauche."]);
S(P,'prono-sanscote','Club sans cotes','prono',prono,{sanscote:1},["Un réglage du club : pas de points affichés, comme aujourd'hui."]);
S(P,'prono-tot','Pas encore ouvert','prono',prono,{tot:1},["Une vraie date, au lieu de « J−6 à 12 h, heure de Paris »."]);
S(P,'prono-ferme','Fermé','prono-fait',prono,{a:2,b:1,fait:1,ferme:'Le Live est désormais ouvert.'},["Les mots d'aujourd'hui."]);
S(P,'prono-coupe','La connexion coupe','prono',prono,{coupe:1,a:2,b:1,touche:1},["Touche « Enregistrer » : l'appli prévient que le prono est peut-être passé."]);
S(V,'vote','Je vote','vote',match,{},["Une ligne par joueur, buts et passes écrits en mots.","Une seule confirmation, puis le vote est définitif, comme aujourd'hui."]);
S(V,'vote-fait','J’ai déjà voté','vote-fait',match,{vote:1},["La fermeture du vote est écrite en toutes lettres."]);
S(V,'vote-fin','Le résultat','vote-fin',match,{clos:1},["Le rang est écrit, et la couronne est celle du terrain."]);
S(V,'vote-absent','Je n’étais pas présent','vote-fait',match,{absent:1},["Les mots d'aujourd'hui."]);
S(V,'vote-tot','Pas encore ouvert','vote-fait',match,{pasouvert:1,absent:1},["Les mots d'aujourd'hui."]);
S(V,'vote-panne','Pas de réseau','vote-fait',match,{panne:1},["« Réessayer » recharge la liste."]);
S(C,'pronos','La saison','pronos',pronos,{},["Touche un titre de colonne pour classer dessus : il est souligné, et ses chiffres sont en gras.","Ta ligne est en blanc, comme dans les autres classements."]);
S(C,'pronos-vide','Aucun point','pronos-vide',pronos,{vide:1},["Les mots d'aujourd'hui."]);
})();
