/* Envoyer une notification (21) : le message, à qui, on relit, on envoie. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={};
const s=(n,m)=>`${n} ${m}${n>1?'s':''}`,ini=n=>{const m=n.split(' ');return m[0][0]+m[m.length-1].split('-')[0][0]};
const plat=t=>t.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase(),h=t=>t.replace(/[&<>]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;'}[c]));
const GENS=[['Adam Keller'],['Driss Amrani'],['Franck Morel',1],['Hugo Lefort'],['Karim Benali',1],['Lucas Perrin'],['Maximilien de la Roche-Vauvert'],['Théo Marchand'],['Yanis Costa']];
const MAX={titre:80,texte:300};
const tous=()=>GENS.map(g=>g[0]),admins=()=>GENS.filter(g=>g[1]).map(g=>g[0]),memes=L=>L.length===E.q.length&&L.every(x=>E.q.includes(x));
/* la place qui reste ne s'affiche que quand elle manque */
const place=k=>{const r=MAX[k]-E[k].length;return r<0?`${s(-r,'lettre')} en trop`:r<=20?`Encore ${s(r,'lettre')}`:''};
const zone=(id,nom)=>`<div class="champ" data-c="${id}"><label for="c-${id}"><span>${nom}</span></label><div class="z"><textarea id="c-${id}" rows="4" autocapitalize="sentences">${h(E.texte)}</textarea></div></div>`;
const gens=()=>{const L=GENS.filter(g=>plat(g[0]).includes(plat(E.r)));return L.length?L.map(([g,a])=>`<li><button class="coche" role="checkbox" data-f="qui" data-v="${g}" aria-checked="${E.q.includes(g)}" type="button">${PHOTO(g,ini(g))}<span>${g}${a?'<small>Admin</small>':''}</span><i>${ico('check')}</i></button></li>`).join(''):'<li class="ligne"><span>Aucune personne trouvée.</span></li>'};
const choix=()=>[['tous','Tout le monde',memes(tous())],['admins','Admins',memes(admins())],['aucun','Aucun',0]].map(([k,n,p])=>`<button class="noir" data-f="groupe" data-v="${k}" aria-pressed="${!!p}"${k==='aucun'&&!E.q.length?' disabled':''} type="button">${n}</button>`).join('');
const mot=()=>E.q.length?`Envoyer à ${s(E.q.length,'personne')}`:'Envoyer';
const page=()=>({titre:'Notification',retour:()=>E.titre.trim()||E.texte.trim()?PF.question('Quitter sans envoyer&nbsp;?','Le message que tu as écrit sera perdu.','Quitter',()=>{E.titre=E.texte='';E.q=[];PF.redessine();PF.toast('Revient en arrière, comme aujourd’hui.')},'Rester'):PF.toast('Revient en arrière, comme aujourd’hui.'),
 corps:PF.bulle('Message',`<div class="dans no-champs"><div>${PF.champ({id:'titre',nom:'Titre',valeur:E.titre.replace(/"/g,'&quot;'),remplir:'off'})}<span class="no-n" data-n="titre">${place('titre')}</span></div><div>${zone('texte','Message')}<span class="no-n" data-n="texte">${place('texte')}</span></div></div>`)
 +(GENS.length?`<section class="bloc bu" aria-label="Destinataires"><div class="tete"><h3>Destinataires</h3><span data-q>${E.q.length} sur ${GENS.length}</span></div><div class="no-c">${choix()}</div><p class="faute no-f" role="alert"></p><div class="dans no-r">${PF.champ({id:'r',nom:'Rechercher',valeur:E.r,remplir:'off'})}</div><ul class="lignes gens">${gens()}</ul></section>`:'')
 +'<p class="no-note">Chacun la retrouve dans son historique. Le téléphone ne sonne que chez ceux qui ont activé les notifications.</p>',
 bas:`<button class="rouge" data-f="envoie" type="button">${mot()}</button>`});
const maj=()=>{$('.no-c',stage()).innerHTML=choix();$('[data-q]',stage()).textContent=`${E.q.length} sur ${GENS.length}`;$('.rep .rouge',stage()).textContent=mot();if(E.q.length)$('.no-f',stage()).textContent='';$$('.gens .coche',stage()).forEach(b=>b.setAttribute('aria-checked',E.q.includes(b.dataset.v)))};
PF.geste('groupe',b=>{E.q={tous,admins,aucun:()=>[]}[b.dataset.v]();maj()});
PF.geste('qui',b=>{const g=b.dataset.v;E.q=E.q.includes(g)?E.q.filter(x=>x!==g):[...E.q,g];maj()});
addEventListener('input',e=>{const c=e.target.closest&&e.target.closest('.champ');if(!c||!stage().contains(c))return;const k=c.dataset.c;if(k==='r'){E.r=e.target.value;$('.gens',stage()).innerHTML=gens();return}if(!(k in MAX))return;E[k]=e.target.value;$(`[data-n=${k}]`,stage()).textContent=place(k);PF.faute(k,'')});
PF.geste('envoie',()=>{const t=PF.net(E.titre),x=E.texte.trim(),q=$('.no-f',stage()),f=(v,k,m)=>!v?m:E[k].length>MAX[k]?`${MAX[k]} lettres au plus.`:'';
 const a=f(t,'titre','Écris un titre.'),b=f(x,'texte','Écris un message.');q.textContent=E.q.length?'':'Choisis au moins une personne.';if(!E.q.length&&!a&&!b)q.scrollIntoView({block:'center'});PF.faute('texte',b);PF.faute('titre',a);if(a||b||!E.q.length)return;
 const n=E.q.length;PF.question(`Envoyer à ${s(n,'personne')}&nbsp;?`,`</p><div class="no-vu"><b>${h(t)}</b><p>${h(x).replace(/\n/g,'<br>')}</p></div><p>${n===GENS.length?'Tout le monde':E.q.map(g=>g.split(' ')[0]).join(', ')}`,'Envoyer',()=>{const muets=n>2?2:0;E.titre=E.texte='';E.q=[];PF.redessine();$('.fc',stage()).scrollTop=0;PF.toast(muets?`Envoyé à ${s(n-muets,'personne')}. ${muets} personnes n’ont pas activé les notifications : elles liront le message dans l’appli.`:`Envoyé à ${s(n,'personne')}.`)})});
const S=(groupe,id,nom,avant,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran:page,dit,debut(){E={titre:'',texte:'',q:[],r:'',...plus}}});
const T='Repas du club',X='Rendez-vous samedi à 19h au club-house. Dis-nous si tu viens.';
S('Écrire','vide','Rien d’écrit','notifier',{},['Le bouton pour envoyer reste toujours visible en bas.','S’il manque quelque chose, c’est écrit à l’endroit concerné.']);
S('Écrire','rempli','Prêt à envoyer','notifier-rempli',{titre:T,texte:X,q:tous()},['Le bouton dit à combien de personnes le message part.','Avant l’envoi, tu relis le message tel qu’il sera reçu.']);
S('Écrire','quelques-uns','Quelques personnes','notifier-question',{titre:T,texte:X,q:['Hugo Lefort','Karim Benali']},['La photo et le mot « Admin » aident à choisir les bonnes personnes.']);
S('Écrire','trop-long','Titre trop long','notifier-rempli',{titre:'Repas du club samedi soir : viens avec ta famille, tes amis et un dessert à partager',texte:X,q:tous()},['La place qui reste ne s’affiche que quand elle manque.']);
})();
