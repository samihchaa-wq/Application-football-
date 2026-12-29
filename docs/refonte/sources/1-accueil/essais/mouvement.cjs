// Échantillonne les articulations du véritable modèle, sans écran ni WebGL.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'..',f),'utf8');
const PF={lerp:(x,y,t)=>x+(y-x)*t,clamp:(x,a=0,b=1)=>Math.max(a,Math.min(x,b)),
 smooth(a,b,x){const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)}};
const window={};
new Function('window',lire('../../valides/1-accueil.html').split('/* three.min.js */')[1].split('</script>')[0])(window);
new Function('PF',lire('terrain.js'))(PF);
const code=lire('scene3d.js').split('/* la pelouse qu')[0]
 .replace('seg(ta,po,','PF.p.push(h0,ge,an,ta,po);seg(ta,po,')
 .replace('co=P0.slice();','co=P0.slice();PF.p.push(e,co,ma);')
 .replace('coiffure(tet,H,o);','PF.p.push(hc);coiffure(tet,H,o);');
new Function('window','PF',code+'PF.draw=(r,c,j,o)=>{R=r;posture(c,j,o);corps(o)};})();')(window,PF);
const G={seg(){}},R={G,H:G},ten=PF.tenue('#dc1736','#ffffff',0);
const dist=(x,y)=>Math.hypot(...x.map((a,i)=>a-y[i]));
// Par défaut, avatar d’origine. Passer les indices 0 à 74 pour rejouer
// la même vérification sur toutes les silhouettes, sans changer les seuils.
const id=Number(process.argv[2]??37);
assert(Number.isInteger(id)&&id>=0&&id<75);
const forme=PF.silhouette({taille:Math.floor(id/15),corpulence:Math.floor(id/3)%5,epaules:id%3});
const gr=forme.gr;
let count=0;
for(const [n,A] of Object.entries(PF.touches)){
 let worst=0,where,low=10,miss=0;
 for(const g of [-1,1]){
  const T=A.tour?(n==='doubleTour'?.676:.55):0;
  const e={n,g,tc:0,tf:A.tient||0,T,renvoi:true},j={d:0,x:0,y:0,ge:[e]};
  let last,sansAppui=0;
  for(let i=-90;i<120*(1.32+e.tf);i++){
   const t=i/120,x=PF.clamp(t/(T||1)),a=A.tient?PF.appui(e,t):{h:0,cote:0};
   const b={x:PF.lerp(A.u,.45,x),y:(PF.lerp(A.v,.115,x)+a.cote)*g*.5,z:A.z+a.h+5.2*T*T*x*(1-x)};
   b.x*=gr;b.y*=gr;b.z*=gr;
   const o={t,s:gr,...forme,x:0,z:0,y:0,d:0,id:0,run:0,piv:0,leve:0,peau:'#dba278',ch:'#261914',cf:0,ba:4,sh:'#ffcf32',ten,fin:true};
   PF.p=[];PF.draw(R,{b,t,Tj:1},j,o);count++;
   const p=PF.p.map(([r,h,f])=>[r,h+o.y,f]);
   assert.equal(p.length,17);
   assert(p.flat().every(Number.isFinite),n);
   for(const k of [0,5]){
    assert(Math.abs(dist(p[k],p[k+1])-.29)<1e-6,n);
    assert(Math.abs(dist(p[k+1],p[k+2])-.30)<1e-6,n);
    const dir=pose=>pose[k+4].map((x,i)=>(x-pose[k+3][i])/.148);
    const botte=dir(p),tibia=p[k+1].map((x,i)=>(x-p[k+2][i])/.30);
    assert(Math.abs(Math.hypot(...botte)-1)<1e-6,n+' longueur de chaussure');
    const flexion=botte.reduce((s,x,i)=>s+x*tibia[i],0);
    assert(flexion>=Math.sin(-.73)-1e-6&&flexion<=Math.sin(.42)+1e-6,n+' angle de cheville');
    if(last)assert(dist(botte,dir(last))<.30,n+' retournement du pied');
    low=Math.min(low,p[k+3][1],p[k+4][1]);
   }
   if(last)p.forEach((v,k)=>{const d=dist(v,last[k]);if(d>worst){worst=d;where=[i,k]}});
   if(i===0&&['pied','droit','gauche','talon','talonSaute','volee','pose','ciseau','bicyclette','scorpion','pichenette','exterieur','interieur','croise','tour','foulard','clipper'].includes(n)){
    const c=[b.y*2/gr,(b.z+.14)/gr,b.x/gr],k=g>0?8:3;
    const d=Math.min(...Array.from({length:21},(_,l)=>dist(c,p[k].map((z,m)=>PF.lerp(z,p[k+1][m],l/20)))));
    // Le pied suit la taille du joueur, le rayon du ballon reste fixe.
    miss=Math.max(miss,Math.abs(d*gr-(.14+.060*gr)));
   }
   // Les extrémités de la chaussure sont à environ 5–6 cm du sol
   // à plat. Tolérer la bascule sur la pointe et le talon.
   if(Math.min(p[3][1],p[4][1],p[8][1],p[9][1])>.083)sansAppui++;
   last=p;
  }
  const plafond=({bicyclette:.40,ciseau:.38,scorpion:.38,hop:.43,crossover:.43,doubleTour:.40})[n]??(A.saut?.33:0);
  assert(sansAppui/120<=plafond,n+' : temps sans appui '+sansAppui/120);
  if(A.saut)assert(sansAppui>=12,n+' : saut absent');
  if(process.env.DETAIL&&sansAppui)console.log(n,g,Math.round(sansAppui*1000/120),'ms sans appui');
 }
 assert(worst<.10,n+' : discontinuité de pose '+worst);
 assert(low>.025,n+' : pied sous la pelouse');
 assert(miss<.023,n+' : écart au contact '+miss);
 if(process.env.DETAIL)console.log(n,worst.toFixed(3),where,low.toFixed(3),miss.toFixed(3));
}
console.log(count,'poses à 120 Hz, deux côtés');

// Mesurer dans le repère du rendu, là où le terrain est incliné.
// La balle ne doit pas s'enfoncer dans la jambe pendant son orbite.
const solveur=lire('scene3d.js').split('function volumesBallon(')[1].split('const pose3=')[0];
new Function('window','PF',code+'PF.volumes=function volumesBallon('+solveur+';})();')(window,PF);
let contacts=0;
for(const n of ['tour','inverse','doubleTour','hop','crossover']){
 for(const g of [-1,1]){
  const A=PF.touches[n],T=n==='doubleTour'?.676:.55;
  const j={x:0,y:0,d:0,role:'rond',ge:[{n,g,T,tc:0,tf:0}]};
  const b={vu:1},c={b,Tj:1,gB:1.12};
  let avant;
  for(let i=0;i<=T*120;i++){
   c.t=i/120;
   const f=c.t/T;
   b.x=PF.lerp(A.u,.45,f);b.p=PF.lerp(A.v,.115,f)*g;b.y=b.p/2;
   b.z=A.z+5.2*T*T*f*(1-f);
   b.x*=gr;b.y*=gr;b.p*=gr;b.z*=gr;
   const v=PF.volumes(c,b,1,0),pieces=[];
   const o={t:c.t,s:gr,...forme,x:0,z:0,y:0,d:0,id:0,run:0,piv:0,leve:0,peau:'#dba278',ch:'#261914',cf:0,ba:4,sh:'#ffcf32',ten,fin:true,
    volume(...args){pieces.push(args);v.ajouter(...args)}};
   PF.p=[];PF.draw(R,c,j,o);
   let centre;
   v.placer({position:{set(...p){centre=p}}});
   assert(pieces.length>12&&centre.every(Number.isFinite));
   for(const [a,d,r,s] of pieces){
    const u=d.map((x,k)=>x-a[k]);
    const q=PF.clamp(u.reduce((som,x,k)=>som+x*(centre[k]-a[k]),0)/(dist(a,d)**2||1));
    const proche=a.map((x,k)=>x+u[k]*q);
    assert(dist(centre,proche)>=.14+PF.lerp(r,s,q)-.01,n+' : pénétration du ballon');
   }
   if(avant)assert(dist(centre,avant)<.09,n+' : déplacement brusque du ballon');
   avant=centre;contacts++;
  }
 }
}
console.log(contacts,'positions du ballon pendant les tours');
