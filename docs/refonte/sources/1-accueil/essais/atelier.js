// atelier.js : ouvre une page de l'accueil, arrête son horloge, et la fait avancer image par image pour photographier le terrain
const {chromium}=require('playwright');const fs=require('fs');
const G=`(()=>{let s=SEED;Math.random=()=>{s=(s+0x6D2B79F5)|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}})()`;
exports.nav=()=>chromium.launch({args:['--use-gl=swiftshader','--enable-webgl','--ignore-gpu-blocklist']});
exports.page=async(b,f,{hash='seul',seed=7,w=393,h=852,dpr=2,err=[]}={})=>{
 const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:dpr});
 p.on('pageerror',e=>{err.push(e.message);console.log('ERREUR',e.message,(e.stack||'').split('\n').slice(1,4).join(' | '))});p.on('console',m=>{if(m.type()==='error')console.log('console',m.text())});
 await p.addInitScript(G.replace('SEED',seed));
 /* son horloge ne tourne jamais : c'est l'atelier qui avance le temps */
 await p.addInitScript(()=>{window.requestAnimationFrame=()=>1;const s=window.setTimeout;window.setTimeout=(f,d,...a)=>d===400?0:s(f,d,...a)});
 await p.goto('file://'+f+'#'+hash);await p.waitForFunction(()=>window.PF&&PF.current&&PF.current(),null,{timeout:20000});await p.waitForTimeout(300);
 await p.evaluate(()=>{PF.still=true;window.C=PF.current();window.pas=(n,dt=1/60)=>{for(let i=0;i<n;i++)C.step(dt)};
  /* photo d'un morceau du terrain, centré sur un point en mètres, agrandi */
  window.film=async({n,pas:q,cx,cy,k=2.6,L=170,H=190,cols=8,suit,e=1})=>{const c=C,D=c.cv.width/c.W,cv=document.createElement('canvas');const lig=Math.ceil(n/cols);cv.width=L*cols*e;cv.height=H*lig*e;const x=cv.getContext('2d');x.scale(e,e);x.font='15px sans-serif';
   const V0={...c.V};for(let i=0;i<n;i++){pas(q);const j=suit!==undefined?c.nous()[suit]:null,X=j&&cx===undefined?j.x:cx,Y=j&&cy===undefined?j.y:cy;
    const pxm=c.V.pxm.x,A=[c.V.x.x,c.V.z.x,c.V.pxm.x];c.V.x.x=X;c.V.z.x=Y;c.V.pxm.x=pxm*k;const S=c.camera;c.camera(0);c.draw();
    x.drawImage(c.cv,(c.W/2-L/2)*D,(c.V.cy.x-H*.72)*D,L*D,H*D,(i%cols)*L,(i/cols|0)*H,L,H);x.fillStyle='#fff';x.fillText(i,(i%cols)*L+4,(i/cols|0)*H+16);if(window.note)x.fillText(note(i)||'',(i%cols)*L+26,(i/cols|0)*H+16);
    x.strokeStyle='#0006';x.strokeRect((i%cols)*L,(i/cols|0)*H,L,H);[c.V.x.x,c.V.z.x,c.V.pxm.x]=A}
   return cv.toDataURL('image/png')}});
 return p};
exports.sauve=(d,f)=>fs.writeFileSync(f,Buffer.from(d.split(',')[1],'base64'));
