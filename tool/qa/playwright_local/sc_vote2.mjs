import {token,rpc} from './api.mjs'; import * as h from './h.mjs';
const M=h.MATCH; const out=[];
const t2=(await token('joueur2')).access_token, t3=(await token('joueur3')).access_token, tAdm=(await token('demoadmin')).access_token, tB=(await token('adminb')).access_token;
const cand=async(t)=>(await rpc(t,'get_match_motm_vote',{p_match_id:M})).body.candidates;
const c2=await cand(t2); const hugo=c2.find(c=>c.display_name==='Hugo').participant_id, kevin=c2.find(c=>c.display_name==='Kevin').participant_id;
const self=(await cand(t3)).find(c=>c.is_self).participant_id;
const call=async(n,t,p)=>{const r=await rpc(t,'cast_match_motm_vote',{p_match_id:M,p_candidate_participant_id:p}); console.log(n.padEnd(34),r.status,JSON.stringify(r.body).slice(0,130));};
await call('joueur2 re-vote (already voted Antoine)',t2,hugo);
await call('joueur3 self vote',t3,self);
// double soumission parallèle joueur3
const [a,b]=await Promise.all([rpc(t3,'cast_match_motm_vote',{p_match_id:M,p_candidate_participant_id:hugo}),rpc(t3,'cast_match_motm_vote',{p_match_id:M,p_candidate_participant_id:kevin})]);
console.log('parallel joueur3',a.status,b.status,JSON.stringify(a.body).slice(0,90),'|',JSON.stringify(b.body).slice(0,90));
console.log('votes joueur3 en base:',h.sql(`select count(*) from match_sport_motm_votes v where v.match_id='${M}' and v.voter_profile_id=(select id from profiles where username='joueur3')`));
await call('adminb votes on FC Démo match',tB,hugo);
await call('anon-like absent voter (invite1)',(await token('invite1')).access_token,hugo);
const d=await rpc(tAdm,'admin_get_match_motm_dashboard',{p_match_id:M}); console.log('dashboard admin',d.status,JSON.stringify(d.body).slice(0,250));
const dj=await rpc(t2,'admin_get_match_motm_dashboard',{p_match_id:M}); console.log('dashboard joueur2',dj.status,JSON.stringify(dj.body).slice(0,120));
// le vote est-il secret ? joueur lit les votes
const rv=await fetch('http://127.0.0.1:54321/rest/v1/match_sport_motm_votes?select=*&limit=3',{headers:{apikey:h.ANON,authorization:'Bearer '+t2}}); console.log('joueur reads votes table',rv.status,(await rv.text()).slice(0,120));
// clôture anticipée puis vote
const cl=await rpc(tAdm,'admin_close_match_motm_vote_early',{p_match_id:M,p_reason:'audit'}); console.log('close early',cl.status,JSON.stringify(cl.body).slice(0,120));
await call('vote après clôture',(await token('demojoueur')).access_token,kevin);
const rs=await rpc(tAdm,'admin_restart_match_motm_vote',{p_match_id:M,p_reason:'audit'}); console.log('restart',rs.status,JSON.stringify(rs.body).slice(0,120));
console.log('votes après restart:',h.sql(`select count(*) from match_sport_motm_votes where match_id='${M}'`));
