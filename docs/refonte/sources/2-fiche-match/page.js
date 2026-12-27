/* page.js : la page autour du téléphone. Choisir une situation, comparer avec l'appli d'aujourd'hui, revoir l'ouverture */
(function(){
const {$,$$,ico}=PF;let K=null,film=0;
const jolie=t=>t.replace(/'/g,'’').replace(/« /g,'«\u00a0').replace(/ »/g,'\u00a0»').replace(/ ([:;!?])/g,'\u00a0$1');
function notes(){
 const o=PF.fiche.onglet;$('#notes').innerHTML=`<h2>${K.nom}</h2>${K.dit.map(p=>`<p>${jolie(p)}</p>`).join('')}`;
 $('#outils').innerHTML=o==='effectif'?K.outils.map(([k,t])=>`<button type="button" data-g="${k}">${t}</button>`).join(''):'';
 const a=K.avant;$('#av').hidden=!a;if(!a)avant(false)}
function avant(v){const n=$('#avant');n.hidden=!v;if(v)n.dataset.q=K.avant;$$('#av button').forEach(b=>b.setAttribute('aria-pressed',(b.dataset.v==='1')===!!v));$('.vie.g').disabled=!!v}
function va(id){
 K=PF.EtatDe(id)||PF.tous[0];film++;avant(false);PF.fiche.cas(K);$('#sel').value=K.id;$$('.liste button').forEach(b=>b.setAttribute('aria-current',b.dataset.id===K.id));notes();
 try{history.replaceState(null,'','#'+K.id)}catch(_){}}
/* l'ouverture depuis l'accueil : on y retourne, on regarde un instant, puis on rouvre la fiche */
function revoir(){
 if(PF.fiche.occupe)return;const n=++film,o=PF.fiche.la?PF.fiche.onglet:K.fi.ouvre,ouvre=()=>{if(n===film&&!PF.fiche.la)PF.fiche.ouvrir(o)};
 if(!PF.fiche.la){ouvre();return}PF.fiche.fermer();setTimeout(ouvre,PF.still?900:2100)}
PF.start=()=>{
 const G=PF.groupes.map((g,i)=>[g,PF.list.filter(e=>e.g===i)]);
 $('.liste').innerHTML=G.map(([g,l])=>`<h2>${g}</h2>${l.map(e=>`<button type="button" data-id="${e.id}">${e.nom}</button>`).join('')}`).join('');
 $('#sel').innerHTML=G.map(([g,l])=>`<optgroup label="${g}">${l.map(e=>`<option value="${e.id}">${e.nom}</option>`).join('')}</optgroup>`).join('');
 $('.liste').addEventListener('click',e=>{const b=e.target.closest('button');if(b)va(b.dataset.id)});$('#sel').addEventListener('change',e=>va(e.target.value));
 $$('.pas').forEach(b=>{b.innerHTML=ico(+b.dataset.p>0?'suiv':'prec');b.addEventListener('click',()=>{const L=PF.list,i=L.indexOf(K);va(L[(i+ +b.dataset.p+L.length)%L.length].id)})});
 $$('.vie').forEach(b=>{b.innerHTML=`${ico('play')}<span>Voir l’ouverture depuis l’accueil</span>`;b.setAttribute('aria-label','Voir l’ouverture depuis l’accueil');b.addEventListener('click',()=>{avant(false);revoir()})});
 $('#outils').addEventListener('click',e=>{const b=e.target.closest('[data-g]');if(b)avant(false);if(b&&!PF.fiche.geste(b.dataset.g))PF.toast('Tous les joueurs ont déjà répondu.')});
 $('#av').addEventListener('click',e=>{const b=e.target.closest('button');if(b)avant(b.dataset.v==='1')});
 PF.fiche.change=notes;
 if(PF.still){const b=$('#bouger');b.hidden=false;b.querySelector('button').addEventListener('click',()=>{PF.still=false;document.documentElement.classList.remove('calme');b.hidden=true;va(K.id)})}
 PF.brancher($('#stage'),()=>va((location.hash||'').slice(1)))};
})();
