import {token,rpc} from './api.mjs'; import * as h from './h.mjs';
const S='045d48ee-411a-4e44-ae00-be49cf6f2f2b';
const t2=(await token('joueur2')).access_token, ad=(await token('demoadmin')).access_token;
console.log('modules',JSON.stringify((await rpc(t2,'get_club_modules',{})).body).slice(0,300));
const g=await rpc(t2,'get_sport_waitlist',{p_season_id:S}); console.log('joueur waitlist',g.status,JSON.stringify(g.body).slice(0,500));
const a=await rpc(ad,'admin_get_sport_waitlist',{p_season_id:S}); console.log('admin waitlist',a.status,JSON.stringify(a.body).slice(0,400));
console.log(h.sql(`select count(*) from sport_waitlist_entries`));
