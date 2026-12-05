import { createRequire } from 'module';
const require = createRequire('/opt/node-tools/node_modules/');
export const { chromium, devices } = require('playwright');
import fs from 'fs';
export const BASE = process.env.BASE || 'http://127.0.0.1:8080/';
export const API = 'http://127.0.0.1:54321';
export const ANON = 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH';
export const PW = 'AuditLocal#2026x';
export const SHOTS = process.env.SHOTS || '/home/user/pw/shots';
fs.mkdirSync(SHOTS, { recursive: true });
export const sleep = (ms) => new Promise(r => setTimeout(r, ms));
export async function sem(page) {
  try { await page.evaluate(()=>document.querySelector('flt-semantics-placeholder')?.dispatchEvent(new MouseEvent('click',{bubbles:true}))); } catch {}
  await sleep(500);
}
export async function openApp(ctx, path = '', wait = 4000) {
  const page = await ctx.newPage();
  const logs = []; page.__logs = logs;
  page.on('console', m => { if (['error','warning'].includes(m.type())) logs.push(m.type()+': '+m.text()); });
  page.on('pageerror', e => logs.push('pageerror: ' + e.message));
  await page.goto(BASE + (path ? '#/' + path : ''));
  await sleep(wait); await sem(page); return page;
}
export const shot = (page, name) => page.screenshot({ path: `${SHOTS}/${name}.png` });
export const texts = (page) => page.evaluate(() => Array.from(document.querySelectorAll('flt-semantics')).map(e => (e.getAttribute('aria-label') || e.innerText || '').trim()).filter(Boolean));
export async function login(page, user, pw = PW) {
  const inputs = page.locator('input');
  await inputs.nth(0).focus(); await page.keyboard.type(user, { delay: 20 });
  await page.keyboard.press('Tab'); await page.keyboard.type(pw, { delay: 20 });
  await page.keyboard.press('Enter'); await sleep(3500);
}
export async function loginXY(page, user, pw = PW, W=390) {
  // champs repérés par leur position relative dans la carte (mobile 390)
  await page.mouse.click(W/2-20, 399); await sleep(300); await page.keyboard.type(user, {delay:15});
  await page.mouse.click(W/2-40, 466); await sleep(300); await page.keyboard.type(pw, {delay:15});
  await page.keyboard.press('Enter'); await sleep(4000);
}

export const body = async (page) => { await sem(page); return (await page.evaluate(() => { const els=[...document.querySelectorAll('flt-semantics')]; const leaf=els.filter(e=>!e.querySelector('flt-semantics')); return leaf.map(e=>(e.getAttribute('aria-label')||e.textContent||'').trim()).filter(Boolean); })); };
import { execSync } from 'child_process';
export const sql = (q) => execSync(`psql postgresql://postgres:postgres@127.0.0.1:54322/postgres -At -F '|' -c ${JSON.stringify(q)}`, {encoding:'utf8'}).trim();
export const MATCH='fae9d59f-2311-47bf-915a-2aa833a0a18f';
export async function clickText(page, text, opts={}) {
  await sem(page);
  const l = page.locator('flt-semantics', {hasText: text}).filter({hasNot: page.locator('flt-semantics flt-semantics')}).first();
  await l.click({timeout: 8000, ...opts}); await sleep(opts.wait ?? 1200);
}
export const avail = (u) => sql(`select availability_status from match_sport_participants p join season_players sp on sp.id=p.season_player_id join profiles pr on pr.id=sp.profile_id where pr.username='${u}' and p.match_id='${MATCH}'`);
export async function tap(page, exact, {wait=1200, nth=0}={}) {
  await sem(page);
  const l = page.locator('flt-semantics').filter({hasText: new RegExp('^'+exact.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')+'$')}).nth(nth);
  let bb = await l.boundingBox(); if(!bb) throw new Error('no bbox '+exact);
  const vh = page.viewportSize().height;
  for (let i=0;i<8 && (bb.y+bb.height/2 > vh-110 || bb.y < 60);i++){ await page.mouse.move(page.viewportSize().width/2, vh/2); await page.mouse.wheel(0, bb.y>vh/2?300:-300); await sleep(500); bb = await l.boundingBox(); }
  await page.mouse.click(bb.x+bb.width/2, bb.y+bb.height/2); await sleep(wait);
}
export const F=[]; export const add=(id,sev,title,detail,shots=[])=>{F.push({id,sev,title,detail,shots}); console.log(`[${sev}] ${id} ${title} :: ${detail}`)};
