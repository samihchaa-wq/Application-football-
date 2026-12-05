import * as h from './h.mjs';
const routes=['matches','matches/'+h.MATCH,'stats','more','profile','admin/club','admin/abonnement','admin/matches','effectif','admin/licence'];
const b=await h.chromium.launch();
const vps={z200_desktop:{width:640,height:360,dsf:2,mobile:false},z200_mobile:{width:195,height:422,dsf:4,mobile:true},z400_desktop:{width:320,height:180,dsf:4,mobile:false}};
for(const [vn,v] of Object.entries(vps)){
  const ctx=await b.newContext({viewport:{width:v.width,height:v.height},deviceScaleFactor:v.dsf,isMobile:v.mobile,hasTouch:v.mobile,storageState:'state_demoadmin.json'});
  for(const r of routes){ const P=await h.openApp(ctx,r,3500); await h.shot(P,`zoom_${vn}_${r.replace(/[\/-]/g,'_').slice(0,30)}`); await P.close(); }
  await ctx.close();
}
await b.close();
