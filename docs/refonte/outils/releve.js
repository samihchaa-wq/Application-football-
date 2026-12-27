// node releve.js <dossier> <ecran | v:nom> id… : ce que la maquette dessine vraiment (textes, icônes, fonds, traits), en <dossier>/<ecran>/<id>.json
// Un ou plusieurs ids. « id::sélecteur>>sélecteur » : touche d'abord ces éléments. « …@@nom » : nom du fichier.
const { chromium } = require('playwright'); const fs = require('fs');
const R = __dirname + '/../';
const nomIco = {}; // dessin → nom
for (const f of ['socle/ico.js', ...fs.readdirSync(R + 'ecrans').map(e => `ecrans/${e}/icones.js`)]) if (fs.existsSync(R + f)) { const s = fs.readFileSync(R + f, 'utf8'); for (const m of s.matchAll(/"([^"]+)": "([^"]+)"/g)) nomIco[m[2]] ??= m[1]; }
const lit = nomIco => {
  const scene = document.querySelector('#stage'), S = scene.getBoundingClientRect(), n = v => Math.round(v * 10) / 10;
  const col = (c, o) => { const m = c.match(/-?[\d.]+(e-\d+)?/g).map(Number), k = c.startsWith('color(') ? 255 : 1; return [Math.round(m[0] * k), Math.round(m[1] * k), Math.round(m[2] * k), Math.round((m[3] ?? 1) * o * 100) / 100]; };
  const voit = (el, r) => {
    if (getComputedStyle(el).visibility === 'hidden') return null;
    let o = 1, l = r.left, t = r.top, d = r.right, b = r.bottom;
    for (let e = el; e && e !== scene.parentElement; e = e.parentElement) {
      const c = getComputedStyle(e); if (c.display === 'none') return null; o *= +c.opacity;
      if (e !== el && (c.overflowX !== 'visible' || c.overflowY !== 'visible')) { const q = e.getBoundingClientRect(); l = Math.max(l, q.left); t = Math.max(t, q.top); d = Math.min(d, q.right); b = Math.min(b, q.bottom); if (d - l <= .5 || b - t <= .5) return null; }
    }
    return o < .02 ? null : o;
  };
  const textes = [], icones = [], fonds = [], traits = [];
  const w = document.createTreeWalker(scene, NodeFilter.SHOW_TEXT);
  for (let x; (x = w.nextNode());) {
    const e = x.parentElement; if (!x.data.trim() || e.closest('script,style,svg,option,select')) continue;
    const g = document.createRange(); g.selectNodeContents(x); const rs = [...g.getClientRects()].filter(r => r.width > .2); if (!rs.length) continue;
    const c = getComputedStyle(e), o = voit(e, g.getBoundingClientRect()); if (o === null) continue;
    const fz = parseFloat(c.fontSize), base = r => r.top + Math.round(.9 * fz) * (r.height / (Math.round(.9 * fz) + Math.round(.3 * fz))) - S.top;
    let t = x.data; if (c.textTransform === 'uppercase') t = t.toUpperCase();
    textes.push({ t, x: n(Math.min(...rs.map(r => r.left)) - S.left), d: n(Math.max(...rs.map(r => r.right)) - S.left), y: n(base(rs[0])), y2: n(base(rs.at(-1))), n: new Set(rs.map(r => Math.round(r.top))).size, fs: n(fz * rs[0].height / (Math.round(.9 * fz) + Math.round(.3 * fz))), fw: +c.fontWeight, c: col(c.color, o) });
  }
  for (const e of scene.querySelectorAll('input,textarea')) {
    if (['checkbox', 'radio', 'hidden', 'range', 'file', 'color'].includes(e.type)) continue;
    const t = e.value || e.placeholder; if (!t) continue; const r = e.getBoundingClientRect(), o = voit(e, r); if (o === null) continue;
    const c = getComputedStyle(e), fs = parseFloat(c.fontSize), ligne = parseFloat(c.lineHeight) || fs * 1.2;
    const haut = e.tagName === 'TEXTAREA' ? r.top + parseFloat(c.paddingTop) + parseFloat(c.borderTopWidth) + ligne / 2 : (r.top + r.bottom) / 2;
    textes.push({ t, x: n(r.left + parseFloat(c.paddingLeft) + parseFloat(c.borderLeftWidth) - S.left), d: n(r.right - parseFloat(c.paddingRight) - S.left), y: n(haut + .3 * fs - S.top), y2: 0, n: 0, fs: n(fs), fw: +c.fontWeight, c: col(e.value ? c.color : getComputedStyle(e, '::placeholder').color, o), champ: 1 });
  }
  for (const e of scene.querySelectorAll('svg.ico')) {
    const r = e.getBoundingClientRect(); if (r.width < 1) continue; const o = voit(e, r); if (o === null) continue; const c = getComputedStyle(e);
    icones.push({ nom: nomIco[e.querySelector('path')?.getAttribute('d')] || '?', x: n((r.left + r.right) / 2 - S.left), y: n((r.top + r.bottom) / 2 - S.top), t: n(Math.min(r.width, r.height)), c: col(c.fill === 'none' ? c.color : c.fill, o) });
  }
  for (const e of scene.querySelectorAll('*')) {
    if (e.closest('svg') || e === scene) continue; const r = e.getBoundingClientRect(); if (r.width < 1 || r.height < 1) continue;
    const c = getComputedStyle(e), fond = c.backgroundColor, bt = parseFloat(c.borderTopWidth), bb = parseFloat(c.borderBottomWidth), bl = parseFloat(c.borderLeftWidth);
    const a = fond === 'transparent' ? 0 : (col(fond, 1)[3]);
    if (a < .02 && c.backgroundImage === 'none' && !bt && !bb) continue; const o = voit(e, r); if (o === null) continue;
    if (a >= .02) { let ray = parseFloat(c.borderTopLeftRadius) || 0; if (c.borderTopLeftRadius.includes('%')) ray = ray / 100 * Math.min(r.width, r.height); fonds.push({ x: n(r.left - S.left), y: n(r.top - S.top), l: n(r.width), h: n(r.height), c: col(fond, o), r: n(Math.min(ray, r.height / 2, r.width / 2)), q: e.className && e.className.baseVal === undefined ? '.' + String(e.className).split(' ').join('.') : e.tagName }); }
    if (!bl) { if (bt && c.borderTopStyle !== 'none' && col(c.borderTopColor, 1)[3] > .02) traits.push({ x: n(r.left - S.left), y: n(r.top - S.top), l: n(r.width), h: bt, c: col(c.borderTopColor, o) }); if (bb && c.borderBottomStyle !== 'none' && col(c.borderBottomColor, 1)[3] > .02) traits.push({ x: n(r.left - S.left), y: n(r.bottom - bb - S.top), l: n(r.width), h: bb, c: col(c.borderBottomColor, o) }); }
  }
  return { textes, icones, fonds, traits };
};
(async () => {
  const [dossier, ecran, ...ids] = process.argv.slice(2);
  const file = ids.map(i => [ecran, i]);
  const nav = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader'] }); let fait = 0;
  await Promise.all([0, 1, 2, 3].map(async () => {
    const p = await (await nav.newContext({ viewport: { width: 1200, height: 3200 }, deviceScaleFactor: 1 })).newPage();
    for (let x; (x = file.shift());) {
      const [e, brut0] = x, [brut, nomme] = brut0.split('@@'), [id, touche] = brut.split('::'), base = e.startsWith('v:') ? `valides/${e.slice(2)}.html` : `ecrans/${e}/index.html`;
      try {
        await p.goto('about:blank'); await p.goto('file://' + R + base + '#' + id); await p.waitForTimeout(900);
        await p.evaluate(() => { document.querySelector('#stage').style.height = '3000px'; });
        if (touche) for (const t of touche.split('>>')) { await p.locator('#stage ' + t).first().click(); await p.waitForTimeout(700); }
        await p.waitForTimeout(500);
        const d = `${dossier}/${e.replace('v:', '')}`; fs.mkdirSync(d, { recursive: true });
        fs.writeFileSync(`${d}/${nomme || id + (touche ? '-t' : '')}.json`, JSON.stringify(await p.evaluate(lit, nomIco))); fait++;
      } catch (err) { console.log(e, id, String(err).split('\n')[0]); }
    }
  }));
  console.log(fait + ' relevés'); await nav.close();
})();
