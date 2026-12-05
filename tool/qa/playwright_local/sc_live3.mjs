import {token,rpc} from './api.mjs'; import * as h from './h.mjs'; import crypto from 'crypto';
const M=h.MATCH; const ad=(await token('demoadmin')).access_token;
const R=async(fn,a,show=0)=>{ await rpc(ad,'heartbeat_match_live_pilot',{p_match_id:M}); const x=await rpc(ad,fn,a); if(x.status>=400||show) console.log(fn,x.status,JSON.stringify(x.body).slice(0,200)); return x;};
await rpc(ad,'take_over_match_live_pilot',{p_match_id:M});
const b=await h.chromium.launch();
const V=await b.newContext({viewport:{width:390,height:844},storageState:'state_joueur2.json'});
const v=await h.openApp(V,`matches/${M}/live`,5000); await h.shot(v,'live_viewer_0'); console.log('viewer0',(await h.body(v)).slice(0,14));
const A=await b.newContext({viewport:{width:390,height:844},storageState:'state_demoadmin.json'});
const c=await h.openApp(A,`matches/${M}/live`,5000); await h.shot(c,'live_coach_0'); console.log('coach0',(await h.body(c)).slice(0,20));
// événements complets en bloc, composition complète
let st=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body; const ents=st.lineup.entries;
const sel=ents.filter(e=>e.zone!=='not_selected'); console.log('sel',sel.length);
const full=(zones)=>ents.map((e,i)=>({participant_id:e.participant_id,zone:zones[e.participant_id]||'not_selected',x:zones[e.participant_id]==='field'?0.1+0.05*i:null,y:zones[e.participant_id]==='field'?0.5:null,sort_order:i}));
const ids=ents.map(e=>e.participant_id);
const z={}; ids.slice(0,11).forEach(i=>z[i]='field'); ids.slice(11,16).forEach(i=>z[i]='bench');
let x=await R('coach_save_match_live_lineup',{p_match_id:M,p_entries:full(z),p_substitution:null,p_expected_lineup_revision:st.lineup_revision},1);
st=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body;
const inn=ids[11], out=ids[0]; const z2={...z,[inn]:'field',[out]:'bench'};
x=await R('coach_save_match_live_lineup',{p_match_id:M,p_entries:full(z2),p_substitution:{player_in_participant_id:inn,player_out_participant_id:out},p_expected_lineup_revision:st.lineup_revision},0); console.log('substitution',x.status, x.body?.message);
st=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body; console.log('events', st.events.map(e=>e.event_type+(e.player_in_name?`(${e.player_in_name}<-${e.player_out_name})`:'')));
await h.sleep(4000); await h.shot(v,'live_viewer_1'); await h.shot(c,'live_coach_1');
console.log('viewer1',(await h.body(v)).slice(0,30));
// mi-temps
for(const a of ['halftime','resume_second_half']){ const y=await R('coach_set_match_live_clock_state',{p_match_id:M,p_action:a,p_reason:'audit'}); console.log(a,y.status,y.body?.message||y.body?.state, y.body?.half); }
await R('coach_adjust_match_live_score',{p_match_id:M,p_team:'them',p_delta:1,p_scorer_participant_id:null,p_operation_id:crypto.randomUUID()});
// but contre son camp adverse via set_event_scorer déjà testé ; ici : but pour nous attribué à un joueur remplacé (sorti)
const gy=await R('coach_adjust_match_live_score',{p_match_id:M,p_team:'us',p_delta:1,p_scorer_participant_id:out,p_operation_id:crypto.randomUUID()},0); console.log('goal by subbed-out player',gy.status,gy.body?.message||'ok');
const e=await R('coach_end_match_live',{p_match_id:M,p_reason:'audit'}); console.log('end',e.status,e.body?.state,e.body?.message);
await h.sleep(4000); await h.shot(v,'live_viewer_2'); await h.shot(c,'live_coach_2'); console.log('coach2',(await h.body(c)).slice(0,25)); console.log('viewer2',(await h.body(v)).slice(0,25));
const ro=await R('coach_reopen_match_live',{p_match_id:M,p_reason:'audit'}); console.log('reopen',ro.status,ro.body?.state,ro.body?.message);
await b.close();
