import {token,rpc} from './api.mjs'; import * as h from './h.mjs';
const M=h.MATCH;
const b=await h.chromium.launch();
const ctx=await b.newContext({viewport:{width:390,height:844},storageState:'state_joueur2.json'});
const A=await h.openApp(ctx,`matches/${M}/vote`,6000); await h.shot(A,'vote_A0');
const t=await h.body(A); console.log('vote page',t.slice(0,40).map(x=>x.replace(/\n/g,' / ')));
await b.close();
