import * as h from './h.mjs';
const reset=()=>h.sql(`update match_sport_participants set availability_status='no_response' where id in (select p.id from match_sport_participants p join season_players sp on sp.id=p.season_player_id join profiles pr on pr.id=sp.profile_id where pr.username='joueur2' and match_id='${h.MATCH}')`);
const b=await h.chromium.launch();
const mk=()=>b.newContext({viewport:{width:390,height:844},storageState:'state_joueur2.json'});
// --- MT1 : deux onglets, même session
reset(); let ctx=await mk();
const A=await h.openApp(ctx,'matches',5000), B=await h.openApp(ctx,'matches',5000);
await h.tap(A,'Absent'); const s1=h.avail('joueur2');
await h.sleep(4000);
const bState = await B.evaluate(()=>1); await h.shot(B,'mt1_B_after_A');
await h.tap(B,'Présent'); await h.tap(B,'Passer à Présent',{wait:2500}); const s2=h.avail('joueur2');
await h.sleep(3500); await h.shot(A,'mt1_A_after_B');
console.log('MT1',s1,s2);
// --- MT2 : déconnexion dans A, action dans B
await h.tap(A,'Paramètres',{wait:1500}); await h.shot(A,'mt2_A_params');
console.log((await h.body(A)).slice(0,25));
await ctx.close();
await b.close();
