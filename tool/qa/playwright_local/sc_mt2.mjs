import * as h from './h.mjs';
const b=await h.chromium.launch();
const ctx=await b.newContext({viewport:{width:390,height:844},storageState:'state_joueur2.json'});
const A=await h.openApp(ctx,'matches',5000), B=await h.openApp(ctx,'matches',5000);
await h.tap(A,'Paramètres',{wait:1500}); await h.tap(A,'Se déconnecter',{wait:800}); await h.tap(A,'Se déconnecter',{wait:3500});
console.log('A', (await h.body(A)).slice(0,3)); console.log('B', (await h.body(B)).slice(0,4)); await h.shot(B,'mt2_B_after_A_logout');
await b.close();
