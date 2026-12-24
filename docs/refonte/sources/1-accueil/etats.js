/* Les situations de l'accueil. Rien n'est rechargé entre deux : le même terrain change d'état. */
(function(){
const B={titre:'Prochain match',comp:'Championnat · J12',eq:['ES Valbrume','AS Montcornu'],txt:'10h00',ha:'Dimanche<br>10 janvier',hb:'',adr:'Stade des Tilleuls, 4 rue du Lavoir',zone:'pa',
 der:{d:'Dimanche 3 janvier',comp:'Championnat · J11',a:'ES Valbrume',s:'3 – 1',b:'FC Pont-Merlan',r:'gagne',ad:'Stade des Tilleuls, 4 rue du Lavoir'}};
/* les maillots du club, tels que l'admin les règle dans l'appli : corps, manches et col, motif ; puis ceux du gardien.
   Le premier est celui par défaut. L'admin en choisit un pour chaque match */
const M=(nom,j,g)=>({nom,j:PF.tenue(...j),g:PF.tenue(...g,0,1)}),NOIR='#1d2622';
PF.maillots=()=>PF.kits||(PF.kits=[M('Domicile',['#e01b36','#ffffff'],['#ffc21f',NOIR]),M('Extérieur',['#ffffff','#e01b36'],['#7b4bd6','#ffffff']),
 M('Rayures',['#1a4ac0','#ffffff',1],['#ffc21f',NOIR]),M('Bandes',['#0b6b3a','#ffffff',2],['#ff8a1f',NOIR]),M('Diagonale',['#1b1f2a','#ffd23c',3],['#1fb6e8',NOIR])]);
const JOUR={titre:'En direct',info:'Aujourd’hui · 10h00',zone:'live',scene:'horloge'};
const RIEN={scene:'vide',titre:'',comp:'',eq:null,txt:'',ha:'',adr:'',der:null,balle:0,outils:[]};
const ROND={places:16,n:14,coach:1},ALLER=[['plus','Un joueur arrive'],['moins','Un joueur se désiste']],TOUT=[...ALLER,['coach','Le coach se désiste'],['maillot','Changer le maillot']];
PF.groupes=['Avant le match','Pendant le match','Après le match','Autres cas'];
const E=(id,g,nom,o)=>PF.reg(Object.assign({},B,o,{id,g,nom}));

E('attente',0,'Réponses pas encore ouvertes',{scene:'vide',o:{trace:.7},zone:'ouv',balle:0,outils:[['ouvrir','Ouvrir les réponses']],dit:[
 "Le cercle se trace jusqu'à l'ouverture des réponses. Seul Info est ouvert, comme aujourd'hui."]});
E('ouvert',0,'Réponses ouvertes',{scene:'cercle',o:ROND,outils:TOUT,dit:[
 "Quatre boutons ronds ouvrent Info, Effectif, Compo et Prono. Toucher ce bloc n'importe où ailleurs ouvre aussi le match. Ces écrans restent ceux d'aujourd'hui.",
 "Prono est rouge tant que ton pronostic n'est pas rempli : il remplace le bouton « Pronostiquer ».",
 "Chaque joueur est l'avatar de quelqu'un, choisi dans son Profil. Touche-le : son prénom s'affiche.",
 "Les joueurs portent le maillot que l'admin a choisi pour ce match. Sans choix : celui par défaut du club, sinon le rouge.",
 "Un cercle en pointillés est une place libre. Le nombre exact est dans Effectif.",
 "S'il s'est mis présent, le coach observe, un peu en retrait. Il ne prend la place de personne."]});
E('present',0,'Tu es présent',{scene:'cercle',o:ROND,moi:1,outils:TOUT,dit:[
 "Ton avatar est entré sur la pelouse, dans un cercle vert. Chacun ne voit que le sien. Si tu réponds Absent, c'est ton avatar qui s'en va.",
 "Touche un joueur : son prénom s'affiche au-dessus de lui. Toucher la pelouse ailleurs ouvre toujours le match.",
 "Chacun joue selon ses jours d'ouverture de l'appli : une touche au départ, puis deux dès 10 jours, trois dès 20, quatre dès 50, cinq dès 100, avec de nouveaux gestes."]});
E('veille',0,'La veille du match',{scene:'cercle',o:ROND,moi:1,ha:'Demain<br>10 janvier',outils:[],dit:[
 "« Demain » remplace « Dimanche », comme dans l'appli actuelle."]});
E('jour',0,'Le jour du match',{scene:'cercle',o:{places:16,n:14,coach:1},moi:1,ha:'Aujourd’hui<br>10 janvier',info:'Rendez-vous à 09h30',outils:[],dit:[
 "« Aujourd'hui » remplace « Dimanche », comme dans l'appli actuelle.",
 "L'heure de rendez-vous s'affiche sous l'adresse, ce jour-là seulement."]});
E('trop',0,'Trop de joueurs',{scene:'cercle',o:{places:16,n:16,att:3,coach:1},outils:ALLER,dit:[
 "Les seize convoqués jouent. Les autres attendent au bord, en chasuble. Si tu réponds Présent, ton avatar attend avec eux."]});
E('grand',0,'30 places',{scene:'cercle',o:{places:30,n:26,coach:1},outils:ALLER,dit:[
 "Un seul cercle, avec des joueurs plus petits."]});
E('seul',0,'Un seul joueur',{scene:'cercle',o:{places:16,n:1},outils:ALLER,dit:[
 "Il jongle selon son niveau : au départ le ballon tombe parfois, dès 10 jours il ne tombe plus. À deux, ils se font des passes."]});
E('indispo',0,'Tu es indisponible',{scene:'cercle',o:ROND,zone:'indispo',outils:[],dit:[
 "Les autres jouent sans toi. Le message de l'appli remplace les boutons."]});
E('dehors',0,'Match à l’extérieur',{maillot:1,scene:'cercle',o:ROND,dehors:1,eq:['US Carvannes','ES Valbrume'],comp:'Championnat · J13',txt:'15h00',ha:'Dimanche<br>17 janvier',adr:'Stade Émile-Roux, 12 route du Moulin',
 der:{d:'Dimanche 10 janvier',comp:'Championnat · J12',a:'ES Valbrume',s:'2 – 1',b:'AS Montcornu',r:'gagne',ad:'Stade des Tilleuls, 4 rue du Lavoir'},outils:[],dit:[
 "Le club qui reçoit est écrit en premier, comme aujourd'hui.",
 "Pour ce match, l'admin a choisi le maillot extérieur."]});

E('rang',1,'Un quart d’heure avant',Object.assign({},JOUR,{ha:'Pas commencé',chrono:0,o:{eau:1},outils:[['coup','Donner le coup d’envoi']],dit:[
 "Les joueurs sont au vestiaire et on arrose la pelouse. Live remplace Prono, comme dans l'appli."]}));
E('direct',1,'Match en direct',Object.assign({},JOUR,{live:1,court:1,txt:'score',ha:'1ʳᵉ mi-temps',hb:'chrono',mt:1,o:{},outils:[['pour','But pour nous'],['contre','But pour eux'],['siffler','Mi-temps']],dit:[
 "Le ballon fait un tour de cercle pendant le match, et le trait est plus blanc là où il est passé. Essaie un but."]}));
E('mitemps',1,'Mi-temps',Object.assign({},JOUR,{live:1,txt:'score',ha:'Mi-temps',mt:1,min:[1,0],chrono:2700,o:{eau:1},outils:[['reprendre','Lancer la 2ᵉ mi-temps']],dit:[
 "Le ballon est en bas du cercle : la moitié du match est passée."]}));
E('fin',1,'Coup de sifflet final',Object.assign({},JOUR,{live:1,txt:'score',ha:'Terminé',min:[2,1],mt:2,chrono:5400,o:{},outils:[],dit:[
 "Le score reste quelques secondes, puis il descend dans Dernier match."]}));

E('vote',2,'Vote ouvert',{scene:'vide',o:{trace:.18},comp:'Championnat · J13',eq:['US Carvannes','ES Valbrume'],dehors:1,txt:'15h00',ha:'Dimanche<br>17 janvier',adr:'Stade Émile-Roux, 12 route du Moulin',zone:'ouv',ouv:'Ouverture le 11 janvier à 12h00',balle:0,
 der:{d:'Aujourd’hui',comp:'Championnat · J12',a:'ES Valbrume',s:'2 – 1',b:'AS Montcornu',r:'gagne',vote:1,ad:'Stade des Tilleuls, 4 rue du Lavoir'},outils:[],dit:[
 "Touche « Voter pour l'HDM » : une fois le vote enregistré, le bouton disparaît.",
 "Au-dessus, le match suivant a pris la place."]});

E('aucun',2,'Aucun prochain match',Object.assign({},RIEN,{titre:'Prochain match',rien:1,zone:'',o:{tond:1},
 der:{d:'Samedi 31 juillet',comp:'Amical',a:'ES Valbrume',s:'4 – 2',b:'US Carvannes',r:'gagne',ad:'Stade des Tilleuls, 4 rue du Lavoir'},outils:[['vite','Accélérer la tonte']],dit:[
 "Dès qu'aucun match n'est programmé, en pleine saison comme à la fin, le jardinier tond le terrain.",
 "Un tour lui prend une heure : à chaque ouverture de l'appli, il a avancé. Le temps qu'il finisse, l'herbe a repoussé et il recommence.",
 "Le message est celui de l'appli. Le dernier match reste affiché."]}));

const ADRS=['Complexe sportif intercommunal de la Vallée-du-Lavoir, terrain synthétique numéro 2, 1250 avenue de la République, 99123 Saint-Valbrume-en-Montcornu',
 'Stade Georges-Montcornu, terrain d’honneur, 148 avenue du Vieux-Lavoir, 99123 Carvannes','Stade des Tilleuls, 4 rue du Lavoir'];
E('longs',3,'Noms et adresse très longs',{scene:'cercle',o:ROND,adr:ADRS[0],adrs:ADRS,noms:[
  ['Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes','Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume','Olympique Football Club de Carvannes-la-Forêt'],
  ['FC Saint-Valbrume-lès-Carvannes','AS Montcornu','Union Sportive Pont-Merlan'],
  ['Racing Club de Valbrume','Étoile de Montcornu','Avenir de Pont-Merlan']],
 eq:['Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes','Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume'],
 der:Object.assign({},B.der,{a:'Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes',b:'Olympique Football Club de Carvannes-la-Forêt',ad:ADRS[0]}),
 outils:[['longueur','Changer de longueur']],dit:[
 "Un nom long passe sur deux ou trois lignes, en plus petit. L'adresse prend toute la largeur, sur trois lignes au plus. Aucun mot n'est coupé.",
 "Si tout ne tient pas en hauteur, la page défile."]});
E('sept',3,'Date la plus longue',{scene:'cercle',o:ROND,ha:'Dimanche<br>30 septembre',der:Object.assign({},B.der,{d:'Dimanche 23 septembre'}),outils:[],dit:[
 "C'est elle qui fixe la taille du texte. Le jour, la date et l'heure gardent cette même taille toute l'année."]});
E('essai',3,'Message d’abonnement',{scene:'cercle',o:ROND,abo:1,outils:[],dit:[
 "Seul l'administrateur le voit. Même texte qu'aujourd'hui."]});
E('neuf',3,'Club tout neuf',Object.assign({},RIEN,{titre:'Aucun match pour le moment.',zone:'guide',pas:0,outils:[['etape','Étape suivante']],dit:[
 "Chaque étape faite trace une partie du terrain. Quand le premier match est ajouté, sa date s'écrit au milieu."]}));
/* la suite, qu'on atteint par « Étape suivante » : le premier match est ajouté, puis les joueurs sont invités */
const PREMIER={scene:'vide',o:{trace:.06},zone:'ouv',balle:0,der:null,mere:'neuf'};
E('neuf3',-1,'Club tout neuf',Object.assign({},PREMIER,{pas:3,guide:1,outils:[['etape','Étape suivante']],dit:[
 "Le premier match est ajouté. Il ne reste qu'une étape."]}));
E('neuf4',-1,'Club tout neuf',Object.assign({},PREMIER,{pas:4,outils:[['etape','Recommencer']],dit:[
 "Les quatre étapes sont faites : le guide disparaît."]}));
E('reseau',3,'Pas de réseau',Object.assign({},RIEN,{ha:'Impossible de<br>charger les matchs.',zone:'retry',dit:[
 "Le terrain est vide, avec le message de l'appli."]}));
E('charge',3,'Chargement',Object.assign({},RIEN,{zone:'',charge:1,dit:[
 "Les lignes se tracent pendant que les matchs arrivent. Ici ça recommence en boucle."]}));
})();
