// contact.js : chaque geste juste avant, pendant et après le contact, de face puis de dos. node contact.js <sortie.png> [images après le contact, séparées par des virgules]
const A=require('./atelier');(async()=>{const b=await A.nav();const p=await A.page(b,__dirname+'/index.html',{hash:'deux-100-100',dpr:2,seed:5});
 A.sauve(await p.evaluate(O=>{const L=150,H=170,k=3,D=C.cv.width/C.W,G=['pied','tete','cuisse','epaule','talon','tour','nuque','pose'],cv=document.createElement('canvas');cv.width=L*O.length*2;cv.height=H*G.length;const x=cv.getContext('2d');x.font='14px sans-serif';
  const photo=(j,X,Y,s)=>{const V=C.V,A=[V.x.x,V.z.x,V.pxm.x];V.x.x=j.x;V.z.x=j.y;V.pxm.x=A[2]*k;C.camera(0);C.draw();x.drawImage(C.cv,(C.W/2-L/2)*D,(V.cy.x-H*.8)*D,L*D,H*D,X,Y,L,H);x.fillStyle='#fff';x.fillText(s,X+4,Y+15);[V.x.x,V.z.x,V.pxm.x]=A};
  /* on attend le geste, puis on photographie autour du contact */
  const vu={};for(let i=0;i<60*400&&Object.keys(vu).length<16;i++){pas(1);const e=C.b.e,j=C.b.vers;if(C.b.m!=='air'||!j)continue;const n=C.nous().indexOf(j),c=n+e.n,r=Math.round((e.tc-C.t)*60);if(vu[c]||r!==8)continue;vu[c]=1;let f=-8;O.forEach((o,q)=>{pas(o-f);f=o;photo(j,(n*O.length+q)*L,G.indexOf(e.n)*H,e.n+' '+o)})}
  return cv.toDataURL()},(process.argv[3]||'-8,-4,0,4,8,14').split(',').map(Number)),process.argv[2]);await b.close()})().catch(e=>{console.log(e);process.exit(1)});
