/* Identité du club et maillots (16) : le nom, l'écusson et la liste des maillots sur une page ; un maillot à la fois, son aperçu toujours visible. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={},n0=0;
/* les mêmes couleurs et les mêmes noms que dans l'appli */
const COU=[['Blanc','#FFFFFF'],['Noir','#000000'],['Anthracite','#1B1F2A'],['Bleu nuit','#0B2545'],['Bleu roi','#1A4AC0'],['Bleu','#1F6FEB'],['Bleu ciel','#5BC0EB'],['Turquoise','#0E9F9A'],['Vert','#168A52'],['Vert clair','#7CB518'],['Jaune','#FBE80C'],['Orange clair','#F5A300'],['Orange','#E8590C'],['Rouge','#D62828'],['Bordeaux','#7A1F2B'],['Rose','#C2185B'],['Violet','#7B2CBF'],['Gris','#8D99AE']];
const MOD=[['uni','Uni'],['rayures','Rayures verticales'],['bandes','Bandes horizontales'],['diago','Bande diagonale']];
const lum=h=>{const[r,v,b]=[1,3,5].map(i=>{const x=parseInt(h.substr(i,2),16)/255;return x<=.03928?x/12.92:((x+.055)/1.055)**2.4});return .2126*r+.7152*v+.0722*b};
/* le dessin de l'appli, au même tracé. Une tenue vaut [corps, manches et col, modèle] */
const maillot=([c,t,m])=>{const id='im'+(++n0),L=290/6,H=552/6,mo=m==='rayures'?[1,3,5].map(i=>`<rect x="${115+L*i}" y="28" width="${L}" height="552"/>`).join(''):m==='bandes'?[1,3,5].map(i=>`<rect x="115" y="${28+H*i}" width="290" height="${H}"/>`).join(''):m==='diago'?'<path d="M115 28h69.6L405 447.5V580h-69.6L115 160.5z"/>':'',
 d='M190 28Q260 70 330 28L430 60Q490 85 502 200L418 232 405 152V560Q405 580 385 580H135Q115 580 115 560V152L102 232 18 200Q30 85 90 60Z';
 return`<svg class="im-m" viewBox="8 16 504 576" aria-hidden="true"><clipPath id="${id}"><path d="${d}"/></clipPath><path d="${d}" fill="${c}"/><g clip-path="url(#${id})" fill="${t}">${mo}<path d="M410 190 496 163 502 200 418 232ZM110 190 24 163 18 200 102 232ZM190 28Q260 70 330 28 326 64 260 74 194 64 190 28Z"/></g><path d="${d}" fill="none" stroke="${lum(c)<.12?'#98a3b0':'rgba(0,0,0,.35)'}" stroke-width="9" stroke-linejoin="round"/></svg>`};
const copie=x=>JSON.parse(JSON.stringify(x));
const actifs=()=>E.m.filter(k=>k.on&&!k.sup);

/* ================= la page du club ================= */
const change=()=>E.nom.trim()!==E.nom0||E.court.trim()!==E.court0;
const quitte=(oui)=>PF.question('Quitter sans enregistrer&nbsp;?','Tes changements seront perdus.','Quitter',oui,'Rester');
const ligne=(k,i)=>`<li data-cle="k${i}"><button class="ligne im-l${k.on?'':' off'}" data-f="ouvre" data-v="${i}" type="button"><i class="im-paire">${maillot(k.j)}${maillot(k.g)}</i><span>${k.nom}<small>${k.on?'Proposé pour les matchs':'Pas proposé pour les matchs'}</small></span>${ico('suiv','va')}</button></li>`;
const club=()=>{const sup=E.m.map((k,i)=>[k,i]).filter(([k])=>k.sup);return{titre:'Identité et maillots',retour:change()?()=>quitte(()=>PF.toast('Ouvre les réglages du club, comme aujourd’hui.')):1,
 corps:PF.bulle('Le club',`<div class="im-club"><img src='${window.ECUSSON}' class="${E.logo?'neuf':''}" alt="Écusson du club"><div><button class="noir" data-f="logo" type="button">${E.logo?'Changer l’écusson':'Choisir un écusson'}</button>${E.logo?'<button class="noir" data-f="sansLogo" type="button">Retirer</button>':''}</div></div><div class="dans im-champs">${PF.champ({id:'nom',nom:'Nom du club',valeur:E.nom,remplir:'organization'})}${PF.champ({id:'court',nom:'Nom court',valeur:E.court,remplir:'off',aide:'2 à 12 lettres, là où la place manque.'})}</div>`)
 +PF.bulle('Maillots',`<ul class="lignes">${E.m.map((k,i)=>k.sup?'':ligne(k,i)).join('')}</ul><div class="dans"><button class="noir" data-f="ajoute" type="button">${ico('ajouter')}Ajouter un maillot</button></div>`)
 +(sup.length?`<section class="bloc bu" data-cle="sup"><button class="tete" data-f="deplie" aria-expanded="${!!E.sup}" type="button"><h3>Maillots supprimés</h3></button><div class="pli"><div><ul class="lignes">${sup.map(([k,i])=>`<li class="ligne im-l"><i class="im-paire">${maillot(k.j)}</i><span>${k.nom}</span><button class="noir" data-f="restaure" data-v="${i}" type="button">Restaurer</button></li>`).join('')}</ul></div></div></section>`:''),
 bas:change()?`<button class="rouge" data-f="enregistre" type="button">Enregistrer</button>`:''}};
PF.geste('logo',()=>{E.logo=1;PF.redessine();PF.toast('Écusson enregistré.')});
PF.geste('sansLogo',()=>PF.question('Retirer l’écusson&nbsp;?','L’appli affichera l’écusson neutre à la place.','Retirer l’écusson',()=>{E.logo=0;PF.redessine();PF.toast('Écusson retiré.')}));
addEventListener('input',e=>{const c=e.target.closest&&e.target.closest('.champ');if(!c||!stage().contains(c))return;const k=c.dataset.c;
 if(k==='nom'||k==='court'){const a=change();E[k]=e.target.value;if(a!==change()){const v=e.target,p=v.selectionStart;PF.redessine();const x=$(`.champ[data-c=${k}] input`,stage());x.focus();x.setSelectionRange(p,p)}}
 if(k==='maillot'){E.t.nom=e.target.value;bouton()}});
PF.geste('enregistre',()=>{const n=PF.net(E.nom),c=PF.net(E.court),a=n.length<2||n.length>80?'Entre 2 et 80 caractères.':'',b=c.length<2||c.length>12?'Entre 2 et 12 caractères.':'';PF.faute('court',b);PF.faute('nom',a);if(a||b)return;E.nom=E.nom0=n;E.court=E.court0=c;PF.redessine();PF.toast('Nom du club enregistré.')});
PF.geste('restaure',b=>{const k=E.m[b.dataset.v];k.sup=0;k.on=1;E.sup=1;PF.redessine();PF.toast(`${k.nom} est de nouveau proposé.`)});

/* ================= un maillot ================= */
const ouvre=i=>{E.i=i;E.t=copie(E.m[i]);E.qui='j';E.part=0;PF.page(tenue,1)};
PF.geste('ouvre',b=>ouvre(+b.dataset.v));
PF.geste('ajoute',()=>{const k=copie(E.m.find(k=>!k.sup));k.nom=`Maillot ${E.m.filter(k=>!k.sup).length+1}`;k.on=1;k.neuf=1;E.i=E.m.length;E.t=k;E.qui='j';E.part=0;PF.page(tenue,1)});
const net=k=>JSON.stringify([k.nom.trim(),k.on,k.j,k.g]),touche=()=>E.t.neuf||net(E.t)!==net(E.m[E.i]);
const bouton=()=>{const b=$('.rep .rouge',stage());if(b)b.disabled=!touche()};
const NOMS={j:'Joueurs',g:'Gardien'},DE={j:'des joueurs',g:'du gardien'};
const vues=()=>['j','g'].map(q=>`<button data-f="qui" data-v="${q}" aria-pressed="${E.qui===q}" type="button">${maillot(E.t[q])}<span>${NOMS[q]}</span></button>`).join('');
const modeles=()=>MOD.map(([m,n])=>`<button role="radio" data-f="modele" data-v="${m}" aria-checked="${E.t[E.qui][2]===m}" type="button">${maillot([E.t[E.qui][0],E.t[E.qui][1],m])}${n}</button>`).join('');
const couleurs=()=>COU.map(([n,h])=>`<button role="radio" data-f="couleur" data-v="${h}" aria-checked="${E.t[E.qui][E.part]===h}" type="button"><i style="--c:${h};color:${lum(h)>.3?'#0b0f14':'#fff'}">${ico('check')}</i>${n}</button>`).join('');
const maj=()=>{$('.im-vue',stage()).innerHTML=vues();$('.im-mod',stage()).innerHTML=modeles();bouton()};
const coche=(sel,b)=>$$(sel+' button',stage()).forEach(n=>n.setAttribute('aria-checked',n===b));
const tenue=()=>({titre:E.t.neuf?'Nouveau maillot':E.m[E.i].nom,retour:touche()?()=>touche()?quitte(()=>PF.page(club,-1)):PF.page(club,-1):()=>touche()?quitte(()=>PF.page(club,-1)):PF.page(club,-1),
 corps:`<section class="im-vue" aria-label="Aperçu">${vues()}</section>`
 +PF.bulle(`Modèle ${DE[E.qui]}`,`<div class="im-mod" role="radiogroup" aria-label="Modèle">${modeles()}</div>`)
 +PF.bulle(`Couleurs ${DE[E.qui]}`,`<div class="im-seg">${PF.onglets([[0,'Maillot'],[1,'Manches et col']],E.part,'part','seg','Partie à colorer')}</div><div class="im-cou" role="radiogroup" aria-label="Couleur">${couleurs()}</div>`)
 +PF.bulle('Ce maillot',`<div class="dans">${PF.champ({id:'maillot',nom:'Nom du maillot',valeur:E.t.nom,remplir:'off'})}</div><ul class="lignes"><li><button class="gard" role="switch" data-f="propose" aria-checked="${!!E.t.on}" type="button"><span>Proposé pour les matchs</span><i></i></button></li></ul>`)
 +(E.t.neuf?'':`<div class="im-suppr"><button class="noir" data-f="supprime" type="button">Supprimer ce maillot</button></div>`),
 bas:`<button class="rouge" data-f="garde"${touche()?'':' disabled'} type="button">Enregistrer</button>`});
PF.geste('qui',b=>{if(E.qui===b.dataset.v)return;E.qui=b.dataset.v;PF.redessine()});
PF.geste('part',b=>{if(E.part===+b.dataset.v)return;E.part=+b.dataset.v;PF.redessine()});
PF.geste('modele',b=>{E.t[E.qui][2]=b.dataset.v;maj()});
PF.geste('couleur',b=>{E.t[E.qui][E.part]=b.dataset.v;coche('.im-cou',b);maj();const m=$('.im-vue [aria-pressed=true] .im-m',stage());PF.anime(m,[{transform:'scale(1.07)'},{transform:'none'}],{duration:380})});
PF.geste('propose',b=>{if(E.t.on&&!E.t.neuf&&E.m[E.i].on&&actifs().length<2){PF.toast('Garde au moins un maillot proposé.');return}E.t.on=!E.t.on;b.setAttribute('aria-checked',E.t.on);bouton()});
PF.geste('garde',()=>{const n=PF.net(E.t.nom),f=!n?'Donne un nom au maillot.':n.length>20?'20 lettres au plus.':'';PF.faute('maillot',f);if(f)return;E.t.nom=n;delete E.t.neuf;E.m[E.i]=E.t;PF.page(club,-1);PF.toast('Maillot enregistré.')});
PF.geste('supprime',()=>actifs().length<2&&E.m[E.i].on?PF.toast('Garde au moins un maillot proposé.'):PF.question(`Supprimer ${E.m[E.i].nom}&nbsp;?`,'Il ne sera plus proposé. Les matchs déjà joués le gardent, et tu pourras le restaurer.','Supprimer le maillot',()=>{E.m[E.i].sup=1;E.m[E.i].on=0;PF.page(club,-1);PF.toast('Maillot supprimé.')}));

/* ================= les situations ================= */
const K=()=>[{nom:'Domicile',on:1,j:['#D62828','#FFFFFF','uni'],g:['#168A52','#FFFFFF','uni']},{nom:'Extérieur',on:1,j:['#000000','#D62828','rayures'],g:['#FBE80C','#000000','uni']},{nom:'Troisième',on:0,j:['#0B2545','#FFFFFF','diago'],g:['#7B2CBF','#FFFFFF','uni']}];
const N='Étoile Sportive de Valbrume-Tilleuls',C='ES Valbrume';
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){E={nom:N,nom0:N,court:C,court0:C,logo:0,m:K(),...plus};if(E.i!==undefined){E.t=copie(E.m[E.i]);E.qui=E.qui||'j';E.part=E.part||0}}});
S('Le club','identite','Nom, écusson et maillots','identite',club,{},['Le nom, l’écusson et les maillots sont sur la même page.','« Enregistrer » n’apparaît que si tu changes un nom.']);
S('Le club','un-seul','Un seul maillot','identite',club,{m:K().slice(0,1)},['Le dernier maillot proposé ne peut pas être supprimé.']);
S('Le club','supprimes','Un maillot supprimé','identite',club,{m:K().map((k,i)=>i===2?{...k,sup:1}:k)},['Un maillot supprimé se restaure d’un geste.']);
S('Un maillot','maillot','Maillot à domicile','maillots',tenue,{i:0},['L’aperçu reste en haut : tu vois le résultat à chaque couleur.','Chaque couleur porte son nom, et les pastilles sont assez grandes pour un doigt.','Touche « Gardien » pour passer à sa tenue.']);
S('Un maillot','maillot-noir','Maillot noir','maillots-noir',tenue,{i:1},['Les couleurs sombres ont un tour clair : elles ne se perdent plus dans le fond.']);
S('Un maillot','maillot-gardien','La tenue du gardien','maillots',tenue,{i:0,qui:'g'},['Même page, mêmes choix, pour le gardien.']);
})();
