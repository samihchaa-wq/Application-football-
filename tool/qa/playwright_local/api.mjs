import { API, ANON, PW } from './h.mjs';
export async function token(user, pw = PW) {
  const r = await fetch(`${API}/auth/v1/token?grant_type=password`, { method:'POST', headers:{apikey:ANON,'content-type':'application/json'}, body: JSON.stringify({email:`${user}@comptes.club-app.local`, password: pw}) });
  const j = await r.json(); if (!j.access_token) throw new Error('login '+user+': '+JSON.stringify(j)); return j;
}
export async function rpc(tok, fn, args = {}) {
  const r = await fetch(`${API}/rest/v1/rpc/${fn}`, { method:'POST', headers:{apikey:ANON, authorization:`Bearer ${tok}`, 'content-type':'application/json'}, body: JSON.stringify(args) });
  const t = await r.text(); let j; try { j = JSON.parse(t) } catch { j = t } return { status: r.status, body: j };
}
export async function from(tok, table, qs='') {
  const r = await fetch(`${API}/rest/v1/${table}${qs}`, { headers:{apikey:ANON, authorization:`Bearer ${tok}`} });
  return { status: r.status, body: await r.json().catch(()=>null) };
}
export async function reg(first,last,password=PW){
  const r = await fetch(`${API}/functions/v1/register-account`,{method:'POST',headers:{apikey:ANON,'content-type':'application/json'},body:JSON.stringify({firstName:first,lastName:last,password})});
  return {status:r.status, body: await r.json().catch(()=>null)};
}
