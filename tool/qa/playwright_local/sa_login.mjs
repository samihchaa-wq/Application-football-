import * as h from './h.mjs';
const b = await h.chromium.launch();
for (const u of ['demoadmin','demojoueur','joueur2','joueur3','admin2','invite1','adminb']) {
  const ctx = await b.newContext({viewport:{width:390,height:844}});
  const pg = await h.openApp(ctx); await h.loginXY(pg,u);
  const t = (await h.body(pg)).slice(0,6).join(' | ');
  console.log(u, '=>', t.slice(0,160));
  await h.shot(pg,'login_'+u);
  await ctx.storageState({path:`/home/user/pw/state_${u}.json`}); await ctx.close();
}
await b.close();
