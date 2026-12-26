// seul.js : le joueur seul, à un niveau donné, sans rien forcer. node seul.js <niveau> [n] [pas] [depart en images]
const A=require('./atelier');const[,,niv,n='60',q='4',dep='150',k='2.2']=process.argv;
(async()=>{const b=await A.nav();const p=await A.page(b,__dirname+'/index.html',{hash:'seul',dpr:2,seed:+(process.env.G||7)});
 const d=await p.evaluate(async([niv,n,q,dep,k])=>{pas(20);C.nous().forEach(j=>j.niv=+niv);pas(+dep-20);const x=C.nous()[0];window.note=()=>{const e=C.b.e;return C.b.m+' '+(e?e.n:'')};
  const[cx,cy]=C.xy(x.p);return film({n:+n,pas:+q,k:+k,cx,cy,cols:12,L:200,H:150})},[niv,n,q,dep,k]);
 A.sauve(d,__dirname+'/vues/seul-'+niv+'.png');await b.close()})().catch(e=>{console.log(e.message);process.exit(1)});
