// vrai.js : le terrain à la vraie taille du téléphone. node vrai.js <sortie> <niveaux 4 ou 0,3> [n] [pas] [L] [H] [cols] [depart]
const A=require('./atelier');const[,,out,niv,n='40',q='4',L='120',H='120',cols='10',dep='200']=process.argv;
(async()=>{const b=await A.nav();const p=await A.page(b,__dirname+'/index.html',{hash:'seul',dpr:3,seed:+(process.env.G||7)});
 const d=await p.evaluate(async([niv,n,q,L,H,cols,dep])=>{const N=niv.split(',').map(Number);if(N.length>1)C.scene('cercle',{places:16,n:N.length,trait:1});C.nous().forEach((j,i)=>j.niv=N[i]);pas(+dep);
  const x=C.nous()[+(window.QUI||0)];let[cx,cy]=N.length>1?[0,0]:C.xy(x.p);window.note=()=>{const e=C.b.e;return e?e.n:''};
  return film({n:+n,pas:+q,k:1,cx,cy:N.length>1?+cy+1.5:cy,cols:+cols,L:+L,H:+H,e:2})},[niv,n,q,L,H,cols,dep]);
 A.sauve(d,'/tmp/'+out+'.png');await b.close()})().catch(e=>{console.log(e.message);process.exit(1)});
