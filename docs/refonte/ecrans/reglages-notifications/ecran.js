/* Les réglages des notifications (22), ouverts depuis Paramètres. */
(function(){
const {ico,$}=PF,stage=()=>$('#stage');
let E={};
const CHOIX=[['prono','Rappel pronostic'],['vote','Vote de l’Homme du match'],['compo','Composition en ligne'],['badge','Badge débloqué'],['dispo','Changement de disponibilité d’un joueur','Seulement pour les admins']];
const inter=(f,v,nom,dit,oui,non)=>`<li data-cle="${v}"><button class="gard" role="switch" data-f="${f}" data-v="${v}" aria-checked="${!!oui}"${non?' disabled':''} type="button"><span>${nom}${dit?`<small>${dit}</small>`:''}</span><i></i></button></li>`;
const page=()=>{const off=!E.recoit||E.indispo;return{titre:'Notifications',retour:1,corps:
 (E.pause?PF.bulle('Notifications du club',`<div class="dans rn-d"><p>Elles sont en pause. Rien n’est envoyé ni gardé dans l’historique : les membres ne retrouveront pas ces messages après.</p><button class="rouge" data-f="reprend" type="button">Réactiver les notifications du club</button></div>`,'or'):'')
 +PF.bulle('Sur cet appareil',`<ul class="lignes">${inter('appareil','appareil','Recevoir les notifications',E.indispo?'Indisponibles sur cet appareil':E.recoit?'':'Rien ne sonne ici. Tu retrouves tout dans l’historique.',E.recoit&&!E.indispo,E.indispo)}</ul>${E.faute?`<p class="faute rn-f" role="alert">${E.faute}</p>`:''}`)
 +PF.bulle('Toujours envoyées',`<ul class="lignes rn-n">${[['calendar_month','Ouverture des disponibilités'],['groupe','Passage en convoqué ou en liste d’attente'],['horaire','Match annulé, reporté ou modifié']].map(([i,n])=>PF.ligne({ico:i,nom:n})).join('')}</ul>`)
 +PF.bulle('À ton choix',`${off?'<div class="dans rn-t"><p>Coupées sur cet appareil. Tes choix sont gardés.</p></div>':''}<ul class="lignes">${CHOIX.filter(([k])=>E.la.includes(k)).map(([k,n,d])=>inter('choix',k,n,d,E.c[k]&&!off,off)).join('')}</ul>`)
 +`<section class="bloc bu rn-e" aria-label="Envoyer">${E.admin?`<ul class="lignes">${PF.ligne({ico:'annonce',nom:'Envoyer une notification',f:'ailleurs',v:'l’envoi d’une notification'})}</ul>`:''}<div class="dans"><button class="noir" data-f="essai" type="button"${off?' disabled':''}>M’envoyer un test</button></div></section>`}};
PF.geste('choix',b=>{const k=b.dataset.v;E.c[k]=!E.c[k];b.setAttribute('aria-checked',E.c[k])});
PF.geste('appareil',b=>{E.faute='';if(E.bloque&&!E.recoit){b.setAttribute('aria-checked',true);setTimeout(()=>{E.faute='Notifications bloquées sur ce téléphone : autorise-les dans ses réglages, puis réessaie.';PF.redessine()},500);return}
 E.recoit=!E.recoit;PF.redessine();PF.toast(E.recoit?'Notifications activées sur cet appareil.':'Notifications désactivées sur cet appareil.')});
PF.geste('essai',()=>PF.toast(E.pause?'Les notifications du club sont en pause : rien n’a été envoyé.':'Test envoyé. Regarde tes notifications.'));
PF.geste('reprend',()=>{E.pause=0;PF.redessine();PF.toast('Notifications du club réactivées.')});
const J=['prono','vote','compo','badge'],A=[...J,'dispo'];
const S=(groupe,id,nom,avant,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran:page,dit,debut(){E={recoit:1,la:J,c:{prono:1,vote:1,compo:1,badge:1,dispo:1},faute:'',...plus}}});
S('Un joueur','joueur','Notifications activées','notifs-joueur',{},['Un vrai interrupteur remplace la petite cloche : on voit tout de suite ce qui est allumé.','Ce qui part toujours est séparé de ce que tu choisis.']);
S('Un joueur','coupees','Coupées sur cet appareil','notifs-coupees',{recoit:0},['On dit pourquoi les choix sont éteints, et qu’ils sont gardés.']);
S('Un joueur','bloquees','Bloquées par le téléphone','notifs-coupees',{recoit:0,bloque:1},['Touche l’interrupteur : l’explication reste écrite dessous, au lieu de passer en bas.']);
S('Un joueur','indisponibles','Appareil sans notifications','notifs-coupees',{indispo:1},[]);
S('Un joueur','moins','Pronostics et badges coupés par le club','notifs-joueur',{la:['vote','compo']},['Ce que le club n’utilise pas disparaît, comme aujourd’hui.']);
S('Un admin','admin','Admin','notifs-admin',{admin:1,la:A},['L’envoi d’une notification s’ouvre d’ici.']);
S('Un admin','pause','Club en pause','notifs-pause',{admin:1,la:A,pause:1},['La pause passe tout en haut, en or : c’est la première chose à régler.']);
})();
