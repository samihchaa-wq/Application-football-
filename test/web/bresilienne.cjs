// La brésilienne de l'accueil, jouée par les scripts que l'appli livre : la
// règle des niveaux, un ballon qui ne touche jamais l'herbe, le joueur du
// téléphone en haut et de face, et rien qui saute quand on arrive ou qu'on part.
//   node test/web/bresilienne.cjs [graine] : une autre partie, au hasard.
const assert=require('node:assert/strict');
const {appareil,cercle,joueurs}=require('./pelouse_outils.cjs');

// Ce que chaque niveau ajoute aux précédents. Une possession compte autant de
// jongles que le niveau, au plus.
const REGLE=[['pied'],['interieur'],['cuisse','tete'],
 ['exterieur','poitrine','epaule','talon','pigeon','tour','inverse','sol'],
 ['double','deux','tourSaute','toupie','front','epaules','pose','nuque','croise','teteSautee','talonSaute','aveugle']];
const NIVEAU=Object.fromEntries(REGLE.flatMap((l,n)=>l.map(k=>[k,n])));
// En mètres et en secondes : au-delà, ce n'est plus un geste, c'est un saut.
const VITE={tete:7,bassin:7,main:12,pied:14,orteil:16,tourne:9.5,ballon:16};
const cote=x=>Math.abs(((x+Math.PI)%(2*Math.PI)+2*Math.PI)%(2*Math.PI)-Math.PI);

async function partie({graine,hz,secondes,places,evenements}){
 let g=graine*7919;Math.random=()=>(g=g*16807%2147483647)/2147483647;
 const tous=joueurs(20),e={...cercle,places,coach:'Sam',joueurs:tous.slice(0,places-2)},a=appareil();
 await a.ouvre(e);await a.prets(5);
 const T=a.troupe(),c=a.c,avant=new Map(),installe=new Map(),pose=new Map(),recu=new Set();
 let ballon=null,derniere=null,passes=0,suite=[...evenements];
 const vite=(k,v,qui)=>assert(v<VITE[k],`${qui} : ${k} à ${v.toFixed(1)}, à ${c.t.toFixed(2)} s`);
 for(let i=0;i<secondes*hz;i++){
  if(suite.length&&i/hz>suite[0][0]){suite.shift()[1](e,tous,T);a.etat(e)}
  a.image(1000/hz);

  // Le ballon, dans des mètres de joueur ; z est son point le plus bas.
  const b=c.b,m=1/T.ech;
  if(b.vu>.9){assert(b.z*m>.07,`ballon à ${(b.z*m).toFixed(2)} m de l’herbe`);
   if(ballon)vite('ballon',Math.hypot(b.x-ballon.x,(b.y-ballon.y)*2,b.z-ballon.z)*m*hz,'ballon');
   ballon={x:b.x,y:b.y,z:b.z}}else ballon=null;

  // La règle des niveaux.
  const P=T.R.P[0];
  if(P&&P!==derniere&&P.m){derniere=P;passes++;const q=[...T.A.values()].find(x=>x.m===P.m)?.q;
   if(q){recu.add(q.pid);assert(P.X.length<=q.niv+1,`${P.X.length} jongles au niveau ${q.niv+1}`);
    for(const {fig,k} of P.X)assert(NIVEAU[fig||k]<=q.niv,`${fig||k} au niveau ${q.niv+1}`)}}

  let moi=null,haut=99;
  for(const A of T.A.values()){const q=A.q,ech=A.ech;if(!A.f||c.t<q.w)continue;
   const J=A.S.places(),x=q.x/ech,z=q.y*2/ech,co=Math.cos(A.cap),si=Math.sin(A.cap),qui=`${q.nom} (${A.m?.JU.L.map(x=>`${x.k}${x.c} ${(T.R.t-x.t).toFixed(2)}`).join(', ')||A.genre})`,
    la=k=>[x+J[k].x*co+J[k].z*si,J[k].y,z-J[k].x*si+J[k].z*co],loin=(p,o)=>Math.hypot(...p.map((v,n)=>v-o[n])),
    corps={tete:la('tete'),bassin:la('bassin')};
   for(const s of 'GD')for(const n of ['main','pied','orteil'])corps[n+s]=la(n+s);
   assert(Object.values(corps).flat().every(Number.isFinite),'un membre s’est perdu');
   const v=avant.get(q);
   if(v&&v.i===i-1&&v.S===A.S&&Math.abs(ech/v.ech-1)<.002){vite('tourne',cote(A.cap-v.cap)*hz,qui);
    for(const k in corps)vite(k.replace(/[GD]$/,''),loin(corps[k],v.corps[k])*hz,qui)}
   avant.set(q,{i,ech,corps,cap:A.cap,S:A.S});

   // Le genou se plie toujours du côté où pointe le pied.
   for(const s of 'GD'){const [H,K,C,O]=['cuisse','tibia','pied','orteil'].map(n=>J[n+s].clone()),
     jambe=C.clone().sub(H).normalize(),tibia=C.clone().sub(K).normalize(),pli=K.sub(H),pointe=O.sub(C).normalize();
    pli.addScaledVector(jambe,-pli.dot(jambe));pointe.addScaledVector(tibia,-pointe.dot(tibia));
    if(pli.length()>.03&&pointe.length()>.35)assert(pli.normalize().dot(pointe.normalize())>-.2,`${qui} : genou ${s} à l’envers à ${c.t.toFixed(2)} s`)}

   if(!A.m){installe.delete(q);continue}
   if(!installe.has(q))installe.set(q,c.t);
   if(c.t-installe.get(q)<2)continue;
   if(q.toi)moi=A;else haut=Math.min(haut,q.y);
   // Un pied posé ne glisse pas, quel que soit le nombre d'images par seconde.
   const JU=A.m.JU,t=T.R.t;
   for(const s of 'GD'){const l=JU.pas[s],cle=q.pid+s;let n=l.length-1;while(n>0&&l[n].a>t)n--;
    if(t<l[n].b+.02||JU.L.some(x=>t>x.t-.75&&t<x.fin+.75)){pose.delete(cle);continue}
    const u=pose.get(cle);
    if(u&&u.pas===l[n]&&u.ech===ech)assert(loin(corps['orteil'+s],u.p)<.02,`${qui} : le pied posé glisse à ${c.t.toFixed(2)} s`);
    else pose.set(cle,{pas:l[n],ech,p:corps['orteil'+s]})}}
  if(moi){assert(moi.q.y<haut,'le joueur du téléphone est en haut');assert(cote(moi.cap)<1.3,'et de face')}}
 assert(passes>secondes/8,`${passes} passes en ${secondes} s`);
 assert(recu.size>=Math.min(passes,places-4)*.6,'le ballon passe par tout le monde');
 return passes}

// Des gens arrivent et partent, même celui qui a le ballon.
const evenements=[
 [5,(e,_,T)=>{const m=T.R.porteur(),q=[...T.A.values()].find(x=>x.m&&x.m===m)?.q;e.joueurs=e.joueurs.filter(j=>j.id!==(q&&!q.toi?q.pid:'p5'))}],
 [9,(e,tous)=>{e.joueurs=[...e.joueurs,tous.find(j=>!e.joueurs.some(x=>x.id===j.id))]}],
 [13,e=>{e.places=20}],
 [17,e=>{e.joueurs=e.joueurs.map((j,i)=>i===4?{...j,att:true}:j)}]];
(async()=>{const g=+process.argv[2]||0;let passes=0;
 for(const [graine,hz,secondes,places] of [[1,60,20,12],[2,30,20,16],[3,120,10,20]])
  passes+=await partie({graine:graine+3*g,hz,secondes,places,evenements});
 // Le joueur du téléphone dit « Présent » pendant que les autres jouent : tout
 // le cercle tourne pour lui donner la place du haut.
 passes+=await partie({graine:4+3*g,hz:60,secondes:16,places:14,evenements:[
  [0,e=>{e.joueurs=e.joueurs.filter(j=>!j.toi)}],[7,(e,tous)=>{e.joueurs=[...e.joueurs,tous.find(j=>j.toi)]}]]});
 // « Moins d'animations » : chacun est à sa place, une fois pour toutes.
 const a=appareil({calme:true});await a.ouvre({...cercle,joueurs:joueurs(6)});await a.prets();
 let images=0;while(a.image()&&images<50)images++;
 assert(images<50,'le dessin s’arrête');assert(!a.troupe().R.P.length,'personne ne joue');
 // Sans 3D, chacun garde un visage et des cheveux.
 a.troupe().membres((q,l)=>{if(q.role!=='rond')return;const couleurs=new Set(l.map(x=>x[x.length-1]));assert(couleurs.size>=4,'peau, cheveux, maillot, short')});
 console.log(`Brésilienne : ${passes} passes, la règle est tenue, rien ne saute`);
})().catch(e=>{console.error(e);process.exit(1)});
