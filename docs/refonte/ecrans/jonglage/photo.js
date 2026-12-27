// photo.js : la page entière telle qu'on l'ouvre. node photo.js <sortie> <hash> <largeur> <hauteur> [dpr] [ms] [sombre]
const {chromium}=require('playwright');const[,,out,hash,w,h,dpr='2',ms='3500',sombre='']=process.argv;
(async()=>{const b=await chromium.launch({args:['--use-gl=swiftshader','--enable-webgl','--ignore-gpu-blocklist']});
 const c=await b.newContext({viewport:{width:+w,height:+h},deviceScaleFactor:+dpr,colorScheme:sombre?'dark':'light',hasTouch:+w<700,isMobile:+w<700});const p=await c.newPage();const err=[];p.on('pageerror',e=>err.push(e.message));p.on('console',m=>{if(m.type()==='error')err.push(m.text())});
 await p.goto('file://'+__dirname+'/index.html#'+hash);await p.waitForTimeout(+ms);await p.screenshot({path:'/tmp/'+out+'.png'});
 const d=await p.evaluate(()=>({sw:document.documentElement.scrollWidth,iw:innerWidth,vif:document.querySelector('.vif').textContent,choix:document.querySelector('.choix').getBoundingClientRect().toJSON(),rond:document.querySelector('.rond').getBoundingClientRect().toJSON(),niv:PF.current()&&PF.current().nous().map(j=>j.niv)}));
 console.log(out,JSON.stringify({sw:d.sw,iw:d.iw,vif:d.vif,choix:[Math.round(d.choix.top),Math.round(d.choix.height)],rond:[Math.round(d.rond.top),Math.round(d.rond.bottom)],niv:d.niv}),err.length?'ERREURS '+err.join(' | '):'');await b.close()})().catch(e=>{console.log(e.message);process.exit(1)});
