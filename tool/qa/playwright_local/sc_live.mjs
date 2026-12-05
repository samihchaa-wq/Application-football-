import {token,rpc,from} from './api.mjs'; import * as h from './h.mjs';
const M=h.MATCH; const ad=(await token('demoadmin')).access_token;
const r=async(n,fn,a,t=ad)=>{const x=await rpc(t,fn,a); console.log(n.padEnd(14),fn,x.status,JSON.stringify(x.body).slice(0,420)); return x.body;};
await r('claim','claim_match_live_pilot',{p_match_id:M,p_planned_duration_minutes:90});
await r('open','open_match_live_workspace',{p_match_id:M,p_planned_duration_minutes:90});
await r('state','get_match_live_state',{p_match_id:M});
await r('confirm','confirm_start_match_live',{p_match_id:M,p_reason:'audit'});
await r('state2','get_match_live_state',{p_match_id:M});
