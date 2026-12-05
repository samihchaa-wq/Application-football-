import {token,rpc,from} from './api.mjs'; import * as h from './h.mjs';
const M=h.MATCH, S='045d48ee-411a-4e44-ae00-be49cf6f2f2b';
const T={}; for(const u of ['demoadmin','joueur2','invite1','adminb']) T[u]=(await token(u)).access_token;
const anon=(await import('./h.mjs')).ANON;
const cases=[
 ['joueur2','admin_get_sport_waitlist',{p_season_id:S}],
 ['joueur2','admin_set_club_usual_squad_size',{p_size:5}],
 ['joueur2','delete_match',{p_match_id:M}],
 ['joueur2','cancel_match',{p_match_id:M}],
 ['joueur2','admin_get_match_convocations',{p_match_id:M}],
 ['joueur2','admin_override_match_availability',{p_match_id:M,p_season_player_id:'c09018fa-fd0d-4052-b03e-d0d7c74de6d4',p_status:'absent'}],
 ['joueur2','claim_match_live_pilot',{p_match_id:M,p_planned_duration_minutes:90}],
 ['joueur2','admin_list_match_motm_votes',{}],
 ['invite1','get_my_match_availability',{p_match_id:M}],
 ['invite1','get_sport_waitlist',{p_season_id:S}],
 ['invite1','save_match_prediction',{p_match_id:M,p_score_as_grinta:1,p_score_adverse:0}],
 ['adminb','get_match_live_state',{p_match_id:M}],
 ['adminb','admin_get_sport_waitlist',{p_season_id:S}],
 ['adminb','delete_match',{p_match_id:M}],
 ['adminb','cancel_match',{p_match_id:M}],
 ['adminb','admin_get_match_convocations',{p_match_id:M}],
];
for(const [u,fn,a] of cases){const r=await rpc(T[u],fn,a); console.log(u.padEnd(9),fn.padEnd(36),r.status,JSON.stringify(r.body).slice(0,110));}
for(const [u,t,q] of [['adminb','matches','?select=id&limit=3'],['adminb','profiles','?select=username&limit=3'],['adminb','match_predictions','?select=id&limit=3'],['invite1','matches','?select=id&limit=3'],['invite1','profiles','?select=username&limit=3'],['joueur2','profile_private_details','?select=*&limit=3'],['joueur2','club_payments','?select=*&limit=3'],['joueur2','club_invoices','?select=*&limit=3'],['joueur2','push_subscriptions','?select=*&limit=3'],['joueur2','club_subscriptions','?select=*&limit=3']]){
 const r=await from(T[u],t,q); console.log(u.padEnd(9),'GET',t.padEnd(24),r.status,JSON.stringify(r.body).slice(0,110));}
// anon
for (const t of ['profiles','matches','players','clubs']){ const r=await fetch(`http://127.0.0.1:54321/rest/v1/${t}?select=*&limit=2`,{headers:{apikey:anon}}); console.log('anon GET',t,r.status,(await r.text()).slice(0,100)); }
