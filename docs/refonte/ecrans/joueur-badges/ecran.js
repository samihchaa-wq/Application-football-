/* Fiche joueur, classement du club sur une statistique (9), armoire à badges (10). */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage'),D=window.DESSINS;
let E={};
const s_=(n,m)=>`${n} ${m}${n>1?'s':''}`,ORD=n=>n===1?'1er':n+'e';

/* ================= les chiffres : [nom, matchs, victoires, nuls, buts, passes, homme du match] ================= */
const JOUEURS={
 saison:[['Karim Benali',10,6,2,7,2,3],['Hugo Lefort',9,6,1,9,1,2],['Théo Marchand',10,6,2,4,5,1],['Maximilien de la Roche-Vauvert',9,5,2,4,3,0],['Driss Amrani',8,5,1,3,0,1],['Yanis Costa',7,4,1,2,4,0],['Lucas Perrin',9,5,2,1,1,0],['Mathis Garnier',6,3,1,1,0,0],['Adam Keller',3,3,0,1,0,0],['Noé Vasseur',8,4,2,0,1,0],['Enzo Moretti',2,1,0,0,0,0]],
 avant:[['Karim Benali',22,13,3,17,0,4],['Hugo Lefort',20,12,3,14,0,3],['Théo Marchand',21,12,4,3,0,1],['Yanis Costa',12,6,2,5,0,2],['Noé Vasseur',4,3,0,1,0,0]],
 carriere:[['Karim Benali',58,34,9,41,6,9],['Hugo Lefort',71,42,12,45,2,7],['Théo Marchand',90,52,14,12,5,4],['Yanis Costa',33,18,5,14,4,3],['Noé Vasseur',12,7,2,1,1,0]]};
const TITRE={saison:'Saison 2026-2027',avant:'Saison 2025-2026',carriere:'Toutes ses saisons'},MINI={saison:5,avant:5,carriere:20};
/* les six chiffres de la fiche : nom sur la fiche, mot de la colonne, valeur, valeur écrite */
const pc=(a,b)=>b?a/b:0;
const ST={matchs:['Matchs','Matchs',j=>j[1],v=>v],victoires:['Victoires','Victoires',j=>Math.round(pc(j[2]*100,j[1])),v=>v+'&nbsp;%',1],buts:['Buts','Buts',j=>j[4],v=>v],passes:['Passes décisives','Passes',j=>j[5],v=>v],hdm:['Homme du match','Fois',j=>j[6],v=>v],moyenne:['Buts par match','Buts',j=>Math.round(pc(j[4],j[1])*100)/100,v=>v.toFixed(2).replace('.',','),1]};
const ORDRE=['matchs','victoires','buts','passes','hdm','moyenne'];
const classe=(k,p)=>{const [,,val,,moy]=ST[k],ok=j=>!moy||j[1]>=MINI[p],tri=(a,b)=>val(b)-val(a)||a[0].localeCompare(b[0],'fr'),l=JOUEURS[p].filter(ok).sort(tri);let r=0;
 return[...l.map((j,i)=>{if(!i||val(l[i-1])!==val(j))r=i+1;return[r,j]}),...JOUEURS[p].filter(j=>!ok(j)).sort(tri).map(j=>[0,j])]};
const initiales=n=>{const m=n.split(' ');return m[0][0]+m[m.length-1].split('-')[0][0]};
const PERIODES=[['saison','Saison'],['avant','Précédente'],['carriere','Carrière']];

/* ================= les badges ================= */
const GRIS='#66727f',BLEU='#1f6fb8',VIOLET='#7442b3',OR='#9a6c08',ROUGE='#b3182c';
/* dessin, couleur, nom, ce qu'il faut faire, ce que compte le nombre */
const B={machine:['couronne',OR,'Machine à buts','Finir meilleur buteur de la saison.','Saison'],triple:['trois',VIOLET,'Triplé','Marquer exactement trois buts au cours d’un même match.','En un match'],
 gachette:['cible',GRIS,'Première gâchette','Marquer 5 buts au cours d’une même saison.','Buts, saison',5],fidele:['maillot',BLEU,'Fidèle','Atteindre 50 matchs joués avec le club.','Matchs, carrière',50],confirme:['ballon',BLEU,'Buteur confirmé','Atteindre 25 buts marqués avec le club.','Buts, carrière',25],
 clutch:['chrono',ROUGE,'Clutch','Marquer le but de la victoire dans les cinq dernières minutes.','En un match'],boucher:['epees',ROUGE,'Le Boucher','Commettre une faute qui donne un penalty à l’adversaire.','En un match'],
 habitue:['present_jour',GRIS,'Habitué','Participer à 15 matchs au cours d’une même saison.','Matchs, saison',15],assidu:['present_jour',BLEU,'Assidu','Participer à 20 matchs au cours d’une même saison.','',20],pilier:['present_jour',VIOLET,'Pilier','Participer à 25 matchs au cours d’une même saison.','',25],incontournable:['present_jour',OR,'Incontournable','Participer à 30 matchs au cours d’une même saison.','',30],
 finisseur:['cible',BLEU,'Finisseur','Marquer 10 buts au cours d’une même saison.','Buts, saison',10],artilleur:['cible',VIOLET,'Artilleur','Marquer 20 buts au cours d’une même saison.','',20],goleador:['cible',OR,'Goleador','Marquer 30 buts au cours d’une même saison.','',30],
 canonnier:['ballon',VIOLET,'Canonnier','Atteindre 50 buts marqués avec le club.','Buts, carrière',50],records:['ballon',OR,'Chasseur de records','Atteindre 75 buts marqués avec le club.','',75]};
const FAMILLE={habitue:['habitue','assidu','pilier','incontournable'],finisseur:['gachette','finisseur','artilleur','goleador'],canonnier:['confirme','canonnier','records']};
const GAGNES=[['machine','',2],['triple',''],['gachette',7],['fidele',58],['confirme',41],['clutch','']],COURS=[['habitue',10],['finisseur',7],['canonnier',41]];
const AUSSI={machine:['Karim'],triple:['Karim','Hugo'],gachette:['Karim','Hugo'],fidele:['Hugo','Karim','Théo'],confirme:['Hugo','Karim'],clutch:['Karim'],boucher:['Yanis']};
const emb=(k,n='',cl='',et=0)=>`<i class="bd ${cl}" style="--c:${B[k][1]}">${et?`<u>${ico('etoile').repeat(et)}</u>`:''}${ico(B[k][0])}${n!==''?`<b>${n}</b>`:''}${cl.includes('ferme')?`<i class="cad">${ico('cadenas')}</i>`:''}</i>`;
const gagne=([k,n,et],armoire)=>`<button data-f="badge" data-v="${k}" type="button">${emb(k,n,'',et)}<span>${B[k][2]}${armoire&&E.porte===k?'<small class="porte">Arboré</small>':armoire&&E.neuf===k?'<small class="neuf">Nouveau</small>':`<small>${B[k][4]}</small>`}</span></button>`;

/* ================= la fiche ================= */
const MATCHS=[['Racing Corvenoire','20 décembre','Championnat, domicile','3 – 1','g',2,0,1],['FC Pont-Merlan','13 décembre','Championnat, extérieur','1 – 1','n',0,1],['Olympique de Saint-Aubin-les-Tilleuls','6 décembre','Amical, domicile','0 – 2','p_',0,0],['US Clairval','29 novembre','Championnat, extérieur','0 – 4','g',1,0],['AS Montcornu','22 novembre','Championnat, domicile','2 – 1','g',1,1]];
const MOTS={g:'Gagné',n:'Nul',p_:'Perdu'},LETTRE={g:'V',n:'N',p_:'D'};
const SAISONS=[['2024-2025',26,15,17,2],['2025-2026',22,13,17,4],['2026-2027',10,6,7,3]];
const EV={matchs:['Matchs',s=>s[1],v=>v],victoires:['Victoires',s=>Math.round(pc(s[2]*100,s[1])),v=>v+'&nbsp;%'],buts:['Buts',s=>s[3],v=>v],hdm:['Homme du match',s=>s[4],v=>v],moyenne:['Buts par match',s=>Math.round(pc(s[3],s[1])*100)/100,v=>v.toFixed(2).replace('.',',')]};
const barres=()=>{const [,val,dit]=EV[E.ev],m=Math.max(...SAISONS.map(val));return SAISONS.map((s,i)=>{const v=val(s);return`<div class="${v===m?'top':''}"><b>${dit(v)}</b><s><i style="transform:scaleY(${m?Math.max(v/m,.03).toFixed(3):0})"></i></s>${s[0]}${i===2?'<small>en cours</small>':''}</div>`}).join('')};
const chiffres=j=>{const p=E.p;return`<div class="jb-c">${ORDRE.map(k=>{const [nom,,val,dit,moy]=ST[k],suivi=!(k==='passes'&&p==='avant'),r=(classe(k,p).find(x=>x[1]===j)||[0])[0],assez=!moy||j[1]>=MINI[p],h=`<b>${suivi?dit(val(j)):'–'}</b><span>${nom}</span><em class="${r&&r<4&&val(j)?'r'+r:''}">${!suivi?'Pas suivies':!assez?`Moins de ${MINI[p]} matchs`:val(j)?ORD(r)+' du club':'Pas classé'}</em>`;
 return suivi?`<button class="jb-t" data-f="classement" data-v="${k}" type="button">${h}</button>`:`<div class="jb-t">${h}</div>`}).join('')}</div>`};
const bilan=j=>{const g=j[2],n=j[3],p=j[1]-g-n;return`<div class="dans"><div class="jb-barre" aria-hidden="true">${[['g',g],['n',n],['p_',p]].filter(x=>x[1]).map(([c,v])=>`<i class="${c}" style="flex:${v}"></i>`).join('')}</div><div class="jb-leg"><span><b class="g">${g}</b> victoire${g>1?'s':''}</span><span><b class="n">${n}</b> nul${n>1?'s':''}</span><span><b class="p_">${p}</b> défaite${p>1?'s':''}</span></div><div class="jb-forme"><span>Ses 5 derniers matchs, le plus récent à droite</span>${MATCHS.slice().reverse().map(m=>`<i class="${m[4]}" aria-label="${MOTS[m[4]]}">${LETTRE[m[4]]}</i>`).join('')}</div></div>`};
const match=m=>`<li><button class="ligne" data-f="ailleurs" data-v="le match" type="button"><span><strong>${m[0]}</strong><small>${m[1]}<br>${m[2]}</small>${m[5]||m[6]||m[7]?`<span class="jb-f">${m[5]?`<span>${D.BALLE}${s_(m[5],'but')}</span>`:''}${m[6]?`<span>${D.CRAMPON}${s_(m[6],'passe')}</span>`:''}${m[7]?`<span>${D.COURONNE}Homme du match</span>`:''}</span>`:''}</span><span class="jb-sc ${m[4]}"><b>${m[3].replace(/ /g,'&nbsp;')}</b>${MOTS[m[4]]}</span></button></li>`;
const vide=(t)=>`<div class="dans"><p>${t}</p></div>`;
const fiche=()=>{
 if(E.rien)return{titre:'Fiche joueur',retour:1,menu:'stats',centre:1,corps:`<section class="bloc seule">${ico('personne')}<h2 class="cx-t">Pas de fiche joueur</h2><p>Ce membre n’a encore joué aucun match avec l’équipe.</p></section>`};
 const j=JOUEURS[E.p][0];
 return{titre:'Fiche joueur',retour:1,menu:'stats',
 corps:`<section class="bloc bu jb-moi"><i class="av">KB</i><span><h2>Karim</h2><p>«&nbsp;Le Renard&nbsp;»</p></span>${E.sansbadge?'':emb('machine','','petit',2)}</section>`
 +PF.onglets(PERIODES,E.p,'periode','og','Période')
 +(E.neant&&E.p==='saison'?PF.bulle(TITRE.saison,vide('Aucun match sur cette période.')):PF.bulle(TITRE[E.p],chiffres(j))+PF.bulle('Bilan',bilan(j)))
 +(E.p==='carriere'?PF.bulle('Évolution',`<div class="dans"><div class="jb-ev">${Object.entries(EV).map(([k,[t]])=>`<button class="noir" data-f="evolue" data-v="${k}" aria-pressed="${k===E.ev}" type="button">${t}</button>`).join('')}</div><div class="jb-b">${barres()}</div></div>`):'')
 +PF.bulle('Derniers matchs',`<ul class="lignes jb-m">${MATCHS.map(match).join('')}</ul>`,'match')
 +PF.bulle('Badges',E.sansbadge?vide('Aucun badge gagné pour l’instant.'):`<div class="jb-g">${GAGNES.map(b=>gagne(b)).join('')}</div>`),
 apres(F){if(E.y!==undefined){$('.fc',F).scrollTop=E.y;E.y=undefined}}}};
PF.geste('periode',b=>{if(E.p===b.dataset.v)return;E.p=b.dataset.v;E.vu=0;PF.redessine()});
PF.geste('evolue',b=>{E.ev=b.dataset.v;$$('[data-f=evolue]',stage()).forEach(n=>n.setAttribute('aria-pressed',n===b));const [,val,dit]=EV[E.ev],m=Math.max(...SAISONS.map(val));$$('.jb-b>div',stage()).forEach((n,i)=>{const v=val(SAISONS[i]);n.classList.toggle('top',v===m);PF.mot($('b',n),String(dit(v)));$('s i',n).style.transform=`scaleY(${Math.max(v/m,.03).toFixed(3)})`})});

/* ================= le classement ================= */
PF.geste('classement',b=>{E.y0=$('.fc',stage()).scrollTop;E.de=1;E.k=b.dataset.v;E.vu=0;PF.page(classement,1)});
const classement=()=>{const [nom,col,val,dit,moy]=ST[E.k],sans=E.k==='matchs',pas=E.k==='passes'&&E.p==='avant',l=classe(E.k,E.p);let coupe=0;
 const rang=([r,j])=>{const moi=j[0]==='Karim Benali',h=`<i>${r||'–'}</i><i class="av">${initiales(j[0])}</i><span>${j[0].split(' ')[0]}</span><b>${dit(val(j))}</b>${sans?'':`<em>${j[1]}</em>`}`,av=!r&&!coupe?(coupe=1,`<li class="jb-note">Pas classés : moins de ${MINI[E.p]} matchs</li>`):'';return`${av}<li><button class="l${moi?' moi':''}" data-f="${moi?'fiche':'ailleurs'}" data-v="la fiche de ${j[0].split(' ')[0]}" type="button">${h}</button></li>`};
 return{titre:nom,menu:'stats',retour:E.de?()=>{E.y=E.y0;E.de=0;PF.page(fiche,-1)}:1,
 corps:PF.onglets(PERIODES,E.p,'periode','og','Période')+(pas?`<section class="bloc seule">${ico('bar_chart')}<h2 class="cx-t">Pas de passes décisives</h2><p>Les passes décisives n’étaient pas encore suivies sur cette période.</p></section>`
  :`<section class="bloc bu jb-cl${sans?' sans':''}" aria-label="Classement"><div class="l t"><span>Joueur</span><b>${col}</b>${sans?'':'<em>Matchs</em>'}</div><ul class="lignes">${l.map(rang).join('')}</ul></section>`),
 apres(F){if(E.vu)return;E.vu=1;const m=$('.moi',F),c=$('.fc',F);if(m)c.scrollTop=Math.max(0,m.getBoundingClientRect().top-c.getBoundingClientRect().top-c.clientHeight*.6)}}};
PF.geste('fiche',()=>{E.y=0;E.de=0;PF.page(fiche,E.de?-1:1)});

/* ================= l'armoire ================= */
const bloc=(t,n,h,cl='')=>`<section class="bloc bu ${cl}" aria-label="${t}"><div class="tete"><h3>${t}</h3><span>${s_(n,'badge')}</span></div>${h}</section>`;
const armoire=()=>({titre:'Armoire à badges',retour:1,actions:E.admin?[{f:'gere',nom:'Gérer les badges',ico:'bouclier'}]:[],centre:E.vide,
 corps:E.vide?`<section class="bloc seule">${ico('trophy')}<h2 class="cx-t">Ta collection est vide</h2><p>Joue des matchs pour en décrocher.</p></section>`
 :bloc('Débloqués',GAGNES.length,`<div class="jb-g">${GAGNES.map(b=>gagne(b,1)).join('')}</div>`)
 +bloc('En progression',COURS.length,`<ul class="lignes jb-p">${COURS.map(([k,n])=>`<li><button class="ligne" data-f="paliers" data-v="${k}" type="button">${emb(k,n,'petit')}<span><strong>${B[k][2]}</strong><small>${B[k][3]}</small><span class="jb-jauge"><i style="--n:${n*100/B[k][5]}%"></i>${n} sur ${B[k][5]}</span></span>${ico('suiv','va')}</button></li>`).join('')}</ul>`)
 +bloc('Badges mystères',7,`<div class="jb-g"><button data-f="badge" data-v="clutch" type="button">${emb('clutch')}<span>Clutch</span></button><button data-f="badge" data-v="boucher" type="button">${emb('boucher','','ferme')}<span>Le Boucher</span></button>${`<div><i class="bd mys">${ico('cadenas')}</i><span>Mystère</span></div>`.repeat(5)}</div>`)});
const tete=k=>{const g=GAGNES.find(x=>x[0]===k);return`<div class="jb-d">${emb(k,g?g[1]:'',g?'grand_':'grand_ ferme',g?g[2]:0)}<span><h2>${B[k][2]}</h2><p>${B[k][3]}</p></span></div>`};
PF.geste('badge',b=>{const k=b.dataset.v,a=AUSSI[k],moi=E.arm&&k!=='boucher';if(E.neuf===k){E.neuf='';E.relu=1}
 PF.ouvre(`${tete(k)}<div class="jb-q">Obtenu par ${s_(a.length,'joueur')}<ul>${a.map(n=>`<li><i class="av">${n[0]}</i>${n}</li>`).join('')}</ul></div>${moi?`<div class="choix"><button class="noir" data-f="fermeb" type="button">Fermer</button><button class="${E.porte===k?'noir':'rouge'}" data-f="arbore" data-v="${k}" type="button">${E.porte===k?'Ne plus arborer':'Arborer ce badge'}</button></div>`:'<div class="choix un"><button class="noir" data-f="fermeb" type="button">Fermer</button></div>'}`,1)});
PF.geste('gere',()=>PF.toast('Ouvre la gestion des badges, comme aujourd’hui.'));
const finb=()=>{PF.ferme();if(E.relu){E.relu=0;PF.redessine()}};
PF.geste('fermeb',finb);
PF.geste('arbore',b=>{const k=b.dataset.v,on=E.porte!==k;E.porte=on?k:'';E.relu=0;PF.ferme();PF.redessine();PF.toast(on?'Ce badge est affiché à côté de ton nom.':'Ce badge n’est plus affiché à côté de ton nom.')});
PF.geste('paliers',b=>{const k=b.dataset.v;PF.ouvre(`<h2>${B[k][4]}</h2><ul class="lignes jb-pal">${FAMILLE[k].map(x=>`<li class="${x===k?'ici':''}"><div class="ligne">${emb(x,B[x][5],'petit')}<span><strong>${B[x][2]}</strong><small>${B[x][3]}</small></span></div></li>`).join('')}</ul><div class="choix un"><button class="noir" data-f="non" type="button">Fermer</button></div>`,1)});

/* ================= les situations ================= */
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){E={p:'saison',k:'buts',ev:'buts',porte:'machine',neuf:'triple',...plus}}});
const F_='Fiche joueur',C='Classements',R='Armoire à badges';
S(F_,'joueur','Sa saison','joueur',fiche,{},["Touche un chiffre : le classement du club s'ouvre, et la flèche te ramène au même endroit.","Le rang garde ses couleurs : or, argent, bronze.","Derniers matchs : les buts et les passes sont écrits en mots, le résultat aussi."]);
S(F_,'joueur-carriere','Sa carrière','joueur-carriere',fiche,{p:'carriere'},["Évolution : sa meilleure saison est en or, la saison en cours est signalée.","Le choix est montré comme partout : rouge plein."]);
S(F_,'joueur-debut','Aucun match, aucun badge','joueur',fiche,{neant:1,sansbadge:1},["Les phrases d'aujourd'hui, dans leurs bulles."]);
S(F_,'joueur-rien','Pas de fiche','joueur',fiche,{rien:1},["Un membre qui n'a jamais joué."]);
S(C,'classement-buts','Les buts','classement-buts',classement,{},["Plus d'abréviations : « Buts » et « Matchs » en toutes lettres.","Le joueur d'où tu viens est en blanc : on le trouve d'un coup d'œil."]);
S(C,'classement-victoires','Les victoires','classement-victoires',classement,{k:'victoires'},["Ceux qui ont trop peu joué sont à part, et on dit pourquoi."]);
S(C,'classement-passes','Pas de passes suivies','classement-buts',classement,{k:'passes',p:'avant'},["Avant la saison 2026-2027, l'appli ne comptait pas les passes."]);
S(R,'armoire','Mes badges','armoire',armoire,{arm:1},["Ce que veut dire un badge est écrit dessous, en taille normale. Avant, c'était dedans, en 7 px.","Plus d'emojis : un dessin par sorte de badge. Habitué et Fidèle ne se ressemblent plus.","« 6 badges » au lieu de « 6 » tout seul."]);
S(R,'armoire-admin','Un responsable','armoire',armoire,{arm:1,admin:1},["Le bouclier, en haut, ouvre la gestion des badges."]);
S(R,'armoire-vide','Aucun badge','armoire-vide',armoire,{vide:1},["Les mots d'aujourd'hui."]);
})();
