// film.js : une suite d'images du joueur du haut ou du bas. node film.js <adresse> <0|1> <sortie.png> [n] [pas] [départ]
const A=require('./atelier');const[,,h,i,out,n='72',q='5',dep='500']=process.argv;
(async()=>{const b=await A.nav();const p=await A.page(b,__dirname+'/index.html',{hash:h,dpr:2,seed:11});
 A.sauve(await p.evaluate(([i,n,q,dep])=>{pas(+dep);window.note=()=>C.b.e?C.b.e.n:'';const[cx,cy]=C.xy(C.nous()[i].p);return film({n:+n,pas:+q,k:2,cx,cy,cols:18,L:110,H:150})},[+i,n,q,dep]),out);await b.close()})().catch(e=>{console.log(e);process.exit(1)});
