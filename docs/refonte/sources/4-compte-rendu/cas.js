/* Les situations du compte rendu. Chacune décrit l'accueil (dessous), la fiche (fi) et ce qu'il y a dans le compte rendu (live).
   Les données sont celles des captures de l'appli actuelle. */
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
const Q=(j,d,a,h)=>({j,d,a,h}),MATCH={comp:'Championnat · J11',eq:[NOUS,EUX],adr:ADR};
const FI={quand:Q('Dimanche','3 janvier','2027','10h00'),rdv:'09h15',maillot:0,onglets:['info','effectif','compo','live'],ouvre:'live',ren:REN,resp:1,moi:'Franck',limite:16,verrou:1,m:null,neuf:0,eff:{conv:CONV,att:[],abs:ABS,sans:SANS}};
/* --- l'accueil dessous : le match vient de finir, puis le match suivant, une fois le compte rendu validé --- */
const FIN={titre:'En direct',comp:MATCH.comp,eq:MATCH.eq,adr:ADR,zone:'live',rep:null,scene:'horloge',txt:'score',ha:'Terminé',hb:'chrono',live:1,court:0,mt:2,min:[3,1],chrono:5400,o:{},outils:[],
 der:{d:'Dimanche 20 décembre',comp:'Championnat · J10',a:'US Carvannes',s:'2 – 2',b:NOUS,r:'nul',ad:'Stade Émile-Roux, 12 route du Moulin'},plus:{compo:'L’écran Compo arrive au numéro 5 de ta liste.'}};
const SUIVANT={titre:'Prochain match',comp:'Championnat · J12',eq:[NOUS,'AS Montcornu'],adr:ADR,zone:'pa',rep:'present',scene:'cercle',txt:'10h00',ha:'Dimanche<br>10 janvier',hb:'',live:0,court:0,mt:0,min:[0,0],chrono:0,o:{places:14,n:12,coach:1},
 der:{d:'Dimanche 3 janvier',comp:MATCH.comp,a:NOUS,s:'3 – 1',b:EUX,r:'gagne',ad:ADR}};
PF.groupes=['La saisie, par le coach','Le match terminé, vu par tous','Autres cas'];
/* le match des captures */
const ONZE='GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|DD:Thomas Ra.|MDG:Aurélien|MDD:Nassim|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Hugo',BANC=['Driss','Thomas Pe.','Baptiste','Rayan'];
const but=(min,de,passe,csc)=>({k:'but',min,mi:min>45?2:1,de,passe,csc}),contre=(min,csc)=>({k:'contre',min,mi:min>45?2:1,csc});
const B8=but(8,'Corentin','Tiago'),C19=contre(19),B31=but(31,'Gaël',''),B74=but(74,'Rayan','Corentin'),FLOU=but(74,'',null);
const JEU={etat:'fini',t:5400,mi:2,joueurs:JOUEURS,onze:ONZE,banc:BANC};
/* la saisie : dans l'onglet Live, juste après le match ; ou seule, quand on vient du calendrier pour la corriger */
const SAISIE=(id,g,nom,o,live,fi)=>PF.reg(Object.assign({},live&&live.corr?Object.assign({},SUIVANT,{outils:[],plus:FIN.plus,joue:MATCH}):FIN,{id,g,nom,apres:SUIVANT},o,{live:Object.assign({vue:'saisie',ev:[B8,C19,B31,FLOU]},JEU,live),fi:Object.assign({},FI,fi)}));
/* la page du match terminé, ouverte en touchant « Dernier match » sur l'accueil */
const FINI=(id,g,nom,o,live,fi)=>{const m=Object.assign({},MATCH,fi&&fi.m),R=live&&live.res||['3 – 1','gagne'];return PF.reg(Object.assign({},SUIVANT,{id,g,nom,outils:[],plus:FIN.plus},{der:Object.assign({},SUIVANT.der,{comp:m.comp,a:m.eq[0],b:m.eq[1],ad:m.adr,s:R[0],r:R[1]},live&&live.vote==='ouvert'&&{vote:1})},o,
 {live:Object.assign({vue:'finie',ev:[B8,C19,B31,B74],pronos:PRONOS,moi:'Nassim'},JEU,live),fi:Object.assign({},FI,{resp:0,moi:'Nassim',onglets:['live']},fi,{m})}))};
/* les votes et les pronostics des captures : prénom, nos buts, leurs buts, points */
const VOIX=[['Corentin',6],['Gaël',4],['Tiago',2],['Yanis',2],['Rayan',1]],PRONOS=[['Nassim',3,1,180],['Tiago',3,1,180],['Corentin',2,1,135],['Hugo',4,2,135],['Margaux',2,0,135],['Franck',1,0,90],['Samba',4,0,90],['Baptiste',2,2,0],['Driss',1,2,0],['Yanis',1,1,0]];
const CLOS={vote:'clos',hdm:'Corentin',voix:VOIX};

SAISIE('valider',0,'Juste après le match',{avant:'valider',dit:[
 "Mêmes blocs qu'aujourd'hui, dans le même ordre : la fenêtre, les onglets, le score, « Effectif » ou « Faits du match », le banc, le terrain.",
 "Les noms d'équipe sont entiers. Aujourd'hui, le tien est coupé avec « … ».",
 "Plus et moins sont un peu plus gros, comme dans le Live.",
 "« Valider le compte rendu » reste en bas de l'écran. Aujourd'hui, il est tout en bas de la page.",
 "« Retirer » est écrit à côté de « Ajouter », comme dans le Live.",
 "Le rond doré sur « Faits du match » : un but attend son buteur. Touche « Valider », puis « Compléter » : la page y va toute seule. C'est nouveau.",
 "Touche « Valider » : sur la même page, la saisie devient la page du match que tout le monde lit."]});
SAISIE('faits',0,'Les faits du match',{avant:'faits',dit:[
 "Une bulle par but, une ligne par bulle : minute, buteur, passe décisive. On voit deux buts là où on en voyait un.",
 "L'équipe est dans le bandeau, en entier : bleu pour toi, gris pour l'adversaire. Aujourd'hui, elle est en rouge, comme une erreur.",
 "S'il manque le buteur, la bulle passe à l'or.",
 "Pour changer l'ordre : la poignée à droite, ou un appui long, comme aujourd'hui. Les autres buts s'écartent.",
 "Moins un but : l'appli demande lequel, puis « Annuler » le remet, comme aujourd'hui."]},{volet:'faits'});
SAISIE('corriger',0,'Corriger plus tard',{avant:'corriger',dit:[
 "La page seule, sans la fenêtre ni les onglets, comme aujourd'hui.",
 "Tout défile ensemble : le terrain entier tient à l'écran. Aujourd'hui, le score reste fixé en haut et prend la place."]},{page:1,corr:1,ev:[B8,C19,B31,B74]});

FINI('fini',1,'Le vote est ouvert',{avant:'fini',dit:[
 "Le score est à la place de « VS », vert, orange ou rouge selon le résultat, comme aujourd'hui.",
 "« Voter pour l'Homme du match » est un vrai bouton rouge. Aujourd'hui, c'est une ligne orange.",
 "La ligne sous le terrain dit ce que veulent dire le ballon et la chaussure. C'est nouveau.",
 "Dans « Faits du match », la même chaussure est devant le passeur. Aujourd'hui, son prénom est entre parenthèses.",
 "Les blocs du bas s'ouvrent quand tu les touches, comme aujourd'hui.",
 "L'ouverture : la bulle « Dernier match » de l'accueil monte et devient la fenêtre."]},{vote:'ouvert'});
FINI('vote',1,'Tu as voté',{dit:["Le bouton laisse la place à « Vote enregistré ». Le toucher rouvre le vote, comme aujourd'hui."]},{vote:'fait'});
FINI('clos',1,'Le vote est fermé',{avant:'clos',dit:[
 "La couronne se pose sur l'Homme du match, une seule fois, à l'ouverture.",
 "Son bloc est en or. À égalité de voix, deux joueurs ont le même rang, comme aujourd'hui.",
 "Pronos : mêmes couleurs qu'aujourd'hui, mais ce qu'elles veulent dire est écrit, et les points s'appellent « points ».",
 "Le score s'écrit partout de la même façon : 3 – 1. Aujourd'hui, il y en a trois."]},CLOS);
FINI('admin',1,'Vu par un admin',{dit:["« Modifier les statistiques » est à la fin de la page, comme aujourd'hui, tant que la correction est possible.","Il ouvre la saisie. La flèche ramène à la page du match."]},{vote:'ouvert',admin:1,moi:'Franck'},{resp:1,moi:'Franck'});

SAISIE('ferme',2,'Trop tard pour corriger',{avant:'ferme',dit:["Le message de l'appli, en haut, en plus simple. Plus rien ne se modifie, tout reste lisible."]},{page:1,corr:1,ferme:1,ev:[B8,C19,B31,B74]});
SAISIE('sansbut',2,'Aucun but',{min:[0,0],dit:["Le message de l'appli, en plus simple. Touche un plus : le but à compléter arrive."]},{volet:'faits',ev:[]});
SAISIE('pasjoue',2,'Match pas encore joué',{ha:'Pas commencé',mt:0,min:[0,0],chrono:0,dit:["Le message de l'appli, au-dessus du bouton éteint."]},{page:1,pasjoue:1,ev:[]});
FINI('perdu',2,'Défaite à l’extérieur',{dit:["Le score suit l'ordre des équipes : l'adversaire reçoit, il est à gauche.","Dans les faits du match, tes buts passent donc à droite, comme aujourd'hui."]},
 {res:['2 – 1','perdu'],ev:[contre(12),but(38,'','',1),contre(66,1)],vote:'fait',pronos:PRONOS.slice(7).map(([n,a,b])=>[n,a,b,n==='Driss'?180:0]).sort((a,b)=>b[3]-a[3])},{m:{eq:[EUX,NOUS],dehors:1,adr:'Stade du Pont, 2 quai des Tanneurs'}});
FINI('inconnu',2,'Un joueur sans nom',{dit:["Un poste dont la feuille de match n'a pas gardé le nom : le rond gris et le message de l'appli."]},{onze:ONZE.replace('|DD:Thomas Ra.','').replace('|AD:Hugo',''),inconnus:['DD','AD'],banc:['Driss','Thomas Pe.','Baptiste','Rayan'],vote:'clos',hdm:'Rayan',voix:[['Rayan',5],['Corentin',3]]});
const EQ=['Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes','Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume'];
const LONGS={joueurs:[['Maximilien','MA'],['Jean-Christophe','JE'],['Barthélemy','BA'],['Marie-Antoinette','MA'],['Alexandre','AL'],['Pierre-Emmanuel','PI'],['Abdoulaye','AB'],['Guillaume','GU'],['Christopher','CH'],['Anne-Charlotte','AN'],['Constantin','CO'],['Thomas Ra.','TR'],['Emmanuelle','EM'],['Jean-Baptiste','JE'],['Yanis','YA',1]],sys:'4-5-1',
 onze:'GB:Yanis|DG:Maximilien|DCG:Jean-Christophe|DCD:Pierre-Emmanuel|DD:Barthélemy|MG:Marie-Antoinette|MCG:Alexandre|MC:Christopher|MCD:Abdoulaye|MD:Guillaume|BU:Constantin',banc:['Anne-Charlotte','Thomas Ra.','Emmanuelle','Jean-Baptiste']};
SAISIE('longs',2,'Noms très longs, la saisie',{eq:EQ,dit:["Le cas le plus serré. Rien ne rapetisse, rien n'est coupé : un nom long prend deux lignes, parfois trois."]},Object.assign({volet:'faits',ev:[but(8,'Jean-Christophe','Marie-Antoinette'),contre(19,1),but(31,'Pierre-Emmanuel',''),but(74,'',null)]},LONGS));
FINI('longsf',2,'Noms très longs, terminé',{dit:["La même chose, sur la page du match terminé."]},Object.assign({ev:[but(8,'Jean-Christophe','Marie-Antoinette'),contre(19,1),but(31,'Pierre-Emmanuel',''),but(74,'Constantin','Jean-Baptiste')],vote:'clos',hdm:'Pierre-Emmanuel',voix:[['Pierre-Emmanuel',6],['Jean-Baptiste',4]],pronos:[['Marie-Antoinette',3,1,180],['Jean-Christophe',10,2,90]]},LONGS),{m:{eq:EQ}});
})();
