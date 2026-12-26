/* Les Statistiques (7) : les joueurs et l'équipe. Le classement des pronos est dans ecrans/pronos-vote. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage'),NB='\u00a0';
let E={};
const PER=[['actuelle','Actuelle'],['precedente','Précédente'],['toutes','Toutes']];
/* ================= les joueurs : nom, initiales, matchs, buts, passes, clean sheets, homme du match, gagnés, nuls, perdus ================= */
const L={actuelle:[['Corentin','CO',11,6,4,3,2,7,2,2],['Hugo','HU',11,2,3,3,1,7,2,2],['Karim','KB',10,7,2,3,3,6,2,2],['Gaël','GA',10,5,1,3,1,6,2,2],['Pierre-Emmanuel','PI',10,0,2,2,0,6,1,3],['Yanis','YA',10,0,0,3,2,6,2,2],['Théo','TH',10,1,5,3,1,6,2,2],['Margaux','MA',9,3,3,2,1,5,2,2],['Rayan','RA',9,2,0,3,0,6,1,2],['Samba','SA',8,1,1,2,0,5,1,2],['Thomas Ra.','TR',7,0,1,2,0,4,1,2],['Tiago','TI',7,1,0,1,0,4,2,1],['Baptiste','BA',5,0,0,1,0,3,1,1],['Adam','AD',3,0,0,1,0,2,0,1]],
 precedente:[['Corentin','CO',24,11,0,6,3,14,4,6],['Karim','KB',22,17,0,6,4,13,3,6],['Yanis','YA',22,0,0,7,2,13,4,5],['Hugo','HU',20,4,0,5,3,12,3,5],['Pierre-Emmanuel','PI',19,1,0,5,1,11,3,5],['Samba','SA',15,3,0,4,0,8,3,4]],
 toutes:[['Pierre-Emmanuel','PI',142,9,2,31,6,78,24,40],['Corentin','CO',118,54,4,28,17,69,19,30],['Hugo','HU',104,21,3,25,8,60,17,27],['Samba','SA',77,12,1,18,3,43,13,21],['Karim','KB',58,41,2,14,9,34,9,15],['Yanis','YA',55,0,0,16,5,32,9,14],['Margaux','MA',30,8,3,7,2,17,5,8],['Théo','TH',10,1,5,3,1,6,2,2]]};
/* le mot de la colonne, puis son nom entier, écrit en haut du tableau */
const COL=[['Matchs','Matchs joués'],['Buts','Buts'],['Passes','Passes décisives'],['Clean sheets','Clean sheets, les matchs sans but encaissé'],['Homme du match','Homme du match'],['Gagnés','Matchs gagnés'],['Nuls','Matchs nuls'],['Perdus','Matchs perdus']];
const PORTE={Corentin:'confirme',Hugo:'triple',Karim:'buteur','Gaël':'p-gachette','Pierre-Emmanuel':'fidele','Théo':'clutch',Samba:'fidele'};
const sans=(k)=>k===2&&E.p==='precedente';/* les passes n'étaient pas encore suivies */
const joueurs=()=>{const k=E.tri,nom=k<0,v=j=>j[k+2],sens=E.desc?1:-1,l=L[E.p].slice().sort((a,b)=>nom?sens*a[0].localeCompare(b[0],'fr'):sens*(v(b)-v(a))||a[0].localeCompare(b[0],'fr'));let r=0;
 return`<section class="bloc bu st-c" aria-label="Statistiques des joueurs"><div class="st-t"><p>Classés par <b>${nom?'nom':COL[k][1][0].toLowerCase()+COL[k][1].slice(1)}</b></p><div class="st-x"><div class="st-g"><button class="st-q" data-f="trie" data-v="-1" aria-pressed="${nom}" type="button">Joueur</button>${COL.map(([n],i)=>`<button data-f="trie" data-v="${i}" aria-pressed="${i===k}" type="button">${n}</button>`).join('')}</div></div></div><div class="st-x"><ul class="lignes">${l.map((j,i)=>{if(!i||nom||v(l[i-1])!==v(j))r=i+1;const rang=nom||v(j)||!k?r:'–';
 return`<li data-cle="${j[0]}"><button class="st-g st-l${j[0]==='Karim'?' moi':''}" data-f="fiche" data-v="${j[0]}" type="button"><span class="st-q"><i>${sans(k)?'–':rang}</i>${PHOTO(j[0],j[1])}<strong>${j[0]}</strong>${PORTE[j[0]]?`<img src='${window.EMBLEMES[PORTE[j[0]]]}' alt="">`:''}</span>${COL.map(([n],x)=>`<em class="${x===k?'tri':''}">${sans(x)?'–':j[x+2]}</em>`).join('')}</button></li>`}).join('')}</ul></div></section>`};
/* les titres et les chiffres glissent ensemble. On voit toujours la moitié de la colonne suivante : on comprend que ça glisse */
const glisse=F=>{const X=$$('.st-x',F);if(!X.length)return;const w=X[0].clientWidth-$('.st-q',F).offsetWidth,n=Math.max(1,Math.floor(w/46-.5))+.5;$('.st-c',F).style.setProperty('--col',w/n+'px');
 X.forEach(x=>{x.scrollLeft=E.x||0;x.addEventListener('scroll',()=>{E.x=x.scrollLeft;X.forEach(y=>{if(y!==x&&Math.abs(y.scrollLeft-E.x)>.5)y.scrollLeft=E.x})},{passive:true})})};

/* ================= l'équipe ================= */
const T={actuelle:{g:7,n:2,p:2,bp:28,bc:12,der:'VVDNV',ec:{'-2':1,'-1':1,0:2,1:2,2:2,3:1,4:1,6:1},se:[[4,'du 13 septembre au 11 octobre 2026'],[6,'du 13 septembre au 8 novembre 2026'],[1,'le 22 novembre 2026'],[2,'du 6 au 13 décembre 2026']]},
 precedente:{g:14,n:4,p:6,bp:55,bc:34,ec:{'-4':1,'-2':2,'-1':3,0:4,1:5,2:4,3:3,4:1,7:1},se:[[5,'du 1er mars au 5 avril 2026'],[8,'du 1er mars au 3 mai 2026'],[2,'du 9 au 16 novembre 2025'],[4,'du 2 au 30 novembre 2025']]},
 toutes:{g:81,n:25,p:42,bp:331,bc:217,ec:{'-7':1,'-5':2,'-4':4,'-3':7,'-2':12,'-1':16,0:25,1:24,2:21,3:14,4:9,5:6,6:4,7:2,9:1},se:[[9,'du 3 mars au 12 mai 2024'],[14,'du 21 janvier au 2 juin 2024'],[4,'du 6 au 27 octobre 2019'],[7,'du 6 octobre au 24 novembre 2019']]}};
const RIEN={g:0,n:0,p:0,bp:0,bc:0,ec:{},se:[[0,''],[0,''],[0,''],[0,'']]};
/* des pourcentages entiers dont la somme fait toujours 100, comme dans l'appli */
const cent=l=>{const t=l.reduce((a,b)=>a+b,0);if(!t)return l.map(()=>0);const x=l.map(v=>v*100/t),r=x.map(Math.floor);let m=100-r.reduce((a,b)=>a+b,0);l.map((_,i)=>i).sort((a,b)=>x[b]-r[b]-x[a]+r[a]).forEach(i=>{if(m-->0)r[i]++});return r};
const rond=l=>{const t=l.reduce((a,b)=>a+b,0),R=50,C=2*Math.PI*R,trou=l.filter(Boolean).length>1?3:0;let d=0;
 return`<div class="st-r"><svg viewBox="0 0 120 120" aria-hidden="true"><circle cx="60" cy="60" r="${R}" class="fond"/>${l.map((v,i)=>{if(!v)return'';const n=v/t*C,h=`<circle cx="60" cy="60" r="${R}" class="${'gnd'[i]}" stroke-dasharray="${Math.max(1,n-trou).toFixed(2)} ${C.toFixed(2)}" stroke-dashoffset="${(-d-trou/2).toFixed(2)}"/>`;d+=n;return h}).join('')}</svg><p><b>${t}</b>match${t>1?'s':''}</p></div>`};
const MOT={V:['g','Victoire'],N:['n','Nul'],D:['d','Défaite']};
const barres=ec=>{const k=Object.keys(ec).map(Number),a=Math.min(0,...k),b=Math.max(0,...k),m=Math.max(...Object.values(ec)),l=[];for(let i=a;i<=b;i++)l.push(i);
 return`<div class="st-b" tabindex="-1"><div style="--n:${l.length}">${l.map(i=>`<div class="${i<0?'d':i?'g':'n'}"><b>${ec[i]||''}</b><s><i style="transform:scaleY(${((ec[i]||0)/m).toFixed(3)})"></i></s><span>${Math.abs(i)}</span></div>`).join('')}</div></div>`};
const SER=[['g','victoires d’affilée'],['g','matchs sans défaite'],['d','défaites d’affilée'],['d','matchs sans victoire']];
const un=t=>t.replace('victoires','victoire').replace('matchs','match').replace('défaites','défaite');
const equipe=()=>{const d=E.vide?RIEN:T[E.p],l=[d.g,d.n,d.p],pc=cent(l),n=d.g+d.n+d.p,moy=v=>(n?v/n:0).toFixed(2).replace('.',','),df=d.bp-d.bc;
 return PF.bulle('Bilan',`<div class="st-bi">${rond(l)}<ul>${['Victoires','Nuls','Défaites'].map((t,i)=>`<li class="${'gnd'[i]}"><i></i><span>${t}</span><b>${l[i]}</b><em>${pc[i]}${NB}%</em></li>`).join('')}</ul></div>${d.der&&E.p==='actuelle'?`<div class="st-d"><span>Derniers matchs, le plus récent à droite</span>${[...d.der].map(x=>`<i class="${MOT[x][0]}" role="img" aria-label="${MOT[x][1]}">${x}</i>`).join('')}</div>`:''}`)
 +PF.bulle('Buts',`<div class="st-bu"><p class="g"><b>${d.bp}</b>marqués<small>${moy(d.bp)} par match</small></p><p class="d"><b>${d.bc}</b>encaissés<small>${moy(d.bc)} par match</small></p></div><p class="st-df">Différence de buts<b class="${df>0?'g':df<0?'d':'n'}">${df>0?'+'+df:df<0?'−'+-df:df}</b></p>`)
 +(Object.keys(d.ec).length?PF.bulle('Écart de score',`<div class="st-ec"><p>Nombre de matchs selon l’écart de buts final</p><div class="st-le">${[['d','Défaites'],['n','Nuls'],['g','Victoires']].map(([c,t])=>`<span class="${c}"><i></i>${t}</span>`).join('')}</div>${barres(d.ec)}<p class="st-ax">Écart de buts</p></div>`):'')
 +PF.bulle('Séries',`<div class="st-se">${SER.map(([c,t],i)=>{const [v,q]=d.se[i];return`<div class="${v?c:''}"><b>${v}</b><strong>${v>1?t:un(t)}</strong><small>${q||'Aucune série'}</small></div>`}).join('')}</div>`)};

/* ================= la page ================= */
const ACTS=[{f:'h-badges',nom:'Armoire à badges',ico:'workspace_premium'},{f:'h-cloche',nom:'Notifications',ico:'notifications'},{f:'h-reglages',nom:'Paramètres',ico:'settings'}];
const seule=(i,t,p,b='')=>`<section class="bloc seule">${ico(i)}<h2 class="st-v">${t}</h2><p>${p}</p>${b}</section>`;
const page=()=>({titre:'Stats',menu:'stats',actions:ACTS,
 corps:PF.onglets([['joueurs','Joueurs'],['equipe','Équipe'],['prono','Prono']],E.o,'partie','og','Stats')+`<div class="st-per">${PF.onglets(PER,E.p,'periode','seg','Période')}</div>`
 +(E.panne?seule('wifi_off','Statistiques indisponibles','Pas de connexion. Vérifie ton réseau, puis réessaie.','<button class="noir" data-f="reessaie" type="button">Réessayer</button>')
  :E.o==='equipe'?equipe():E.vide?seule('bar_chart','Pas encore de statistiques',E.p==='precedente'?'Aucune statistique pour la saison précédente.':'Les stats apparaîtront après le premier match validé.'):joueurs()),apres:glisse});
PF.geste('trie',b=>{const k=+b.dataset.v;if(E.tri===k)E.desc=!E.desc;else{E.tri=k;E.desc=true}PF.redessine()});
PF.geste('periode',b=>{if(E.p!==b.dataset.v){E.p=b.dataset.v;PF.redessine()}});
PF.geste('partie',b=>{const v=b.dataset.v;if(v===E.o)return;if(v==='prono'){PF.toast('Ouvre le classement des pronos, déjà dessiné.');return}E.o=v;PF.redessine();$('.fc',stage()).scrollTop=0});
PF.geste('fiche',b=>PF.toast(`Ouvre la fiche de ${b.dataset.v}, déjà dessinée.`));
PF.geste('reessaie',()=>{E.panne=0;PF.redessine()});
[['badges','l’armoire à badges'],['cloche','les notifications'],['reglages','les paramètres']].forEach(([k,n])=>PF.geste('h-'+k,()=>PF.toast(`Ouvre ${n}, comme aujourd’hui.`)));

const S=(groupe,id,nom,avant,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran:page,dit,debut(){E={o:'joueurs',p:'actuelle',tri:0,desc:true,...plus}}});
S('Les joueurs','stats','La saison','stats',{},["Une ligne par joueur, comme aujourd'hui. Le joueur reste à gauche, les chiffres glissent vers la droite.","Plus d'abréviations : les mots sont en haut des colonnes, et y restent quand on descend.","Une ligne dit toujours sur quoi on classe. Touche une colonne pour changer, encore une fois pour inverser.","Les photos sont là, et ta ligne est en blanc.","Le badge porté par chaque joueur est à droite, comme aujourd'hui. Les badges ne sont pas redessinés."]);
S('Les joueurs','stats-buts','Classés par buts','stats-buts',{tri:1},["Un joueur à zéro n'a pas de rang, comme aujourd'hui."]);
S('Les joueurs','stats-vide','Aucun match joué','stats-vide',{vide:1},["Les mots d'aujourd'hui."]);
S('Les joueurs','stats-panne','Pas de réseau','stats-vide',{panne:1},["Un bouton pour réessayer."]);
S('L’équipe','equipe','La saison','equipe',{o:'equipe'},["Les mêmes blocs, dans le même ordre.","On sait de quel côté est le dernier match.","Les dates des séries sont en toutes lettres."]);
S('L’équipe','equipe-debut','Aucun match joué','equipe-vide',{o:'equipe',vide:1},["Une série de zéro reste neutre, comme aujourd'hui."]);
})();
