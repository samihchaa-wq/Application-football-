/* Le match, sans les joueurs. Le cercle est peint avant le match, un peu usé : le trait redevient bien blanc là où
   le ballon est passé. Un tour dure tout le match : à la mi-temps il est en bas, à la fin il est revenu en haut.
   Un but : il quitte le cercle, frappe le score et reprend sa place. */
(function(){
const {lerp,clamp}=PF,TAU=Math.PI*2,TOUR=9.15; /* il roule sur le trait */
Object.assign(PF.terrain,{
 entreHorloge(was,o){
  const c=this,b=c.b;
  /* tout le monde rentre au vestiaire */
  c.traceur=null;c.nous().forEach((j,i)=>c.sortir(j,(j.x>=0?1:-1)*(c.demi()+3+i%4),j.y*.7));
  c.moi=null;c.file=[];c.places=[];c.ordre=[];
  if(was!=='horloge'){c.tour=c.fait=0;c.tv=0;b.dep={x:b.x,y:b.y,z:b.z,t:0}}
  c.arc=1;c.traitS.set(1);c.coupB=null;b.m='horl';b.vers=b.chez=null;c.eau=o.eau||0},

 /* un point du tour, a compté en tours depuis le haut */
 surTour(a){return[Math.sin(a*TAU)*TOUR,-Math.cos(a*TAU)*TOUR]},

 /* le ballon rejoint la place que donne le chrono, sans jamais la dépasser, et le trait blanchit derrière lui */
 aiguille(dt){
  const c=this;if(c.tour>.999&&c.tourT<.99)c.tour=0; /* la fin et le début sont le même point, en haut */
  const e=c.tourT-c.tour,d=Math.abs(e),v=Math.sign(e)*Math.min(.42,Math.sqrt(.26*d)),a=dt*.9;
  c.tv=clamp(v,c.tv-a,c.tv+a);
  if(d<.0004){c.tour=c.tourT;c.tv=0}else c.tour+=Math.sign(e)*Math.min(Math.abs(c.tv)*dt,d);
  c.fait=c.tour;
  if(Math.abs(c.tv)>.03&&Math.random()<dt*30)c.poudre(1,()=>{const[x,y]=c.surTour(c.tour-.008),q=()=>(Math.random()-.5)*2.4;return{x,y:.25,z:y,vx:q(),vy:1.2+Math.random()*1.6,vz:q(),s:.18+Math.random()*.2,d:.4+Math.random()*.4,a:.6}})},

 horloge(dt){
  const c=this,b=c.b,B=c.coupB;
  if(!B){
   const q=b.dep;if(!q)c.aiguille(dt);const[x,y]=c.surTour(c.tour);
   if(!q){b.x=x;b.y=y;b.z=0;return}
   /* il arrive d'ailleurs : une petite cloche jusqu'au cercle */
   q.t+=dt/.95;const f=Math.min(1,q.t),g=f*f*(3-2*f);b.x=lerp(q.x,x,g);b.y=lerp(q.y,y,g);b.z=q.z*(1-g)*(1-g)+3.4*g*(1-g);
   if(f>=1){b.dep=null;b.z=0}
   return}
  B.t+=dt;b.dep=null;const[ox,oy]=c.surTour(c.tour);
  if(B.p===0){ /* il recule et tourne sur place : il prend son élan. Il ne suit pas le cercle, qui ne montre que le temps passé */
   const f=clamp(B.t/(B.nous?.6:.32)),k=1+.085*f*f*(3-2*f),l=Math.hypot(ox,oy);
   b.x=ox*k;b.y=oy*k;b.z=0;b.toupie=(B.nous?30:16)*f;
   /* des gouttes et des brins giclent derrière lui */
   if(f>.25)c.poudre(B.nous?2:1,()=>{const q=()=>(Math.random()-.5)*4,v=3+Math.random()*4;return{x:b.x+ox/l*.4,y:.3,z:b.y+oy/l*.4,vx:ox/l*v+q(),vy:1.6+Math.random()*3,vz:oy/l*v+q(),s:.16+Math.random()*.2,d:.35+Math.random()*.4,a:.75}});
   if(f>=1){B.p=1;B.t=0;B.x=b.x;B.y=b.y;b.toupie=0}}
  else if(B.p===1){ /* il plonge sur le score */
   const f=clamp(B.t/(B.nous?.58:.46));b.x=lerp(B.x,0,f);b.y=lerp(B.y,-.2,f);b.z=4*(B.nous?8.5:3.4)*f*(1-f);
   if(B.nous)c.poudre(2,()=>({x:b.x,y:b.z+.4,z:b.y,vx:0,vy:.4,vz:0,s:.5+Math.random()*.4,d:.34,a:.42}));
   if(f>=1){B.p=2;B.t=0;c.impact(B.nous)}}
  else{ /* il rebondit et reprend sa place sur le cercle */
   const r=B.p===2,f=clamp(B.t/(r?B.nous?1.35:.9:.4));c.tv=0;
   b.x=r?lerp(0,ox,f):ox;b.y=r?lerp(-.2,oy,f):oy;b.z=4*(r?B.nous?7.6:3:.7)*f*(1-f);
   if(f>=1){B.t=0;if(r)B.p=3;else{b.z=0;c.coupB=null}}}
 },

 frappe(nous){const c=this;if(c.coupB||c.mode!=='horloge')return;c.coupB={nous,p:0,t:0}},
 impact(nous){
  const c=this;
  c.gerbe(nous?190:70,nous?1:.55);c.onde={r:.6,f:nous?1:.4};c.secou=nous?1:.3;
  c.surBut(nous);c.txt.p=0;[c.txt.a,c.txt.ha,c.txt.hb]=c.txt.n;c.vTxt=4.2;c.dans(1,()=>c.vTxt=1.5)},
});
})();
