/* pont.js : ajouté à chaque maquette quand elle est dans l'appli entière (faire.py).
   Une maquette seule écrit « Ouvre le calendrier, comme aujourd'hui. ». Ici, on demande à la coque (index.html) d'ouvrir vraiment l'écran. */
(function(){
const {$,$$}=PF,dit=m=>parent.postMessage(Object.assign({pf:1},m),'*');let bouton='',rendez='';
const d_=b=>b.dataset;
/* ce que l'appli ouvre en dehors d'elle : le petit message reste */
const DEHORS=/paiement|messagerie|Plans|Google Maps|Waze|e-mail|partage|Outlook|tableur|Stripe|facture|recettes|double authentification|image|boîte mail|page d’abonnement|l’adresse/;
const mot=PF.toast;
PF.toast=m=>{const t=String(m).replace(/&nbsp;|\u00a0/g,' ');
 if(/^(Ouvre |Revient|Retour au|Referme)|s’ouvre, comme/.test(t)&&!DEHORS.test(t)){dit({ouvre:t,bouton});return}
 if(/^(Présent|Absent) enregistré/.test(t)&&(PF.fiche||rendez==='5'))dit({rep:t[0]==='P'?'present':'absent'});
 mot(m)};
/* l'avatar choisi dans Profil part jongler sur l'accueil */
PF.avatarGarde=a=>dit({avatar:a});
addEventListener('click',e=>{
 const b=e.target.closest&&e.target.closest('#stage button');if(!b)return;bouton=b.textContent.trim();
 if(/^(present|absent)$/.test(d_(b).f))rendez=d_(b).v||'';
 const non=()=>{e.stopImmediatePropagation();e.preventDefault()},d=b.dataset;
 /* le menu du bas */
 if(b.closest('.nav')){const k=d.tab||d.v;if(/^(accueil|calendrier|stats)$/.test(k)&&!$('.nav [data-f=rub]')){non();dit({menu:k})}return}
 /* la fiche du match : son retour quitte l'écran ; Live et Prono ont leur page */
 if(PF.fiche){
  if(d.f==='retour'&&!(PF.rendu&&PF.rendu.page()&&PF.EtatDe($('#sel').value).fi.m)){non();dit({ouvre:'Revient'});return}
  if(d.o&&PF.ailleurs&&PF.ailleurs.includes(d.o)){non();dit({onglet:d.o});return}}
 if(d.f==='partie'&&PF.pronos&&d.v!=='prono'){non();dit({ouvre:'Ouvre les stats '+d.v});return}
 if(d.rep)dit({rep:d.rep});
},true);
/* opt : {onglet, rep, avatar, live} */
function prepare(id,o){
 PF.rep=o.rep;
 if(o.avatar){PF.mien=o.avatar;if(window.TOI)Object.assign(TOI,o.avatar)}
 const e=PF.fiche&&(PF.tous||PF.list).find(x=>x.id===id);if(!e)return;
 if(o.onglet)e.fi.ouvre=o.onglet;if(o.rep&&e.rep!==undefined)e.rep=o.rep;
 if(o.live&&!e.fi.onglets.includes('live'))e.fi.onglets=['info','effectif','compo','live']}
addEventListener('message',e=>{const m=e.data;if(!m||!m.pfva)return;const s=$('#sel'),o=m.opt||{};
 if(m.pfva==='.'){if(o.onglet&&PF.fiche)PF.fiche.montre(o.onglet);if(o.avatar&&window.TOI)Object.assign(TOI,o.avatar);if(o.rep&&!PF.fiche&&PF.repondre)PF.repondre(o.rep);return}
 prepare(m.pfva,o);s.value=m.pfva;s.dispatchEvent(new Event('change'))});
let o={};try{o=JSON.parse(window.name||'{}')}catch(_){}
PF.mien=o.avatar;prepare((location.hash||'').slice(1),o);
addEventListener('load',()=>dit({pret:1}));
})();
