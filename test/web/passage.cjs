// Vers la fiche du match, la date peinte dans l'herbe s'envole vers le haut.
// L'appli demande donc à la pelouse où est chaque mot, puis la fige sur une
// seule image, sans cette date. On joue les vrais scripts, sur un canevas qui
// note ce qui est écrit.
const assert=require('node:assert/strict');
const {appareil,cercle:etat,joueurs,CAPITALE}=require('./pelouse_outils.cjs');
const {pont,hote,toiles,image,ouvre}=appareil();

(async()=>{
 await ouvre(etat);
 for(let i=0;i<240;i++)image();
 // Où la date est vraiment peinte : le texte est écrit sur une toile, collée
 // ensuite sur l'herbe.
 const ecran=toiles.find(t=>t.colle.length),texte=toiles.find(t=>t.ecrit.length);
 const colle=ecran.colle.at(-1),[a,,,d,ex,ey]=colle.t;
 assert.equal(colle.a,1,'la date est peinte');
 const vrai=texte.ecrit.slice(-3).map(({t,X,Y,h})=>({mot:t,x:ex+a*(colle.X+X/1024*colle.W),y:ey+d*(colle.Y+(Y-h/2)/1024*colle.H)}));
 const dite=JSON.parse(pont.date(hote));
 assert.deepEqual(dite.map(l=>l.mot),['Dimanche','14 juin','20h30']);
 dite.forEach((l,i)=>{
  assert(Math.abs(l.x-vrai[i].x)<.5&&Math.abs(l.y-vrai[i].y)<.5,`${l.mot} : dit en ${l.x},${l.y}, peint en ${vrai[i].x},${vrai[i].y}`);
  const h=texte.ecrit.at(-3+i).h/1024*colle.H*d;
  assert(Math.abs(l.t*CAPITALE-h)<.5,'la taille des lettres');
 });
 // Deux touchers sur un joueur ouvrent sa fiche : la pelouse dit qui est là,
 // sans afficher son prénom. Ni l'herbe ni le coach n'ont de fiche.
 {const b=appareil(),tous=joueurs(6);
  await b.ouvre({...etat,coach:'Sam',joueurs:tous});await b.prets();b.joue(8);
  const c=b.c,ou=j=>c.S(j.x,j.y,.75*c.Tj*(j.gr||1)),vus=c.nous().filter(j=>j.pid);
  assert.equal(vus.length,6,'tous les joueurs sont là');
  for(const j of vus)assert.equal(b.pont.joueur(b.hote,...ou(j)),j.pid,j.nom);
  assert.equal(b.pont.joueur(b.hote,...ou(c.co)),null,'le coach');
  assert.equal(b.pont.joueur(b.hote,-500,-500),null,'personne');
  assert.equal(b.pont.joueur({},...ou(vus[0])),null,'un autre écran')}
 // Figée sans la date : une image, l'herbe nue au milieu, et plus rien ne tourne.
 const avant=ecran.colle.length;
 pont.fige(hote,true,true);
 assert.equal(ecran.colle.length,avant+1,'une seule image');
 assert.equal(ecran.colle.at(-1).a,0,'sans la date');
 assert.equal(image(),0,'plus aucun calcul');
 pont.etat(hote,JSON.stringify({...etat,txt:'21h00'}));
 assert.equal(image(),0,'une nouvelle donnée ne relance pas le mouvement');
 // Au retour : les joueurs repartent, et l'heure changée entre-temps est peinte.
 const libre=ecran.colle.length;
 pont.fige(hote,false,false);
 assert.equal(ecran.colle.length,libre+1,'une image tout de suite');
 assert.equal(ecran.colle.at(-1).a,1,'avec la date : elle ne clignote pas');
 assert(image()>0,'les joueurs jouent');
 for(let i=0;i<120;i++)image();
 assert.equal(ecran.colle.at(-1).a,1,'la date est revenue');
 assert.equal(JSON.parse(pont.date(hote))[2].mot,'21h00');
 // Pas de date peinte (un direct, un message) : rien à faire voyager.
 pont.etat(hote,JSON.stringify({...etat,scene:'vide',ha:'Impossible de\ncharger les matchs.',txt:''}));
 for(let i=0;i<240;i++)image();
 assert.equal(pont.date(hote),null);
 // Le match fini quitte la pelouse, et son score tombe dans « Dernier match » :
 // l'herbe ne le montre plus, même un instant.
 const vu=()=>ecran.colle.filter(c=>c.i===texte).at(-1).a;
 const fini={...etat,scene:'horloge',ha:'Terminé',txt:'2 – 1',sc:[2,1],chrono:5400};
 pont.etat(hote,JSON.stringify(fini));
 for(let i=0;i<240;i++)image();
 assert.equal(vu(),1,'le score est peint');
 pont.etat(hote,JSON.stringify({...etat,match:'suivant',ha:'Dimanche\n21 juin',txt:'15h00'}));
 image();
 assert.equal(vu(),0,'le score est parti avec son match');
 for(let i=0;i<240;i++)image();
 assert.equal(vu(),1,'la date du match suivant est peinte');
 assert.equal(JSON.parse(pont.date(hote))[1].mot,'21 juin');
 console.log('Passage : la date dite est la date peinte, le score s’en va avec son match');
})().catch(e=>{process.exitCode=1;process.stderr.write(String(e&&e.stack||e)+'\n')});
