/* Les situations de la fiche. Chacune décrit l'accueil (dessous) et la fiche (fi). Les données sont celles des captures de l'appli actuelle. */
(function(){
const NOUS='Étoile Sportive de Valbrume-Tilleuls',EUX='AS Montcornu',ADR='Stade des Tilleuls, 4 rue du Lavoir';
/* les maillots du club, tels que l'admin les règle dans l'appli : corps, manches et col, motif ; puis ceux du gardien */
const M=(nom,j,g)=>({nom,j:PF.tenue(...j),g:PF.tenue(...g,0,1)}),NOIR='#1d2622';
PF.maillots=()=>PF.kits||(PF.kits=[M('Domicile',['#e01b36','#ffffff'],['#ffc21f',NOIR]),M('Extérieur',['#ffffff','#e01b36'],['#7b4bd6','#ffffff']),
 M('Rayures',['#1a4ac0','#ffffff',1],['#ffc21f',NOIR])]);

/* prénom, initiales, puis ce qu'il y a de particulier : coach, nombre de relances déjà reçues */
const CONV=[['Franck','FD',{coach:1}],['Samba','SA'],['Thomas Ra.','TR'],['Margaux','MA'],['Thomas Pe.','TP'],['Aurélien','AU'],['Tiago','TI'],['Gaël','GA'],['Corentin','CO'],['Baptiste','BA'],['Rayan','RA'],['Driss','DR'],['Pierre-Emmanuel','PE'],['Nassim','NA']],
 ABS=[['Hugo','HU'],['Moussa','MO'],['Élodie','EL']],SANS=[['Yanis','YA',{fois:1}],['Quentin','QU'],['Abdoulaye','AB'],['Sofiane','SO',{fois:2}]];
const L=(d,s,r)=>({d,s,r}),REN=[L('20 septembre 2026','3 – 1','gagne'),L('22 mars 2026','4 – 1','gagne'),L('5 octobre 2025','0 – 0','nul')];
const Q=(j,d,a,h)=>({j,d,a,h}),DIM=Q('Dimanche','10 janvier','2027','10h00'),TOUS=['info','effectif','compo','prono'];
const FI={quand:DIM,rdv:'09h15',maillot:0,onglets:TOUS,ouvre:'info',ren:REN,resp:1,moi:'Nassim',limite:14,eff:{conv:CONV,att:[],abs:ABS,sans:SANS}};
const B={titre:'Prochain match',comp:'Championnat · J12',eq:[NOUS,EUX],txt:'10h00',ha:'Dimanche<br>10 janvier',hb:'',adr:ADR,zone:'pa',rep:'present',scene:'cercle',o:{places:14,n:12,coach:1},outils:[],
 der:{d:'Dimanche 3 janvier',comp:'Championnat · J11',a:NOUS,s:'3 – 1',b:'FC Pont-Merlan',r:'gagne',ad:ADR},
 plus:{compo:'L’écran Compo arrive au numéro 5 de ta liste.',prono:'L’écran Prono arrive au numéro 11 de ta liste.',live:'L’écran Live arrive au numéro 3 de ta liste.'}};
PF.groupes=['Info','Effectif','Autres cas'];
const E=(id,g,nom,o,fi)=>PF.reg(Object.assign({},B,o,{id,g,nom,fi:Object.assign({},FI,fi)}));
const REPOND=[['repond','Un joueur répond'],['desiste','Un joueur se désiste']];

E('info',0,'Tu as répondu',{avant:'info',dit:[
 "Ta fenêtre reste en haut : quand, qui, où. La date et l'heure passent en grand, sur leur propre ligne.",
 "L'adresse a une épingle et une flèche : on voit qu'on peut la toucher.",
 "Les dernières rencontres disent Victoire, Nul ou Défaite, plus seulement en couleur.",
 "Ta réponse est en bas de l'écran, dans la place qui était vide."]});
E('meteo',0,'Avec la météo',{dit:["Les mêmes chiffres qu'aujourd'hui, à la même place. La page défile, ta réponse reste en bas."]},
 {meteo:{ico:'ciel_eclaircie',t:8,dit:'Partiellement nuageux',res:6,pluie:20,vent:14,hum:71,raf:31}});
E('pas',0,'Tu n’as pas encore répondu',{rep:null,o:{places:14,n:12,coach:1},dit:["Réponds, puis va dans Effectif : ton nom a changé de groupe."]},
 {eff:{conv:CONV.slice(0,-1),att:[],abs:ABS,sans:[...SANS,['Nassim','NA']]}});
E('loin',0,'Match amical, encore loin',{comp:'Amical',eq:['US Carvannes',NOUS],dehors:1,txt:'15h00',ha:'Dimanche<br>7 février',adr:'Stade Émile-Roux, 12 route du Moulin',zone:'ouv',ouv:'Ouverture le 1er février à 12h00',rep:null,scene:'vide',o:{trace:.35},balle:0,
 dit:["La fenêtre change de couleur avec le type de match, comme aujourd'hui.","À l'extérieur, ton club est à droite.","Les réponses ne sont pas ouvertes : il n'y a qu'Info, donc aucun onglet, comme aujourd'hui."]},
 {quand:Q('Dimanche','7 février','2027','15h00'),rdv:'',maillot:undefined,onglets:['info'],ren:[]});
E('indispo',0,'Tu es indisponible',{zone:'indispo',rep:null,o:{places:14,n:13,coach:1},dit:["Le message de l'appli remplace les deux boutons, comme sur l'accueil."]});
E('longs',0,'Noms et adresse très longs',{comp:'Championnat · J22',eq:['Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes','Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume'],
 adr:'Complexe sportif intercommunal de la Vallée-du-Lavoir, terrain synthétique numéro 2, 1250 avenue de la République, 99123 Saint-Valbrume-en-Montcornu',txt:'10h00',ha:'Dimanche<br>30 septembre',dit:["Aucun mot n'est coupé et rien ne rapetisse : la fenêtre grandit.","Cinq rencontres, le maximum de l'appli : la page défile."]},
 {quand:Q('Dimanche','30 septembre','2029','10h00'),ren:[L('30 septembre 2028','3 – 1','gagne'),L('22 mars 2028','1 – 3','perdu'),L('30 novembre 2027','0 – 0','nul'),L('16 février 2027','5 – 2','gagne'),L('15 septembre 2026','10 – 2','gagne')]});

E('resp',1,'Vu par un responsable',{avant:'effectif',outils:REPOND,dit:[
 "Ton panneau du haut, puis tes groupes dans le même ordre, sur trois colonnes.",
 "« Relancer tous » était caché tout en bas : il monte dans le panneau, avec le nombre de joueurs concernés.",
 "« Convoqués 14 » s'appelle Limite : on ne la confond plus avec les 13 convoqués. Le mot « Coach » remplace le petit sifflet.",
 "Les prénoms sont entiers et blancs. Sans photo, le rond est toujours de la même couleur.",
 "Touche un joueur, puis le groupe où il va, comme aujourd'hui."]},{ouvre:'effectif'});
E('joueur',1,'Vu par un joueur',{outils:REPOND,dit:["La même liste, sans les boutons. Les groupes vides ne s'affichent pas, comme aujourd'hui."]},{ouvre:'effectif',resp:0});
E('trop',1,'Trop de joueurs',{o:{places:14,n:13,att:2,coach:1},outils:REPOND,dit:["Le message d'aujourd'hui s'affiche dans le panneau.","Si quelqu'un se désiste, le premier de la liste d'attente prend sa place dès qu'il y en a une."]},
 {ouvre:'effectif',eff:{conv:[...CONV,['Hugo','HU'],['Moussa','MO']],att:[['Élodie','EL'],['Yanis','YA']],abs:[['Quentin','QU']],sans:[['Sofiane','SO',{fois:2}]]}});
E('vide',1,'Personne n’a répondu',{rep:null,o:{places:14,n:0,coach:0},outils:REPOND,dit:["« Relancer tous » se voit dès l'ouverture, même quand la liste est longue."]},
 {ouvre:'effectif',eff:{conv:[],att:[],abs:[],sans:[...CONV,...ABS,...SANS].map(([n,i,o])=>[n,i,o&&o.coach?{coach:1}:{}])}});
E('verrou',1,'Après le coup d’envoi',{scene:'horloge',titre:'En direct',zone:'live',live:1,court:1,txt:'score',ha:'1ʳᵉ mi-temps',hb:'chrono',mt:1,o:{},rep:null,dit:["Plus rien ne se modifie, avec le message de l'appli."]},{ouvre:'effectif',verrou:1,onglets:['info','effectif','compo','live']});

E('quart',2,'Un quart d’heure avant',{scene:'horloge',titre:'En direct',zone:'live',ha:'Pas commencé',chrono:0,o:{eau:1},rep:null,dit:["Live remplace Prono, comme aujourd'hui."]},{onglets:['info','effectif','compo','live']});
E('entre',2,'Match entre nous',{comp:'Match entre nous',eq:null,entre:1,der:B.der,dit:["Pas d'adversaire : ni Prono, ni dernières rencontres, ni liste d'attente, comme aujourd'hui."]},{onglets:['info','effectif','compo'],ren:null,entre:1});
E('reseau',2,'Pas de réseau',{dit:["Le message et le bouton de l'appli."]},{panne:1});
})();
