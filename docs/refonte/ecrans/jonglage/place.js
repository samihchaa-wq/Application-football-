// place.js : après avoir perdu puis ramassé le ballon, revient-il à sa place ? Et quand un second joueur arrive ? node place.js [page.html]
const A=require('./atelier');const F=require('path').resolve(process.argv[2]||__dirname+'/index.html');
(async()=>{const b=await A.nav();const p=await A.page(b,F,{hash:'seul-0',dpr:1});
 console.log(JSON.stringify(await p.evaluate(()=>{const R=C.ramasse;let quand=-1,pertes=0;const E={'au ramassage':0,'1 s après':0,'2 s après':0,'3 s après':0};let vmax=0,saut=0,av;
  C.ramasse=function(j){R.call(C,j);quand=0;pertes++};const ec=j=>{const[x,y]=C.xy(j.p);return Math.hypot(j.x-x,j.y-y)/C.Tj};
  for(let i=0;i<60*240;i++){pas(1);const j=C.nous()[0];if(quand<0)continue;quand++;const s=quand-56;for(const[k,q]of[['au ramassage',2-56],['1 s après',60],['2 s après',120],['3 s après',180]])if(s===q)E[k]=Math.max(E[k],+ec(j).toFixed(2));if(s>0)vmax=Math.max(vmax,Math.hypot(j.vx,j.vy)/C.Tj)}
  /* un second joueur arrive juste après un ramassage, vingt fois */
  let pire=0;for(let n=0;n<20;n++){PF.choix.n=1;C.scene('cercle',{places:16,n:1,trait:1});C.nous().forEach(j=>j.niv=0);const p0=pertes;let g=0;while(pertes===p0&&g++<60*60)pas(1);pas(70);PF.choix.n=2;C.scene('cercle',{places:16,n:2,trait:1});pas(60*5);C.nous().forEach(j=>pire=Math.max(pire,ec(j)))}
  return Object.assign({pertes},E,{'vitesse du retour':+vmax.toFixed(2),'à deux, écart au pire 5 s après':+pire.toFixed(2)})})));await b.close()})().catch(e=>{console.log(e);process.exit(1)});
