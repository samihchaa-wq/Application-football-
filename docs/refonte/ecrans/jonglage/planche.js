// planche.js : une suite de gestes forcée, image par image. node planche.js <sortie> <gestes,séparés,par,virgule> [n] [pas] [k] [cap]
const A=require('./atelier');const[,,out,seq,n='40',q='3',k='2.6',angle='',dep='0']=process.argv;
(async()=>{const b=await A.nav();const p=await A.page(b,__dirname+'/index.html',{hash:'seul',dpr:2});
 const d=await p.evaluate(async([seq,n,q,k,angle,dep])=>{const L=seq.split(',');pas(120);const j=C.nous()[0];j.niv=4;
  if(angle){j.p.ta=j.p.a=+angle*Math.PI/180;const[x,y]=C.xy(j.p);j.x=x;j.y=y;pas(90)}
  let i=0;C.phrase=()=>{const r=[];for(let k=0;k<L.length-1;k++)r.push(L[k+1]);return r};const T=C.touche;C.touche=function(j){window.vu=(window.vu||'')+C.b.e.n+' ';T.call(C,j)};
  C.accueil=()=>L[0];C.passe=()=>false;
  /* on se place juste avant le premier geste voulu */
  C.b.e=null;C.b.m='air';j.ge=[];const s=C.Tj*j.gr;j.suite=null;C.b.x=j.x;C.b.y=j.y+2;C.b.z=1;C.b.p=0;C.lance(j,.7,L[0],0);
  pas(+dep);window.note=()=>{const e=C.b.e;return C.b.m+' '+(e?e.n:'')};
  return film({n:+n,pas:+q,k:+k,suit:0,cols:10,L:150,H:190})},[seq,n,q,k,angle,dep]);
 A.sauve(d,'/tmp/'+out+'.png');await b.close()})().catch(e=>{console.log(e.message);process.exit(1)});
