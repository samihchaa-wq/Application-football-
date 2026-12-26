/* Abonnement et factures (19) : où on en est, ce qui va se passer et quand, les factures, le contrat, l'espace photos, les données du club. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={};
const PRIX='79&nbsp;€',MAIL='contact@petitfilet.fr';
/* état : titre, couleur, une phrase, ce qui va se passer, 1 = on peut payer */
const ETAT={
 essai:['Essai gratuit','','Encore 27 jours.',[['10 janvier 2027','Un rappel par e-mail.'],['20 janvier 2027','Fin de l’essai. Si tu as déjà payé, l’abonnement dure 12 mois à partir de ce jour.'],['27 janvier 2027','Sans paiement, l’accès du club est suspendu. Les données sont conservées.']],1],
 bientot:['Essai gratuit','or','Encore 5 jours. Pour continuer après l’essai, règle l’abonnement du club.',[['29 décembre 2026','Fin de l’essai. Si tu as déjà payé, l’abonnement dure 12 mois à partir de ce jour.'],['5 janvier 2027','Sans paiement, l’accès du club est suspendu. Les données sont conservées.']],1],
 fini:['Essai gratuit terminé','or','Règle l’abonnement du club pour garder l’accès.',[['27 décembre 2026','Sans paiement, l’accès du club est suspendu. Les données sont conservées.']],1],
 actif:['Abonnement actif','vert','Payé jusqu’au 20 juillet 2027.',[]],
 renouvelle:['Abonnement actif','or','Payé jusqu’au 12 janvier 2027. Pense à le renouveler.',[['12 janvier 2027','Fin de l’année payée.'],['19 janvier 2027','Sans paiement, l’accès du club est suspendu. Les données sont conservées.']],1],
 termine:['Abonnement terminé','or','Il était payé jusqu’au 20 décembre 2026. Règle une nouvelle année pour garder l’accès.',[['27 décembre 2026','Sans paiement, l’accès du club est suspendu. Les données sont conservées.']],1],
 attente:['Paiement en attente','or','Un paiement reste à régulariser.',[['30 décembre 2026','Sans paiement, l’accès du club est suspendu. Les données sont conservées.']],1],
 cours:['Paiement reçu','vert','L’abonnement du club s’active tout seul.',[]],
 arrete:['Abonnement arrêté','','Pour le reprendre, écris-nous.',[]]};
const abo=()=>{const[t,c,dit,suite,payer]=ETAT[E.a];return PF.bulle('Abonnement',`<div class="dans ab-t"><h2>${t}</h2><p>${dit}</p><p class="ab-prix"><b>${PRIX}</b>par an</p><p>Le même prix, quel que soit le nombre de joueurs.</p>${suite.length?`<ul class="ab-q">${suite.map(([d,x])=>`<li>${d}<small>${x}</small></li>`).join('')}</ul>`:''}${payer?`<button class="rouge" data-f="paie" type="button">Payer ${PRIX} par carte</button>`:''}</div>${payer||E.a==='arrete'?`<ul class="lignes">${PF.ligne({ico:'mail',nom:payer?'Payer par virement ou par chèque':'Nous écrire',dit:MAIL,f:'ailleurs',v:'ta messagerie'})}</ul>`:''}`,c)};
const facture=(nom,prix,dit,mot)=>`<li><button class="ligne" data-f="telecharge" data-v="${mot}" type="button"><span>${nom}<small>${dit}</small></span><b>${prix}</b>${ico('telecharger')}</button></li>`;
const factures=()=>PF.bulle('Factures',(E.adresse?`<div class="dans"><p>Ton paiement est enregistré. Il manque l’adresse postale du club pour créer la facture.</p><button class="noir" data-f="ailleurs" data-v="les coordonnées du club" type="button">Ajouter l’adresse</button></div>`:'')
 +(E.fac?`<ul class="lignes">${E.avoir?facture('Avoir A-2026-0002',PRIX,'Remboursement du 2 septembre 2026, facture F-2026-0012','L’avoir'):''}${facture('Facture F-2026-0012',PRIX,E.a==='renouvelle'?'Du 13 janvier 2026 au 12 janvier 2027':E.a==='termine'?'Du 21 décembre 2025 au 20 décembre 2026':'Du 20 juillet 2026 au 19 juillet 2027','La facture')}</ul>`:E.adresse?'':'<div class="dans"><p>Aucune facture pour l’instant. Elle arrive ici après chaque paiement.</p></div>'));
const lire=`<ul class="lignes">${PF.ligne({nom:'Lire les conditions d’abonnement',f:'ailleurs',v:'les conditions d’abonnement'})}${PF.ligne({nom:'Lire l’accord sur les données',f:'ailleurs',v:'l’accord sur les données'})}</ul>`;
const contrat=()=>E.contrat?PF.bulle('Contrat',`<div class="dans"><p>Tu as accepté la version du 13 décembre 2026 pour le club.</p></div>${lire}`)
 :PF.bulle('Contrat à accepter',`<div class="dans"><p>${E.vieux?'Les conditions ont changé depuis ton acceptation, version du 2 septembre 2026.':'Personne n’a encore accepté les conditions d’abonnement pour ce club.'}</p></div>${lire}<div class="dans"><button class="coche" role="checkbox" data-f="accord" aria-checked="${!!E.ok}" type="button"><i>${ico('check')}</i><span>J’agis au nom du club et j’accepte pour lui les conditions d’abonnement et l’accord sur les données.</span></button><p class="faute" id="f-accord"></p><button class="${ETAT[E.a][4]?'noir':'rouge'}" data-f="accepte" type="button">Accepter</button></div>`,'or');
const photos=()=>PF.bulle('Espace photos',`<div class="dans"><span class="ab-j${E.mo>=180?' plein':''}" aria-hidden="true"><i style="width:${E.mo/2}%"></i></span><p>${E.mo} Mo utilisés sur 200 Mo.${E.mo>=180?' C’est presque plein : au-delà, les nouvelles photos seront refusées.':''}</p></div>`,E.mo>=180?'or':'');
const donnees=()=>PF.bulle('Données du club',`<ul class="lignes">${PF.ligne({ico:'telecharger',nom:'Télécharger les données du club',f:'telecharge',v:'Le fichier'}).replace(/<svg class="ico va"[^]*?<\/svg>/,'')}</ul><div class="dans"><p>L’abonnement ne se renouvelle pas tout seul. Pour l’arrêter, il suffit de ne pas repayer.</p><p>Pour supprimer le club et toutes ses données, écris-nous. Nous répondons sous un mois.</p><button class="noir" data-f="ailleurs" data-v="un e-mail à ${MAIL}" type="button">Demander la suppression du club</button></div>`);
const msg=()=>!E.msg?'':`<section class="bloc bu ${E.msg==='annule'?'':'vert'}" data-cle="msg"><div class="ab-msg" role="status">${ico(E.msg==='annule'?'info':'valide')}<p>${{merci:'Merci&nbsp;! Ton paiement est reçu.',encours:'Merci&nbsp;! Paiement reçu. L’abonnement se met à jour dans quelques instants.',annule:'Paiement annulé&nbsp;: rien n’a été débité.'}[E.msg]}</p>${E.msg==='encours'?`<button class="act" data-f="relit" aria-label="Actualiser" type="button">${ico('recharger')}</button>`:''}</div></section>`;
const page=()=>E.panne?{titre:'Abonnement',retour:1,centre:1,corps:`<section class="bloc seule">${ico('erreur')}<h2 class="cx-t">Impossible de charger l’abonnement</h2><p>Vérifie ta connexion, puis réessaie.</p><div class="choix un"><button class="rouge" data-f="relit" type="button">Réessayer</button></div></section>`}
 :{titre:'Abonnement',retour:1,corps:msg()+abo()+(E.contrat?'':contrat())+factures()+(E.contrat?contrat():'')+photos()+donnees()};
PF.geste('relit',()=>{E.panne=0;if(E.msg){E.msg='merci';E.a='actif';E.fac=1}PF.redessine()});
PF.geste('paie',()=>PF.toast('Ouvre la page de paiement sécurisée, comme aujourd’hui.'));
PF.geste('telecharge',b=>PF.toast(`${b.dataset.v} se télécharge, comme aujourd’hui.`));
PF.geste('accord',b=>{E.ok=!E.ok;b.setAttribute('aria-checked',E.ok);$('#f-accord').textContent=''});
PF.geste('accepte',()=>{if(!E.ok){$('#f-accord').textContent='Coche la case pour accepter.';return}E.contrat=1;PF.redessine();PF.toast('Acceptation enregistrée.')});
/* ================= les situations ================= */
const S=(groupe,id,nom,avant,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran:page,dit,debut(){E={a:'actif',contrat:1,mo:50,...plus}}});
S('Essai','essai','Essai en cours','abonnement-essai',{a:'essai'},['Le long paragraphe est devenu trois dates, dans l’ordre.','Un seul bouton rouge : payer.']);
S('Essai','essai-bientot','Essai bientôt fini','abonnement-a-payer',{a:'bientot'},['La bulle passe en or : il y a quelque chose à faire.']);
S('Essai','essai-fini','Essai terminé','abonnement-a-payer',{a:'fini'},['La date de suspension est écrite avant le bouton pour payer.']);
S('Abonné','actif','Abonnement actif','abonnement-actif',{fac:1},['Vert, sans bouton : il n’y a rien à faire.','Les factures passent juste sous l’abonnement.']);
S('Abonné','renouveler','À renouveler','abonnement-a-payer',{a:'renouvelle',fac:1},['Le paiement revient un mois avant la fin.']);
S('Abonné','termine','Année terminée','abonnement-a-payer',{a:'termine',fac:1},['On sait jusqu’à quand le club reste ouvert.']);
S('Abonné','avoir','Un remboursement','abonnement-actif',{a:'arrete',fac:1,avoir:1},['L’avoir est la pièce qui annule une facture remboursée.']);
S('Paiement','merci','Paiement reçu','abonnement-merci',{msg:'encours',a:'cours'},['Le message est vert, plus rouge : tout s’est bien passé.','Le bouton pour payer disparaît tout de suite : personne ne paie deux fois.']);
S('Paiement','annule','Paiement annulé','abonnement-essai',{msg:'annule',a:'essai'},['On rassure : rien n’a été débité.']);
S('Paiement','en-attente','Paiement à régulariser','abonnement-a-payer',{a:'attente',fac:1},['Un seul bouton pour régler.']);
S('Paiement','adresse','Il manque l’adresse','abonnement-actif',{adresse:1},['Un bouton mène tout droit à l’adresse du club.']);
S('Autres cas','contrat','Contrat à accepter','abonnement-a-payer',{contrat:0,vieux:1,fac:1},['Le contrat à accepter remonte sous l’abonnement.']);
S('Autres cas','photos-plein','Espace photos presque plein','abonnement-actif',{mo:188,fac:1},['On prévient avant que les photos soient refusées.']);
S('Autres cas','panne','Chargement impossible','abonnement-actif',{panne:1},['Un seul bouton : réessayer.']);
})();
