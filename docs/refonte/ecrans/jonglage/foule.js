// foule.js : l'accueil avec plus de joueurs, pour voir si le cercle vert se repère. node foule.js <sortie.png> <joueurs> [places] [sans3d]
const A=require('./atelier');const{chromium}=require('playwright');const[,,out,n='16',pl='16',plat]=process.argv;
(async()=>{const b=plat?await chromium.launch({args:['--disable-gpu','--disable-3d-apis','--disable-software-rasterizer']}):await A.nav();const p=await A.page(b,__dirname+'/index.html',{hash:'seul',dpr:2,h:927,w:390});
 await p.evaluate(([n,pl])=>{C.scene('cercle',{places:pl,n,trait:1});pas(900);C.draw();document.querySelector('.choix').style.display='none'},[+n,+pl]);
 await p.locator('.stage').screenshot({path:out});await b.close()})().catch(e=>{console.log(e);process.exit(1)});
