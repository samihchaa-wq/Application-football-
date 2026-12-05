import * as h from './h.mjs';
const b=await h.chromium.launch(); const ctx=await b.newContext({viewport:{width:390,height:844},storageState:'state_invite1.json'});
const Q=await h.openApp(ctx,'',5000); console.log('avant',(await h.body(Q))[0]);
h.sql(`update profiles set status='active' where username='invite1'`);
for(const s of [3,10,20,40]){ await h.sleep((s-(s===3?0:[3,10,20,40][[3,10,20,40].indexOf(s)-1]))*1000); console.log('t+'+s+'s',(await h.body(Q))[0]?.slice(0,60)); }
h.sql(`update profiles set status='pending' where username='invite1'`);
await b.close();
