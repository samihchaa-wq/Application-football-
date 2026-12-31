// Deux choses vues sur un vrai téléphone, le 28 décembre 2026.
// 1. Avant l'ouverture, le traceur avançait à vue d'œil, puis repartait de zéro
//    à chaque minute. Il avance avec la vraie heure, pour finir quand la convocation part.
// 2. Un ralenti au démarrage de l'appli allégeait le dessin, et il restait flou
//    ensuite. Il redevient net dès que l'appareil suit.
// On joue les vrais scripts ; les images arrivent au rythme voulu.
const assert=require('node:assert/strict');
const outils=require('./pelouse_outils.cjs');
const appareil=()=>outils.appareil({finesse:3});
const avant={...outils.cercle,scene:'vide',trace:.35,ha:'Jeudi\n7 janvier'};

(async()=>{
 // --- le traceur ---
 let a=appareil();await a.ouvre(avant);a.joue(12);
 assert(Math.abs(a.c.arc-.35)<.001,`il se place où en est la semaine : ${a.c.arc}`);
 a.joue(60);assert(Math.abs(a.c.arc-.35)<.001,`il ne prend pas d'avance sur l'heure : ${a.c.arc}`);
 let bas=1;const suit=c=>{bas=Math.min(bas,c.arc)};
 for(let i=1;i<=5;i++){a.etat({...avant,trace:.35+i/10080});a.joue(60,17,suit)}
 assert(bas>.349,`il ne repart pas de zéro à la minute suivante : ${bas}`);
 assert(Math.abs(a.c.arc-(.35+5/10080))<.001,'il suit la vraie heure');
 // la dernière heure, puis la convocation part : il ferme le cercle et s'en va, sans rien recommencer
 for(const h of[60,30,1])a.etat({...avant,trace:1-h/10080}),a.joue(12);
 assert(a.c.arc>.999,`le cercle est presque fermé : ${a.c.arc}`);bas=1;
 a.etat({...avant,scene:'cercle',trace:undefined});a.joue(1,17,suit);assert.equal(a.c.arc,1,'fermé quand la convocation part');assert(bas>.999,'sans repartir de zéro');
 a.joue(12);assert(!a.c.traceur,'il a quitté le terrain');
 a=appareil();await a.ouvre(avant);a.joue(12);
 // un autre match, dont l'ouverture est plus loin : là, le cercle se retrace
 a.etat({...avant,match:'n',trace:.1});a.joue(12);assert(Math.abs(a.c.arc-.1)<.001,'un autre match : il se retrace');

 // --- la netteté ---
 const cercle={...avant,scene:'cercle',trace:undefined},niv=()=>a.PF.trois.niveau;
 a=appareil();await a.ouvre(cercle);a.joue(6,70);a.joue(12);
 assert.equal(niv(),0,'net après un démarrage lent');
 a=appareil();await a.ouvre(cercle);a.joue(20);a.joue(8,n=>[60,48,38,30][n]);assert(niv()>0,'un appareil qui peine est allégé');
 a.joue(20);assert.equal(niv(),0,'net quand il ne peine plus');
 // un appareil toujours trop lent en grand : allégé, sans aller et retour sans fin
 a=appareil();await a.ouvre(cercle);let n=0,change=0;a.joue(120,n=>[60,34,22,18][n],()=>{if(niv()!==n){n=niv();change++}});
 assert(niv()>0,'il reste allégé');assert(change<=6,`sans hésiter sans fin : ${change}`);
 // l'économie d'énergie limite à 30 images par seconde : alléger ne change rien, donc on reste net
 a=appareil();await a.ouvre(cercle);a.joue(30,33);assert.equal(niv(),0,'net en économie d\'énergie');
 // Un changement dans Profil se voit sans faire sortir et revenir le joueur.
 const [joueur]=outils.joueurs(1),grand={...joueur,avatar:{...joueur.avatar,taille:2,coupe:'crete'}};
 a.etat({...cercle,joueurs:[joueur]});await a.prets();a.joue(5);
 const j=a.c.j.find(q=>q.pid===joueur.id),corps=()=>a.troupe().A.get(j).f,petit=corps(),taille=j.gr,x=j.x;
 a.etat({...cercle,joueurs:[grand]});a.image();
 assert.equal(corps(),petit,'l’ancien reste là pendant que le nouveau se prépare');
 for(let i=0;i<400&&corps()===petit;i++)await outils.souffle();
 assert.notEqual(corps(),petit,'il a changé');assert.equal(j,a.c.j.find(q=>q.pid===joueur.id),'c’est le même joueur');
 a.image();assert(j.gr>taille,'il a grandi');assert(Math.abs(j.x-x)<.5,'sur place');
 a.joue(3);
 console.log('Le traceur suit la semaine ; le dessin redevient net');
})().catch(e=>{process.exitCode=1;process.stderr.write(String(e&&e.stack||e)+'\n')});
