import * as h from './h.mjs';
const reset=()=>h.sql(`update match_sport_participants set availability_status='no_response' where id in (select p.id from match_sport_participants p join season_players sp on sp.id=p.season_player_id join profiles pr on pr.id=sp.profile_id where pr.username='joueur2' and match_id='${h.MATCH}')`);
const b=await h.chromium.launch();
const ctx=await b.newContext({viewport:{width:390,height:844},storageState:'state_joueur2.json'});
// A) hors ligne avant le clic
reset(); let P=await h.openApp(ctx,'matches',5000);
await ctx.setOffline(true); await h.sleep(500);
await h.tap(P,'Absent',{wait:3000}); await h.shot(P,'off_A_after_tap_offline');
console.log('A offline: DB=',h.avail('joueur2'),' UI txt=',(await h.body(P)).filter(t=>/connexion|réseau|erreur|échou|réessay|hors/i.test(t)));
await ctx.setOffline(false); await h.sleep(5000); await h.shot(P,'off_A_after_online');
console.log('A back online: DB=',h.avail('joueur2'),(await h.body(P)).filter(t=>/connexion|réseau|erreur|échou|réessay|hors/i.test(t)));
await P.close();
// B) réponse perdue : le serveur applique, le client ne reçoit rien
reset(); P=await h.openApp(ctx,'matches',5000);
let hits=0;
await P.route('**/rpc/set_my_match_availability*', async route=>{ hits++; if(hits===1){ await route.fetch(); await route.abort('connectionreset'); } else route.continue(); });
await h.tap(P,'Absent',{wait:3500}); await h.shot(P,'off_B_response_lost');
console.log('B lost response: hits',hits,'DB=',h.avail('joueur2'),(await h.body(P)).filter(t=>/connexion|réseau|erreur|échou|réessay|hors|Absent|Présent/i.test(t)));
await P.reload(); await h.sleep(5000); await h.sem(P); await h.shot(P,'off_B_after_reload');
await b.close();
