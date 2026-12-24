// fluide.js : mesure les à-coups. Pour chaque cas : à quelle vitesse au plus il se tourne, les secousses de cette rotation, de la tête et des bras,
// de combien il tourne en une minute, et l'écart entre son corps et la direction voulue au moment où il touche le ballon. node fluide.js [page.html]
const A=require('./atelier');const F=require('path').resolve(process.argv[2]||__dirname+'/index.html');
(async()=>{const b=await A.nav();for(const h of ['seul-50','seul-100','deux-0-0','deux-50-75','deux-100-100']){const p=await A.page(b,F,{hash:h,dpr:1});
 console.log(h.padEnd(13),JSON.stringify(await p.evaluate(()=>{pas(400);const M={},S={},plus=(k,v)=>{(S[k]||(S[k]=[])).push(Math.abs(v))};let tour=0;const X={};
  const w=a=>{a%=2*Math.PI;return a>Math.PI?a-2*Math.PI:a<-Math.PI?a+2*Math.PI:a};
  for(let i=0;i<60*120;i++){pas(1);C.nous().forEach((j,n)=>{const e=C.b.vers===j&&C.b.m==='air'||C.b.chez===j&&C.b.m==='tenu'?1:0,o=X[n],q={d:j.d,hd:j.hd,k:(j.k3||0)*(j.kg3||1),hoc:j.hoc||0,bras:j.eqs===undefined?e:j.eqs,sa:j.sa3||0,x:C.b.x,y:C.b.y};
   if(o){q.vd=w(j.d-o.d)*60;tour+=Math.abs(q.vd)/60;plus('vitesse rotation',q.vd);if(o.vd!==undefined)plus('secousse rotation',(q.vd-o.vd)*60);for(const k of['hd','k','hoc','bras','sa'])plus('saut '+k,q[k]-o[k])}X[n]=q})}
  for(const k in S){S[k].sort((a,b)=>a-b);M[k]=+S[k][S[k].length*.999|0].toFixed(2)}M['tours par minute']=+(tour/2/Math.PI/2/C.nous().length).toFixed(1);return M})));await p.close()}
 await b.close()})().catch(e=>{console.log(e);process.exit(1)});
