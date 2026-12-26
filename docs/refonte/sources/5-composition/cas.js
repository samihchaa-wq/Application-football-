/* Les situations de l'onglet Compo. Chacune décrit l'accueil (dessous), la fiche (fi) et la composition (compo). Les données sont celles des captures de l'appli actuelle. */
(function(){
const NOUS='Étoile Sportive de Valbrume-Tilleuls',EUX='FC Pont-Merlan',ADR='Stade des Tilleuls, 4 rue du Lavoir';
/* les maillots du club, tels que l'admin les règle dans l'appli : corps, manches et col, motif ; puis ceux du gardien */
const M=(nom,j,g)=>({nom,j:PF.tenue(...j),g:PF.tenue(...g,0,1)}),NOIR='#1d2622';
PF.maillots=()=>PF.kits||(PF.kits=[M('Domicile',['#e01b36','#ffffff'],['#ffc21f',NOIR]),M('Extérieur',['#ffffff','#e01b36'],['#7b4bd6','#ffffff']),
 M('Rayures',['#1a4ac0','#ffffff',1],['#ffc21f',NOIR])]);

/* --- la fiche --- */
const JOUEURS=[['Driss','DR'],['Thomas Ra.','TR'],['Thomas Pe.','TP'],['Pierre-Emmanuel','PI'],['Margaux','MA'],['Baptiste','BA'],['Samba','SA'],['Aurélien','AU'],['Tiago','TI'],['Gaël','GA'],['Corentin','CO'],['Rayan','RA'],['Nassim','NA'],['Hugo','HU'],['Yanis','YA',1]];
const CONV=[['Franck','FD',{coach:1}],...JOUEURS.map(([n,i])=>[n,i])],ABS=[['Sofiane','SO'],['Abdoulaye','AB']],SANS=[['Moussa','MO'],['Élodie','ÉL',{fois:1}],['Quentin','QU',{fois:2}]];
const L=(d,s,r)=>({d,s,r}),REN=[L('20 septembre 2026','1 – 1','nul'),L('22 mars 2026','3 – 0','gagne'),L('5 octobre 2025','2 – 4','perdu')];
const Q=(j,d,a,h)=>({j,d,a,h});
const FI={quand:Q('Dimanche','3 janvier','2027','10h00'),rdv:'09h15',maillot:0,onglets:['info','effectif','compo','prono'],ouvre:'compo',ren:REN,resp:1,moi:'Franck',limite:16,eff:{conv:CONV,att:[],abs:ABS,sans:SANS}};
const B={titre:'Prochain match',comp:'Championnat · J11',eq:[NOUS,EUX],txt:'10h00',ha:'Dimanche<br>3 janvier',hb:'',adr:ADR,zone:'pa',rep:'present',scene:'cercle',o:{places:16,n:15,coach:1},outils:[],
 der:{d:'Dimanche 20 décembre',comp:'Championnat · J10',a:'US Carvannes',s:'2 – 2',b:NOUS,r:'nul',ad:'Stade Émile-Roux, 12 route du Moulin'},
 plus:{prono:'L’onglet Prono est dans sa propre page.',live:'L’onglet Live est dans sa propre page.'}};
/* un quart d'heure avant le coup d'envoi : l'accueil montre l'horloge, l'onglet Live s'ouvre */
const QUART={titre:'En direct',zone:'live',scene:'horloge',txt:'10h00',ha:'Pas commencé',hb:'',chrono:0,o:{eau:1},rep:null};

/* --- la composition --- */
const ONZE='GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|DD:Thomas Ra.|MDG:Aurélien|MDD:Nassim|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Hugo',BANC='Driss|Thomas Pe.|Baptiste|Rayan';
const FOIS='Driss:2|Thomas Pe.:3|Baptiste:1|Rayan:2|Hugo:1!|Nassim:2!|Gaël:1',COACH=['Franck','FD'];
PF.groupes=['Le coach','Les joueurs','Match entre nous','Autres cas'];
const E=(id,g,nom,o,compo,fi)=>PF.reg(Object.assign({},B,o,{id,g,nom,compo:Object.assign({joueurs:JOUEURS,modele:ONZE,coach:COACH},compo),fi:Object.assign({},FI,fi)}));

E('vide',0,'Le terrain est vide',{avant:'vide',dit:[
 "Sur la pelouse : une photo et un prénom par joueur, rien d'autre.",
 "Touche une place : les remplaçants montent sous ton pouce. Tu en choisis un, il part à sa place, et la place libre suivante s'allume toute seule. Aujourd'hui, il faut descendre, choisir, puis remonter.",
 "Tu peux aussi toucher d'abord le joueur, ou le glisser du doigt, comme aujourd'hui.",
 "« Simuler une composition » remplit le terrain : chacun rejoint sa place, l'un après l'autre.",
 "Les prénoms ont tous la même taille. Aujourd'hui, les plus longs rapetissent."]},{vue:'prepare',fois:FOIS});
E('prete',0,'L’équipe est placée',{avant:'prete',dit:[
 "Touche un joueur : tu choisis qui prend sa place, ou tu le remets sur le banc.",
 "Les joueurs de côté s'écartent de la ligne de touche : leur prénom reste entièrement sur la pelouse.",
 "Les petits chiffres quittent le terrain. Ils restent sur le banc, là où tu choisis, avec enfin une ligne qui les explique.",
 "« Aperçu » et « Enregistrer » restent sous ton pouce. « Enregistrer » s'allume dès que tu changes quelque chose.",
 "La phrase sous le bouton est partie : la fenêtre « Publier la composition ? » le dit déjà."]},{vue:'prepare',onze:ONZE,banc:BANC,fois:FOIS});
E('publiee',0,'La compo est publiée',{avant:'publiee',dit:[
 "Le dispositif est écrit en haut : on ne compte plus les joueurs pour le deviner.",
 "Le bouton de la vidéo monte au-dessus du terrain. Aujourd'hui, il est caché sous le menu.",
 "Le terrain prend toute la largeur, comme quand tu prépares ton équipe. Les remplaçants passent dessous, avec des prénoms bien plus grands."]},{vue:'publiee',onze:ONZE,banc:BANC,fois:FOIS});
E('verrou',0,'Un quart d’heure avant le match',Object.assign({avant:'verrou'},QUART,{dit:["Le message et le bouton de l'appli, là où se trouvait « Modifier la composition ». « Ouvrir le Live » t'emmène dans l'onglet Live."]}),
 {vue:'verrou',onze:ONZE,banc:BANC},{onglets:['info','effectif','compo','live']});

E('video',1,'La vidéo de la compo',{avant:'video',outils:[['tenue','Changer le maillot du match']],dit:[
 "À la première visite, la vidéo se lance toute seule, comme aujourd'hui. « Passer » l'arrête quand tu veux. Pour la revoir : « Aperçu de la vidéo ».",
 "Le grand stade reste, redessiné en direct. Tribunes, drapeaux, fumigènes et confettis prennent les couleurs du maillot de ce match. Le tifo porte l'écusson du club.",
 "Les photos des joueurs remplacent les têtes sans visage. Tous les prénoms ont la même taille, même les plus longs.",
 "La fenêtre des joueurs descend en bas : elle ne cache plus le terrain. À la fin, chacun se pose exactement à sa place sur la page.",
 "Plus rien à télécharger : la vidéo d'aujourd'hui pèse de 1,6 à 3,1 Mo selon le téléphone. Sur un téléphone lent, le stade s'allège tout seul."]},{vue:'joueur',onze:ONZE,banc:BANC,film:1},{resp:0,moi:'Nassim'});
E('joueur',1,'La compo est publiée',{avant:'joueur',dit:[
 "La même page que le coach, sans ses boutons.",
 "« Remplaçants » et « Banc » disaient deux fois la même chose : il ne reste que « Remplaçants ».",
 "Tous les prénoms ont la même taille. Aujourd'hui, « Pierre-Emmanuel » est écrit bien plus petit que les autres."]},{vue:'joueur',onze:ONZE,banc:BANC},{resp:0,moi:'Nassim'});
E('rien',1,'Pas encore publiée',{avant:'rien',dit:["Le message de l'appli, au milieu."]},{vue:'rien'},{resp:0,moi:'Nassim'});

/* --- le match entre nous --- */
const GR=[['Défenseurs','Thomas Ra.|Pierre-Emmanuel|Margaux|Samba'],['Milieux','Driss|Thomas Pe.|Baptiste|Aurélien|Tiago|Nassim'],['Attaquants','Gaël|Corentin|Rayan|Hugo'],['Autres','Yanis']];
const UN='Driss|Thomas Ra.|Thomas Pe.|Pierre-Emmanuel|Samba|Gaël|Yanis',DEUX='Margaux|Baptiste|Aurélien|Tiago|Corentin|Rayan|Nassim|Hugo';
const T1='GB:Yanis|DCG:Samba|DCD:Thomas Ra.|MCG:Driss|MC:Pierre-Emmanuel|MCD:Thomas Pe.|BU:Gaël',T2='GB:Hugo|DCG:Margaux|DC:Aurélien|DCD:Nassim|MCG:Tiago|MC:Baptiste|MCD:Rayan|BU:Corentin';
const PARTAGE=[...UN.split('|').map(n=>n+':0'),...DEUX.split('|').map(n=>n+':1')].join('|');
const N0={comp:'Match entre nous',eq:null,entre:1,txt:'20h00',ha:'Mercredi<br>6 janvier',o:{places:16,n:15,coach:1}},NF={quand:Q('Mercredi','6 janvier','2027','20h00'),rdv:'19h30',onglets:['info','effectif','compo'],ren:null,entre:1};
const NC={groupes:GR,fois:FOIS,partage:PARTAGE,placement:[T1,T2]};
const NE=(id,g,nom,o,c,f)=>E(id,g,nom,Object.assign({},N0,o),Object.assign({},NC,c),Object.assign({},NF,f));

NE('partager',2,'Partager les joueurs',{avant:'partager',outils:[['repartit','Répartir tout le monde']],dit:[
 "Touche un joueur : ses deux équipes possibles arrivent en bas, sous ton pouce. Aujourd'hui, il faut descendre les chercher.",
 "Les prénoms sont alignés sur deux colonnes : l'œil ne zigzague plus.",
 "Tant qu'un joueur n'a pas d'équipe, son maillot est gris."]},{vue:'nous',eq:[{kit:0},{kit:1}]});
NE('partages',2,'Tout le monde est réparti',{avant:'partages',dit:[
 "Le nom de l'équipe suit la couleur du maillot : « Les Rouges » sont en rouge. Tu peux toujours écrire le tien.",
 "Les joueurs portent sur leur photo le maillot de leur équipe.",
 "« Changer le maillot » est écrit en toutes lettres, et le nombre de joueurs ne recouvre plus le maillot.",
 "Le grand cadre vide devient une seule ligne, en haut : les équipes se voient tout de suite.",
 "« Sur papier » et « Sur terrain » sont deux boutons ronds : on ne les confond plus avec les onglets."]},{vue:'nous',eq:[{kit:0,L:UN},{kit:1,L:DEUX}]});
NE('terrain',2,'Les placer sur le terrain',{avant:'terrain',outils:[['place','Placer tout le monde']],dit:[
 "Deux maillots pour choisir l'équipe que tu regardes : impossible de se tromper de rangée. Le dispositif est écrit sous le nom.",
 "Les mêmes gestes que contre un adversaire : touche une place, puis un joueur.",
 "Le nom et le maillot se changent à un seul endroit : sur papier."]},{vue:'nous',mode:'terrain',eq:[{kit:0,L:UN},{kit:1,L:DEUX}]});
NE('nousj',2,'Vu par un joueur',{avant:'nousj',dit:["Chacun voit tout de suite quel maillot prendre au vestiaire."]},{vue:'nousj',eq:[{kit:0,L:UN,T:T1},{kit:1,L:DEUX,T:T2}]},{resp:0,moi:'Nassim'});
NE('nousrien',2,'Pas encore en ligne',{avant:'nousrien',dit:["Le message de l'appli."]},{vue:'nousrien',eq:[{kit:0,L:UN},{kit:1,L:DEUX}]},{resp:0,moi:'Nassim'});

E('longs',3,'Cinq au milieu, prénoms longs',{eq:['Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes','Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume'],dit:["Le cas le plus serré : cinq joueurs sur une ligne et des prénoms longs.","Rien ne rapetisse. Un prénom composé prend deux lignes."]},
 {vue:'prepare',sys:'4-5-1',joueurs:[['Maximilien','MA'],['Jean-Christophe','JE'],['Barthélemy','BA'],['Marie-Antoinette','MA'],['Alexandre','AL'],['Pierre-Emmanuel','PI'],['Abdoulaye','AB'],['Guillaume','GU'],['Christopher','CH'],['Anne-Charlotte','AN'],['Constantin','CO'],['Thomas Ra.','TR'],['Emmanuelle','EM'],['Jean-Baptiste','JE'],['Yanis','YA',1]],
 onze:'GB:Yanis|DG:Maximilien|DCG:Jean-Christophe|DCD:Pierre-Emmanuel|DD:Barthélemy|MG:Marie-Antoinette|MCG:Alexandre|MC:Christopher|MCD:Abdoulaye|MD:Guillaume|BU:Constantin',banc:'Anne-Charlotte|Thomas Ra.|Emmanuelle|Jean-Baptiste',fois:'Maximilien:12|Jean-Christophe:4!|Barthélemy:1|Marie-Antoinette:2|Alexandre:11!|Pierre-Emmanuel:3|Abdoulaye:2|Guillaume:5!|Christopher:1|Anne-Charlotte:6|Constantin:1|Emmanuelle:3!|Jean-Baptiste:10'});
NE('nouslong',3,'Entre nous, noms d’équipe longs',{dit:["Quarante lettres, le maximum de l'appli. Le nom prend plusieurs lignes, il ne rapetisse pas."]},{vue:'nous',eq:[{kit:0,L:UN,nom:'Les Anciens de Saint-Valbrume-en-Montco'},{kit:1,L:DEUX}]});
})();
