import * as h from './h.mjs';
import fs from 'fs';
const routes = ['matches','stats','more','effectif','profile','notifications','notification-settings','unavailability','armoire','pronos','admin/club','admin/licence','admin/abonnement','admin/matches','admin/season','admin/guests','admin/waitlist','admin/badges','admin/stadiums','admin/administration','admin/history','waitlist'];
const vps = {m320:{width:320,height:568}, m390:{width:390,height:844}};
const out = {};
const b = await h.chromium.launch();
for (const [vn,vp] of Object.entries(vps)) for (const u of ['demoadmin','joueur2']) {
  const ctx = await b.newContext({viewport:vp, deviceScaleFactor:2, isMobile:true, hasTouch:true, storageState:`state_${u}.json`});
  for (const r of routes) {
    const pg = await h.openApp(ctx, r, 3500);
    const name = `mob_${vn}_${u}_${r.replace(/\//g,'-')}`;
    await h.shot(pg,name);
    const t = await h.body(pg);
    out[name] = {title: t.slice(0,4), n:t.length, errs: pg.__logs.filter(l=>!/WebGL|preload|GPU/.test(l)).slice(0,3)};
    await pg.close();
  }
  await ctx.close();
}
fs.writeFileSync('mobile_out.json', JSON.stringify(out,null,1));
await b.close();
