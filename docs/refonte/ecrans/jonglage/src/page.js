/* page.js : ce qu'on choisit autour du téléphone. Seul ou à deux, le niveau de chacun, et la vue de près.
   Rien de tout ça n'est dans l'appli : là-bas, le niveau suit tout seul le nombre de jours où le joueur a ouvert l'appli. */
(function(){
const {$,$$,terrain:P,niveaux:NIV}=PF;
const X=PF.choix={n:1,niv:[0,0],pres:0};
const NOM={pied:'pied',tete:'tête',cuisse:'cuisse',epaule:'épaule',talon:'talon',tour:'tour du monde',nuque:'contrôle de la nuque',pose:'posé sur le pied'},ORD=['','1ʳᵉ','2ᵉ','3ᵉ','4ᵉ','5ᵉ'];

/* --- le terrain suit le choix ------------------------------------------- */
const {scene,creer,vue,touche,ramasse}=P;
/* ici, la réponse Présent ou Absent ne change pas le nombre de joueurs : c'est « Seul » ou « À deux » qui le fixe */
P.venir=P.partir=()=>{};P.scene=function(m,o){scene.call(this,m,Object.assign({},o,{plus:0}))};
/* les deux joueurs restent les mêmes d'un essai à l'autre */
P.creer=function(x,y,o){const i=this.k=this.nous().length;return creer.call(this,x,y,Object.assign({niv:X.niv[i]||0,toi:!i},o))};
/* de près : la vue s'approche de sa place, sans le suivre quand il va chercher le ballon */
P.vue=function(){
  const c=this,v=vue.call(c),j=X.pres&&X.n<2&&c.mode==='cercle'&&c.nous()[0];if(!j||!j.p)return v;
  const[x,y]=c.xy(j.p),z=c.zone;return Object.assign(v,{x,z:y,pxm:v.pxm*2.3,cy:z.y+z.h*.70})};
/* ce qu'il est en train de faire, écrit en toutes lettres */
const dire=t=>{const p=$('.vif');if(p.textContent!==t)p.textContent=t},qui=(c,j)=>X.n<2?'':c.nous().indexOf(j)?'En bas, ':'En haut, ';
P.touche=function(j){
  const c=this,b=c.b,n=b.e.n;touche.call(c,j);
  if(X.n<2)return dire(NOM[n][0].toUpperCase()+NOM[n].slice(1)+(b.m==='perdu'?', le ballon tombe':''));
  dire(`${qui(c,j)}${ORD[j.nt]} touche : ${NOM[n]}${b.m==='air'&&b.vers!==j?', il renvoie':''}`)};
P.ramasse=function(j){ramasse.call(this,j);dire(j.niv<2?'Il ramasse le ballon':'Il remonte le ballon du pied')};

/* un niveau choisi se voit tout de suite : celui qui a le ballon finit sa touche, puis le renvoie ou le perd */
function niveaux(){
  const c=PF.current();if(!c)return;let change=0;c.nous().forEach((j,i)=>{if(j.niv!==X.niv[i]){j.niv=X.niv[i];change=1}});if(!change)return;
  const b=c.b,j=b.chez||b.vers;if(j&&j.suite)j.suite=[];if(b.m==='tenu')b.e.tf=Math.min(b.e.tf,c.t+.12)}
/* de près, la date peinte et les boutons s'effacent : il ne reste que le joueur et son ballon */
function vues(){const c=PF.current(),p=X.pres&&X.n<2;if(!c)return;$('#stage').classList.toggle('pres',!!p);if(p){c.txt.n=['','',''];c.trouT=0}else PF.textes()}
PF.pose=()=>{niveaux();vues()};

/* --- les boutons --------------------------------------------------------- */
const jours=v=>v?NIV[v].j+' jours':'Départ';
function montre(){
  $$('[data-n]').forEach(b=>b.setAttribute('aria-pressed',+b.dataset.n===X.n));$('.choix').classList.toggle('deux',X.n>1);
  $$('.niv').forEach((l,i)=>{l.hidden=i>=X.n;$$('button',l).forEach((b,v)=>b.setAttribute('aria-pressed',v===X.niv[i]))});
  $('.niv .qui').textContent=X.n>1?'En haut':'Niveau';$('.niv .seg').setAttribute('aria-label',X.n>1?'Niveau du joueur du haut':'Niveau du joueur');
  const l=$('.loupe');l.hidden=X.n>1;l.setAttribute('aria-pressed',!!X.pres);
  const ici=X.niv.slice(0,X.n);$$('.regle ol').forEach((o,i)=>$$('li',o).forEach((l,v)=>l.classList.toggle('ici',i===X.n-1&&ici.includes(v))))}
const cle=()=>'#'+(X.n>1?'deux':'seul')+X.niv.slice(0,X.n).map(v=>'-'+NIV[v].j).join('')+(X.pres&&X.n<2?'-pres':'');
function change(nb){
  montre();try{history.replaceState(null,'',cle())}catch(_){}
  if(!PF.current()){PF.monter(PF.id());return}
  if(nb)PF.etat(PF.id(),1);PF.pose();if(PF.still)PF.settle()}
PF.id=()=>X.n>1?'deux':'seul';
/* l'adresse de la page peut porter un choix : #seul-50, #deux-100-10 */
function lire(){
  const m=(location.hash||'').slice(1).split('-');if(m[0]!=='seul'&&m[0]!=='deux')return;X.n=m[0]==='deux'?2:1;
  for(let i=0;i<X.n;i++){const v=NIV.findIndex(q=>q.j===+m[i+1]);if(v>=0)X.niv[i]=v}X.pres=m.includes('pres')?1:0}

PF.page=()=>{
  $$('.niv .seg').forEach(s=>s.innerHTML=NIV.map((q,v)=>`<button type="button" data-v="${v}" aria-label="${jours(v)}">${v?q.j+' <span class="l">jours</span><span class="c">j</span>':'Départ'}</button>`).join(''));
  lire();montre();
  $('.choix').addEventListener('click',e=>{
    const b=e.target.closest('button');if(!b)return;
    if(b.dataset.n){const n=+b.dataset.n;if(n===X.n)return;X.n=n;X.pres=0;change(1)}
    else if(b.dataset.v){X.niv[+b.closest('.niv').dataset.j]=+b.dataset.v;change()}
    else{X.pres=X.pres?0:1;change()}});
  addEventListener('hashchange',()=>{const n=X.n;lire();change(n!==X.n)})};
})();
