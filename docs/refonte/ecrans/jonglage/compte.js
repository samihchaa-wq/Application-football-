// compte.js : fait jouer longtemps sans dessiner, et vérifie la règle : jamais plus de touches que le niveau, seulement les gestes connus,
// à deux le ballon ne tombe jamais, seul il tombe jusqu'à 75 jours et plus jamais à 100. node compte.js [secondes]
const A=require('./atelier');const S=+(process.argv[2]||90);
(async()=>{const b=await A.nav();const p=await A.page(b,__dirname+'/index.html',{hash:'seul',dpr:1});
 const R=await p.evaluate(S=>{
  const T0=C.touche,P0=C.perd,X=[];let J=null;
  C.touche=function(j){J.t.push([j.k0,C.b.e.n,C.b.meme&&!J.neuf]);J.neuf=0;const g=C.b.e.n;T0.call(C,j);J.nt.push([j.k0,j.nt,j.niv,g,C.b.m])};
  const R0=C.ramasse;C.ramasse=function(j){J.neuf=1;R0.call(C,j)};
  const essai=(n,niv)=>{
   C.scene('vide',{});C.j=[];C.b.m='sol';C.b.x=C.b.y=C.b.z=0;C.b.chez=C.b.vers=C.b.e=null;pas(5);
   J={t:[],nt:[]};C.scene('cercle',{places:16,n,trait:1});C.nous().forEach((j,i)=>{j.k0=i;j.niv=niv[i]});let k=0;while(C.b.m==='sol'&&k++<900)pas(1);
   while(!J.t.length&&k++<1800)pas(1);J.t=[];J.nt=[];let sol=0,saut=0,ou='',av=null,modes={},x=0,durs=[],dern=C.t;
   for(let i=0;i<S*60;i++){pas(1);const q=C.b;modes[q.m]=(modes[q.m]||0)+1;if(n>1&&q.z<=.02)sol++;
    if(av){const s=C.Tj,d=Math.hypot(q.x-av[0],(q.y-av[1])/.5,q.z-av[2])/s;if(d>saut){saut=d;ou=av[3]+'>'+q.m+' '+(q.e?q.e.n:'')}}av=[q.x,q.y,q.z,q.m]}
   /* découpe en possessions : une possession commence à une passe reçue, ou après avoir ramassé */
   const G=[];for(const[j,g,m]of J.t){if(!m||!G.length||G[G.length-1].j!==j)G.push({j,g:[g]});else G[G.length-1].g.push(g)}G.pop();
   return{n,niv,nt:J.nt,G,modes,sol,saut:+saut.toFixed(3),ou}};
  for(let v=0;v<5;v++)X.push(essai(1,[v]));for(let a=0;a<5;a++)for(let q=a;q<5;q++)X.push(essai(2,[a,q]));return X},S);
 const N=[[1,['pied']],[2,['pied']],[3,['pied','tete','cuisse']],[4,['pied','tete','cuisse','talon','epaule']],[5,['pied','tete','cuisse','talon','epaule','tour','nuque','pose']]];let mal=0;
 for(const r of R){for(const i of r.niv.map((_,i)=>i)){const v=r.niv[i],G=r.G.filter(g=>g.j===i),seul=r.n===1,h={},fin={},tous={};let maxi=0,inc=0;
   G.forEach(g=>{h[g.g.length]=(h[g.g.length]||0)+1;maxi=Math.max(maxi,g.g.length);fin[g.g[g.g.length-1]]=(fin[g.g[g.g.length-1]]||0)+1;g.g.forEach(x=>{tous[x]=(tous[x]||0)+1;if(!N[v][1].includes(x))inc++})});
   const trop=!(seul&&v===4)&&maxi>N[v][0];if(trop||inc)mal++;
   console.log((seul?'seul':'deux '+r.niv.join('+')).padEnd(9),'niv',v,trop?'TROP':'ok',inc?'INCONNU':'ok','touches',JSON.stringify(h),'renvoi',JSON.stringify(fin),seul||v>2?JSON.stringify(tous):'')}
  const perdu=!!r.modes.perdu;if(r.n===2&&(perdu||r.sol))mal++,console.log('  !! ballon au sol à deux');if(r.n===1&&(r.niv[0]<4)!==perdu)mal++,console.log('  !! seul : perte inattendue');
  console.log('   sol',r.sol,'plus grand saut',r.saut,r.ou,JSON.stringify(r.modes))}
 for(const r of R){for(const[j,k,v,g,m]of r.nt)if(k>N[v][0]||k<1)mal++,console.log('  !! compte',r.niv,k,v);
  if(r.n===1&&r.niv[0]===4){let av=0,ok=0;for(const[,k,,g]of r.nt){if(k!==(av%5)+1&&av)mal++,console.log('  !! suite',av,k);if((k===5)!==(g==='nuque'&&k===5||g==='pose'))mal++,console.log('  !! pause',k,g);ok+=k===5;av=k}console.log('  seul à 100 jours :',ok,'enchaînements de cinq touches')}}
 console.log(mal?mal+' ANOMALIES':'RÈGLE RESPECTÉE');await b.close()})().catch(e=>{console.log(e.message);process.exit(1)});
