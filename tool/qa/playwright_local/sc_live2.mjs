import {token,rpc} from './api.mjs'; import * as h from './h.mjs'; import crypto from 'crypto';
const M=h.MATCH; const ad=(await token('demoadmin')).access_token;
const r=async(n,fn,a,t=ad,show=300)=>{ if(t===ad && fn!=='x') await rpc(ad,'heartbeat_match_live_pilot',{p_match_id:M}); const x=await rpc(t,fn,a); console.log(n.padEnd(16),x.status,JSON.stringify(x.body).slice(0,show)); return x;};
const uuid=()=>crypto.randomUUID();
const st=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body;

const ents=st.lineup.entries; console.log(ents.length, ents.map(e=>e.zone+':'+e.selection_status).reduce((a,x)=>(a[x]=(a[x]||0)+1,a),{}));
await rpc(ad,'take_over_match_live_pilot',{p_match_id:M}); const rev=st.lineup_revision;
const field=ents.slice(0,11).map((e,i)=>({participant_id:e.participant_id,zone:'field',x:0.1+0.08*i,y:0.5,sort_order:i}));
const bench=ents.slice(11,16).map((e,i)=>({participant_id:e.participant_id,zone:'bench',sort_order:i}));
let x=await r('lineup','coach_save_match_live_lineup',{p_match_id:M,p_entries:[...field,...bench],p_substitution:null,p_expected_lineup_revision:rev});

const P=field.map(f=>f.participant_id);
await r('goal us','coach_adjust_match_live_score',{p_match_id:M,p_team:'us',p_delta:1,p_scorer_participant_id:P[9],p_operation_id:uuid()});
await r('goal them','coach_adjust_match_live_score',{p_match_id:M,p_team:'them',p_delta:1,p_scorer_participant_id:null,p_operation_id:uuid()});
const op=uuid();
await r('goal us idemp','coach_adjust_match_live_score',{p_match_id:M,p_team:'us',p_delta:1,p_scorer_participant_id:null,p_operation_id:op});
await r('same op again','coach_adjust_match_live_score',{p_match_id:M,p_team:'us',p_delta:1,p_scorer_participant_id:null,p_operation_id:op});
let s=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body; console.log('score',s.score_as_grinta,s.score_adverse, s.events.map(e=>e.event_type+':'+(e.score_as_grinta_after??e.score_adverse_after)));
const lastUs=s.events.filter(e=>e.event_type==='goal_us').pop();
await r('own goal','coach_set_match_live_event_scorer',{p_match_id:M,p_event_id:lastUs.id,p_scorer_participant_id:null,p_is_opponent_own_goal:true,p_assist_participant_id:null});
s=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body; console.log('events after own goal', JSON.stringify(s.events.map(e=>({t:e.event_type,og:e.is_opponent_own_goal,sc:e.scorer_participant_id?1:0}))));
await r('assist','coach_set_match_live_event_scorer',{p_match_id:M,p_event_id:s.events[0].id,p_scorer_participant_id:P[9],p_is_opponent_own_goal:false,p_assist_participant_id:P[8]});
// remplacement
const subRev=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body.lineup_revision;
await r('substitution','coach_save_match_live_lineup',{p_match_id:M,p_entries:[...field.slice(1),{...bench[0],zone:'field',x:0.1,y:0.5,sort_order:0},{participant_id:P[0],zone:'bench',sort_order:9},...bench.slice(1)],p_substitution:{player_in_participant_id:bench[0].participant_id,player_out_participant_id:P[0]},p_expected_lineup_revision:subRev});
// ancienne révision
await r('stale lineup rev','coach_save_match_live_lineup',{p_match_id:M,p_entries:[...field,...bench],p_substitution:null,p_expected_lineup_revision:1});
s=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body; console.log('events',s.events.map(e=>e.event_type));
// annulation d'un but (le 1er)
const g1=s.events.find(e=>e.event_type==='goal_us'); await r('delete goal','coach_delete_match_live_event',{p_match_id:M,p_event_id:g1.id});
s=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body; console.log('after delete: score',s.score_as_grinta,s.score_adverse,s.events.map(e=>[e.event_type,e.score_as_grinta_after,e.score_adverse_after]));
await r('score -1 at 0','coach_adjust_match_live_score',{p_match_id:M,p_team:'them',p_delta:-1,p_scorer_participant_id:null,p_operation_id:uuid()});
await r('score -1 again','coach_adjust_match_live_score',{p_match_id:M,p_team:'them',p_delta:-1,p_scorer_participant_id:null,p_operation_id:uuid()});
for(const a of ['pause','resume','half_time','second_half']) await r('clock '+a,'coach_set_match_live_clock_state',{p_match_id:M,p_action:a,p_reason:'audit'},ad,160);
s=(await rpc(ad,'get_match_live_state',{p_match_id:M})).body; console.log('state',s.state,s.half);
// joueur tente
const j=(await token('joueur2')).access_token;
await r('joueur goal','coach_adjust_match_live_score',{p_match_id:M,p_team:'us',p_delta:1,p_scorer_participant_id:null,p_operation_id:uuid()},j);
await r('joueur reads','get_match_live_state',{p_match_id:M},j,200);
await r('timeline','get_match_live_timeline',{p_match_id:M},j,300);
