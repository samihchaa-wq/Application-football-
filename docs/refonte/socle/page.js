/* page.js : autour du téléphone. Choisir une situation, comparer avec l'appli d'aujourd'hui, essayer ce que d'autres feraient.
   PF.situation({ id, groupe, nom, avant, dit:[…], essais:[['geste','Texte du bouton'],…], debut(){…}, ecran }) */
(function(){
const {$,$$,ico}=PF;let K=null;
/* la typographie française du texte à côté : apostrophes, espaces avant « : ; ! ? » */
const jolie=t=>t.replace(/'/g,'’').replace(/« /g,'«\u00a0').replace(/ »/g,'\u00a0»').replace(/ ([:;!?])/g,'\u00a0$1');
function avant(v){const n=$('#avant');n.hidden=!v;if(v){n.dataset.q=K.avant;n.classList.toggle('sans-menu',$('.nav',$('#stage')).hidden);$('div',n).scrollTop=0}$$('#av button').forEach(b=>b.setAttribute('aria-pressed',(b.dataset.v==='1')===!!v))}
function va(id){
 K=PF.liste.find(s=>s.id===id)||PF.liste[0];$('#sel').value=K.id;$$('.liste button').forEach(b=>b.setAttribute('aria-current',b.dataset.id===K.id));
 PF.monte();if(K.debut)K.debut();PF.page(K.ecran);avant(false);$('#av').hidden=!K.avant;
 $('#notes').innerHTML=`<h2>${jolie(K.nom)}</h2>${(K.dit||[]).map(p=>`<p>${jolie(p)}</p>`).join('')}`;
 $('#outils').innerHTML=(K.essais||[]).map(([f,t])=>`<button type="button" data-g="${f}">${jolie(t)}</button>`).join('');
 try{history.replaceState(null,'','#'+K.id)}catch(_){}}
PF.va=va;PF.courante=()=>K;
PF.start=()=>{
 const G=[...new Set(PF.liste.map(s=>s.groupe))].map(g=>[g,PF.liste.filter(s=>s.groupe===g)]);
 $('.liste').innerHTML=G.map(([g,l])=>`<h2>${g}</h2>${l.map(e=>`<button type="button" data-id="${e.id}">${e.nom}</button>`).join('')}`).join('');
 $('#sel').innerHTML=G.map(([g,l])=>`<optgroup label="${g}">${l.map(e=>`<option value="${e.id}">${e.nom}</option>`).join('')}</optgroup>`).join('');
 $('.liste').addEventListener('click',e=>{const b=e.target.closest('button');if(b)va(b.dataset.id)});$('#sel').addEventListener('change',e=>va(e.target.value));
 $$('.pas').forEach(b=>{b.innerHTML=ico(+b.dataset.p>0?'suiv':'prec');b.addEventListener('click',()=>{const L=PF.liste,i=L.indexOf(K);va(L[(i+ +b.dataset.p+L.length)%L.length].id)})});
 $('#outils').addEventListener('click',e=>{const b=e.target.closest('[data-g]');if(b){avant(false);PF.gestes[b.dataset.g](b)}});
 $('#av').addEventListener('click',e=>{const b=e.target.closest('button');if(b)avant(b.dataset.v==='1')});
 if(PF.still){const b=$('#bouger');b.hidden=false;$('button',b).addEventListener('click',()=>{PF.still=false;document.documentElement.classList.remove('calme');b.hidden=true})}
 let w=innerWidth;addEventListener('resize',()=>{if(innerWidth!==w){w=innerWidth;PF.recadre()}});
 const go=()=>va((location.hash||'').slice(1));document.fonts&&document.fonts.ready?Promise.race([document.fonts.load('18px "Sofia Sans Condensed"'),new Promise(r=>setTimeout(r,1200))]).then(go,go):go()};
})();
