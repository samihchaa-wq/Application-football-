import * as h from './h.mjs';
import crypto from 'crypto';
const reset=()=>h.sql(`update match_sport_participants set availability_status='no_response' where id in (select p.id from match_sport_participants p join season_players sp on sp.id=p.season_player_id join profiles pr on pr.id=sp.profile_id where pr.username='joueur2' and match_id='${h.MATCH}')`);
const b64=o=>Buffer.from(typeof o==='string'?o:JSON.stringify(o)).toString('base64url');
const b=await h.chromium.launch();
const ctx=await b.newContext({viewport:{width:390,height:844}});
let P=await h.openApp(ctx,'',3000); await h.loginXY(P,'joueur2'); reset(); await h.sleep(1500);
const ls=await P.evaluate(()=>{const k=Object.keys(localStorage).find(k=>k.includes('auth-token')); return {k, v:JSON.parse(localStorage[k])}});
const pl=JSON.parse(Buffer.from(ls.v.access_token.split('.')[1],'base64url').toString()); console.log('alg header',Buffer.from(ls.v.access_token.split('.')[0],'base64url').toString());
// jeton expiré signé HS256 avec le secret local
const hd=b64({alg:'HS256',typ:'JWT'}); const now=Math.floor(Date.now()/1000);
const body=b64({...pl, iat:now-7200, exp:now-3600});
const sig=crypto.createHmac('sha256','super-secret-jwt-token-with-at-least-32-characters-long').update(hd+'.'+body).digest('base64url');
const forged=`${hd}.${body}.${sig}`;
h.sql(`delete from auth.sessions where user_id=(select id from profiles where username='joueur2')`);
await P.evaluate(([k,v,t])=>{v.access_token=t; v.expires_at=Math.floor(Date.now()/1000)-3600; localStorage[k]=JSON.stringify(v);},[ls.k,ls.v,forged]);
const net=[]; P.on('response',r=>{ if(/127.0.0.1:54321/.test(r.url())) net.push(r.status()+' '+r.request().method()+' '+r.url().replace('http://127.0.0.1:54321','').slice(0,60)); });
await P.reload(); await h.sleep(6000); await h.sem(P);
console.log('reload net', net.slice(0,10)); await h.shot(P,'sess_b_reload'); console.log('UI',(await h.body(P)).slice(0,6));
const btn=await P.locator('flt-semantics').filter({hasText:/^Absent$/}).first().boundingBox().catch(()=>null);
if(btn){ net.length=0; await h.tap(P,'Absent',{wait:3500}); console.log('action net',net,'DB',h.avail('joueur2')); await h.shot(P,'sess_b_action'); console.log('UI after',(await h.body(P)).filter(t=>/session|connect|erreur|expir|Absent|Présent|échou|Se connecter/i.test(t))); }
await b.close();
