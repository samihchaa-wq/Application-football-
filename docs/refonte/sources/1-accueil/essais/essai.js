// essai.js <dossier de sortie> : photographie l'accueil avec les avatars et vérifie : réponse, liste d'attente, prénoms, bords de l'écran
const A=require('./atelier');const S=process.argv[2]||'.';
(async()=>{const b=await A.nav(),err=[];let ko=0;const dit=(n,ok,x='')=>{if(!ok)ko++;console.log(ok?'ok ':'NON',n,x)};
 const ouvre=(hash,o={})=>A.page(b,__dirname+'/../../../valides/1-accueil.html',Object.assign({hash,h:927,w:390,err},o));
 const photo=async(p,n)=>{await p.evaluate(()=>C.draw());await p.locator('.stage').screenshot({path:`${S}/${n}.png`})};
 const etat=p=>p.evaluate(()=>({n:C.nous().filter(j=>j.role==='rond').length,file:C.file.length,toi:C.nous().filter(j=>j.toi).length,moi:C.moi&&C.moi.role,rep:document.querySelector('.p.oui').getAttribute('aria-pressed')}));
 let p=await ouvre('present');await p.evaluate(()=>pas(900));let e=await etat(p);dit('présent',e.n===15&&e.toi===1&&e.rep==='true',JSON.stringify(e));await photo(p,'present');
 /* chaque avatar répond au doigt, et son prénom reste dans l'écran */
 for(const h of['present','grand','trop','seul']){if(h!=='present'){await p.close();p=await ouvre(h);await p.evaluate(()=>pas(900))}
  const r=await p.evaluate(()=>{const R=document.querySelector('.pro').getBoundingClientRect(),st=document.querySelector('.stage').getBoundingClientRect(),q=document.querySelector('.qui'),L=[];
   for(const j of[...C.nous(),C.co].filter(Boolean)){const[x,y]=C.S(j.x,j.y,.8*C.Tj),X=R.left+x,Y=R.top+y,el=document.elementFromPoint(X,Y);el.dispatchEvent(new MouseEvent('click',{bubbles:true,clientX:X,clientY:Y}));const b=q.getBoundingClientRect(),n=j===C.co?'Coach':j.nom;
    L.push([n,q.classList.contains('la')&&q.textContent===n,b.left>=st.left&&b.right<=st.right,el.closest('button')?'bouton':'']);if(q.classList.contains('la'))el.dispatchEvent(new MouseEvent('click',{bubbles:true,clientX:X,clientY:Y}))}return L});
  dit('prénoms '+h,r.every(x=>x[1]&&x[2]),r.length+' '+JSON.stringify(r.filter(x=>!x[1]||!x[2])))}
 await p.close();p=await ouvre('present');
 const touche=async i=>p.evaluate(i=>{const j=C.nous()[i],R=document.querySelector('.pro').getBoundingClientRect(),[x,y]=C.S(j.x,j.y,.8*C.Tj);document.querySelector('.pro').dispatchEvent(new MouseEvent('click',{bubbles:true,clientX:R.left+x,clientY:R.top+y}));pas(10);return document.querySelector('.qui').textContent},i);
 await p.evaluate(()=>pas(900));await touche(3);await p.waitForTimeout(400);await photo(p,'prenom');
 /* répondre Absent puis Présent */
 await p.evaluate(()=>{PF.repondre('absent');pas(600)});e=await etat(p);dit('absent',e.n===14&&!e.toi,JSON.stringify(e));
 await p.evaluate(()=>{PF.repondre('present');pas(600)});e=await etat(p);dit('de nouveau présent',e.n===15&&e.toi===1,JSON.stringify(e));
 for(const[id,n,t]of[['veille',15,1],['ouvert',14,0],['jour',15,1],['dehors',14,0]]){await p.evaluate(i=>{PF.etat(i);pas(600)},id);e=await etat(p);dit(id,e.n===n&&e.toi===t,JSON.stringify(e))}
 await p.close();p=await ouvre('trop');await p.evaluate(()=>{pas(600);PF.repondre('present');pas(600)});e=await etat(p);dit('liste d’attente',e.file===4&&e.moi==='file',JSON.stringify(e)+await p.locator('.attente').innerText());await photo(p,'attente');
 await p.close();p=await ouvre('grand');await p.evaluate(()=>{pas(300);PF.repondre('present');pas(900)});await photo(p,'grand');
 await p.close();p=await ouvre('ouvert');await p.evaluate(()=>pas(900));await photo(p,'ouvert');
 /* toutes les situations tournent, dans l'ordre et sans erreur */
 for(const id of await p.evaluate(()=>PF.tous.map(e=>e.id))){await p.evaluate(i=>{PF.etat(i,1);pas(500);C.draw()},id)}
 dit('erreurs',!err.length,err.join(' | '));await b.close();process.exit(ko?1:0)})().catch(e=>{console.log(e);process.exit(1)});
