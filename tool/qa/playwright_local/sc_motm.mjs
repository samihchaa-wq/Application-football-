import {token,rpc} from './api.mjs'; import * as h from './h.mjs';
const M=h.MATCH; const ad=(await token('demoadmin')).access_token;
const parts=h.sql(`select p.id||'|'||coalesce(sp.first_name,'?')||'|'||coalesce((select username from profiles where id=sp.profile_id),'-') from match_sport_participants p left join season_players sp on sp.id=p.season_player_id where p.match_id='${M}' order by sp.first_name`).split('\n').map(l=>l.split('|'));
console.log(parts.map(p=>p[1]+':'+p[2]).join(' '));
const present=new Set(['Nathan','Théo','Hugo','Thomas','Alexis','Kevin','Lucas','Maxime','Mehdi','Romain','Sofiane']);
const payload=parts.map(([id,fn])=>({participant_id:id,present:present.has(fn),final_selection_status:present.has(fn)?'starter':'not_selected',goals:0,clean_sheet:false}));
await rpc(ad,'take_over_match_live_pilot',{p_match_id:M}); const en=await rpc(ad,'coach_end_match_live',{p_match_id:M,p_reason:'audit'}); console.log('end',en.status,en.body?.message||en.body?.state);
const st=await rpc(ad,'admin_finalize_match_sport_postgame',{p_match_id:M,p_score_as_grinta:2,p_score_adverse:1,p_participants:payload,p_reason:'audit'});
console.log('finalize',st.status,JSON.stringify(st.body).slice(0,300));
console.log(h.sql(`select status,score_as_grinta,score_adverse,result_validated_at is not null from matches where id='${M}'`));
console.log(h.sql(`select * from match_sport_motm_elections`).slice(0,400));
for(const u of ['joueur2','joueur3']){ const t=(await token(u)).access_token; const g=await rpc(t,'get_match_motm_vote',{p_match_id:M}); console.log(u,'get_vote',g.status,JSON.stringify(g.body).slice(0,500)); }
