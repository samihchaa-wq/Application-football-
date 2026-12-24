/* Les situations du Live. Chacune décrit l'accueil (dessous), la fiche (fi) et l'onglet Live (live). Les données sont celles des captures de l'appli actuelle. */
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
const FI={quand:Q('Dimanche','3 janvier','2027','10h00'),rdv:'09h15',maillot:0,onglets:['info','effectif','compo','live'],ouvre:'live',ren:REN,resp:1,moi:'Franck',limite:16,eff:{conv:CONV,att:[],abs:ABS,sans:SANS}};
const B={titre:'En direct',comp:'Championnat · J11',eq:[NOUS,EUX],adr:ADR,zone:'live',rep:null,scene:'horloge',outils:[],
 der:{d:'Dimanche 20 décembre',comp:'Championnat · J10',a:'US Carvannes',s:'2 – 2',b:NOUS,r:'nul',ad:'Stade Émile-Roux, 12 route du Moulin'},
 plus:{compo:'L’écran Compo arrive au numéro 5 de ta liste.'}};
/* --- l'accueil dessous : avant le coup d'envoi, puis pendant le match --- */
const AVANT={txt:'10h00',ha:'Pas commencé',hb:'',chrono:0,o:{eau:1}};
const JOUE={txt:'score',ha:'1ʳᵉ mi-temps',hb:'chrono',live:1,court:1,mt:1,min:[2,1],chrono:33*60+12,o:{}};
PF.groupes=['Avant le match','Pendant le match','Autres cas'];
const E=(id,g,nom,o,live,fi)=>PF.reg(Object.assign({},B,o,{id,g,nom,live:Object.assign({joueurs:JOUEURS},live),fi:Object.assign({},FI,fi)}));

/* --- le match des captures --- */
const ONZE='GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|DD:Thomas Ra.|MDG:Aurélien|MDD:Nassim|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Hugo';
const MODELE=Object.fromEntries(ONZE.split('|').map(x=>x.split(':')));
const TERRAIN=ONZE.replace('Nassim','Baptiste').replace('Hugo','Rayan'),BANC=['Driss','Thomas Pe.','Nassim','Hugo'],DEPART=['Driss','Thomas Pe.','Baptiste','Rayan'];
const EV=(de,passe)=>[{k:'but',min:8,mi:1,de:'Corentin',passe:'Tiago'},{k:'contre',min:19,mi:1},{k:'change',min:24,mi:1,e:'Rayan',s:'Hugo',v:1},{k:'change',min:24,mi:1,e:'Baptiste',s:'Nassim',v:1},{k:'but',min:31,mi:1,de,passe}];
const COURS={etat:'joue',t:33*60+12,onze:TERRAIN,banc:BANC,dep:DEPART};
const REGARDE=[['but','But'],['contre','But adverse'],['change','Changement']];

E('placer',0,'Le coach place ses joueurs',Object.assign({avant:'placer',outils:[['onze','Placer les onze']]},AVANT,{dit:[
 "Mêmes blocs qu'aujourd'hui, au même endroit : durée, système, banc, terrain.",
 "Sur le banc, tous les prénoms ont la même taille, 18, même « Pierre-Emmanuel ». Aujourd'hui, ils descendent jusqu'à 6.",
 "Le terrain reste à l'écran quand tu fais défiler le banc.",
 "Les places libres sont les ronds en pointillés de l'accueil. Les lignes passent dessous, plus dessus.",
 "« Ajouter » et « Retirer » sont écrits sous les deux petits bonshommes.",
 "Le nombre de titulaires et « Démarrer le match » restent en bas de l'écran.",
 "Touche un joueur : la page glisse pour montrer tout le terrain. Puis touche sa place, ou glisse-le du doigt, comme aujourd'hui."]}),{vue:'placer',modele:MODELE});
E('personne',0,'Personne ne pilote',Object.assign({},AVANT,{dit:["Le même message et le même bouton."]}),{vue:'personne'});
E('sanscoach',0,'Aucun coach désigné',Object.assign({},AVANT,{dit:["Le message de l'appli, vu par un admin. Les prénoms du banc ont la même taille que chez le coach."]}),{vue:'sanscoach'},{moi:'Nassim'});
E('avantj',0,'Vu par un joueur',Object.assign({},AVANT,{dit:["La compo publiée par le coach. Chaque rond a la couleur du maillot du match, au lieu de couleurs au hasard.","Avec une photo, elle prend la place des initiales, comme aujourd'hui."]}),{vue:'avantj',onze:ONZE,banc:DEPART},{resp:0,moi:'Nassim'});

E('encours',1,'Le coach pilote',Object.assign({avant:'encours'},JOUE,{dit:[
 "Le chrono passe dans le bandeau, rouge tant que ça joue. Les noms d'équipe ont toute la largeur.",
 "Un petit ballon avance sur la ligne pendant le match, comme sur le cercle de l'accueil. C'est le seul ajout.",
 "Plus, moins et les six boutons sont assez grands pour le doigt : 44, comme sur l'accueil.",
 "Touche un remplaçant : tout le terrain vient à l'écran. Puis touche un titulaire : le changement s'affiche en bas, avec « Valider ».",
 "Les repères 1.0 et 1.1 gardent leurs chiffres et leurs couleurs."]}),Object.assign({vue:'pilote',ev:EV('','')},COURS),{verrou:1});
E('change',1,'Un changement à valider',Object.assign({avant:'change',enbas:1},JOUE,{dit:[
 "« Valider » reste en bas de l'écran. Aujourd'hui, il est tout en bas de la page.",
 "Les deux joueurs sont entourés de pointillés tant que rien n'est validé.",
 "Tu peux en préparer plusieurs, puis tout valider d'un coup, comme aujourd'hui."]}),Object.assign({vue:'pilote',ev:EV('Gaël',''),att:[['Driss','Gaël']]},COURS),{verrou:1});
E('mitemps',1,'Mi-temps',Object.assign({},JOUE,{court:0,ha:'Mi-temps',chrono:2700,dit:["Le rouge s'éteint, le ballon attend au milieu de la ligne. « Reprise » relance le match."]}),Object.assign({},COURS,{vue:'pilote',ev:EV('Gaël',''),etat:'mitemps',t:2700}),{verrou:1});
E('joueur',1,'Vu par un joueur',Object.assign({avant:'joueur',outils:REGARDE},JOUE,{dit:[
 "La même chose, sans les boutons ni les repères du coach.",
 "Le ballon marque les buteurs, la chaussure les passeurs, comme aujourd'hui. La chaussure est redessinée, et une ligne sous le terrain dit ce qu'ils veulent dire, comme dans le compte rendu.",
 "Essaie les trois boutons : c'est ce qu'un joueur voit quand le coach touche son écran."]}),Object.assign({vue:'joueur',ev:EV('Gaël','')},COURS),{resp:0,moi:'Nassim',verrou:1});
E('autre',1,'Quelqu’un d’autre pilote',Object.assign({outils:REGARDE},JOUE,{dit:["Le message et le bouton de l'appli, puis le match en lecture seule."]}),Object.assign({vue:'autre',ev:EV('Gaël','')},COURS),{verrou:1});

E('noms',2,'Prénoms sans portraits',Object.assign({},JOUE,{dit:["Un réglage de ton club. Les minutes jouées restent à côté du prénom, et le repère dessous."]}),Object.assign({vue:'pilote',ev:EV('Gaël',''),noms:1},COURS),{verrou:1});
E('longs',2,'Cinq au milieu, prénoms longs',Object.assign({},JOUE,{eq:['Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes','Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume'],dit:["Le cas le plus serré : cinq joueurs sur une ligne, prénoms longs, noms d'équipe très longs.","Rien ne rapetisse. Un prénom composé prend deux lignes."]}),
 {vue:'pilote',etat:'joue',t:33*60+12,sys:'4-5-1',joueurs:[['Maximilien','MA'],['Jean-Christophe','JE'],['Barthélemy','BA'],['Marie-Antoinette','MA'],['Alexandre','AL'],['Pierre-Emmanuel','PI'],['Abdoulaye','AB'],['Guillaume','GU'],['Christopher','CH'],['Anne-Charlotte','AN'],['Constantin','CO'],['Thomas Ra.','TR'],['Emmanuelle','EM'],['Jean-Baptiste','JE'],['Yanis','YA',1]],
 onze:'GB:Yanis|DG:Maximilien|DCG:Jean-Christophe|DCD:Pierre-Emmanuel|DD:Barthélemy|MG:Marie-Antoinette|MCG:Alexandre|MC:Christopher|MCD:Abdoulaye|MD:Guillaume|BU:Constantin',banc:['Anne-Charlotte','Thomas Ra.','Emmanuelle','Jean-Baptiste'],dep:['Anne-Charlotte','Thomas Ra.','Alexandre','Abdoulaye'],
 ev:[{k:'but',min:8,mi:1,de:'Constantin',passe:'Marie-Antoinette'},{k:'contre',min:19,mi:1},{k:'change',min:24,mi:1,e:'Alexandre',s:'Emmanuelle',v:1},{k:'change',min:24,mi:1,e:'Abdoulaye',s:'Jean-Baptiste',v:1},{k:'but',min:31,mi:1,de:'Pierre-Emmanuel'}]},{verrou:1});
E('reseau',2,'Pas de réseau',Object.assign({outils:[['revient','Le réseau revient']]},JOUE,{dit:["Le message de l'appli, au-dessus du score."]}),Object.assign({vue:'pilote',ev:EV('Gaël',''),coupe:2},COURS),{verrou:1});
E('fini',2,'Match terminé',Object.assign({},JOUE,{court:0,ha:'Terminé',chrono:5400,mt:2,dit:["Le message de l'appli, en attendant le compte rendu."]}),{vue:'fini',etat:'fini',t:5400,mi:2},{resp:0,moi:'Nassim',verrou:1});
})();
